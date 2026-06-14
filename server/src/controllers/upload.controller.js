const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const mime = require('mime-types');
const File = require('../models/File');

const UPLOAD_DIR = path.join(__dirname, '../../uploads');
const CHUNK_SIZE = 512000; // 500KB

// Ensure upload dir exists
if (!fs.existsSync(UPLOAD_DIR)) {
    fs.mkdirSync(UPLOAD_DIR, { recursive: true });
}

// MIME type detection helper
function getMimeType(filename) {
    const ext = path.extname(filename).toLowerCase();
    const mimeMap = {
        '.jpg': 'image/jpeg',
        '.jpeg': 'image/jpeg',
        '.png': 'image/png',
        '.gif': 'image/gif',
        '.webp': 'image/webp',
        '.mp4': 'video/mp4',
        '.mov': 'video/quicktime',
        '.webm': 'video/webm',
        '.mkv': 'video/x-matroska',
        '.pdf': 'application/pdf',
        '.txt': 'text/plain',
        '.zip': 'application/zip',
    };
    return mimeMap[ext] || mime.lookup(filename) || 'application/octet-stream';
}

// POST /upload/init
exports.initUpload = async (req, res) => {
    try {
        const { filename, size, uploader, target, clientId } = req.body;

        if (!filename || !size || !uploader) {
            return res.status(400).json({ error: 'filename, size and uploader are required' });
        }

        // Generate a stable id for the file
        const fileId = (crypto.randomUUID && crypto.randomUUID()) || crypto.randomBytes(16).toString('hex');

        const partPath = path.join(UPLOAD_DIR, `${fileId}.part`);

        // Create an empty .part file
        fs.closeSync(fs.openSync(partPath, 'w'));

        const fileDoc = new File({
            fileId,
            filename,
            size,
            uploader,
            target: target || null,
            clientId: clientId || null,
            path: partPath,
            completed: false,
        });

        await fileDoc.save();

        // Build URL using server's local IP from global.serverInfo
        const serverInfo = global.serverInfo || { ip: 'localhost', port: 5000 };
        const fileUrl = `http://${serverInfo.ip}:${serverInfo.port}/files/${fileId}`;
        console.log(`Upload initialized: fileId=${fileId}, filename=${filename}, url=${fileUrl}`);
        
        return res.json({ fileId, chunkSize: CHUNK_SIZE, fileUrl });

    } catch (error) {
        console.error('initUpload error:', error);
        return res.status(500).json({ error: 'Failed to initialize upload' });
    }
};

// POST /upload/:fileId/chunk
// Expect raw binary body for chunk (route uses express.raw middleware)
exports.uploadChunk = async (req, res) => {
    try {
        const { fileId } = req.params;
        const chunk = req.body; // Buffer due to express.raw

        const fileDoc = await File.findOne({ fileId });
        if (!fileDoc) return res.status(404).json({ error: 'File record not found' });

        const partPath = fileDoc.path || path.join(UPLOAD_DIR, `${fileId}.part`);

        // Append chunk to part file using appendFile (atomic append)
        await fs.promises.appendFile(partPath, chunk);

        const stats = await fs.promises.stat(partPath);
        const receivedSize = stats.size;

        // If we've received the whole file, finalize
        if (receivedSize >= fileDoc.size) {
            const finalPath = path.join(UPLOAD_DIR, `${fileId}.final`);

            // Rename .part to .final
            await fs.promises.rename(partPath, finalPath);

            // Update DB
            fileDoc.completed = true;
            fileDoc.path = finalPath;
            await fileDoc.save();

            // Prepare metadata to emit
            const serverInfo = global.serverInfo || { ip: 'localhost', port: 5000 };
            const fileUrl = `http://${serverInfo.ip}:${serverInfo.port}/files/${fileDoc.fileId}`;
            const metadata = {
                fileId: fileDoc.fileId,
                filename: fileDoc.filename,
                size: fileDoc.size,
                mimeType: getMimeType(fileDoc.filename),
                from: fileDoc.uploader,
                fromName: fileDoc.uploader,
                to: fileDoc.target || null,
                toName: fileDoc.target || null,
                clientId: fileDoc.clientId || null,
                url: fileUrl,
                fileUrl: fileUrl,
                path: `/upload/files/${fileDoc.fileId}`,
                timestamp: fileDoc.timestamp,
            };

            // Emit socket events if io available
            try {
                const io = global.io;
                if (io) {
                    console.log(`\n📡 === BROADCASTING FILE:NEW ===`);
                    console.log(`File: ${fileDoc.filename} (${fileDoc.fileId})`);
                    console.log(`From: ${fileDoc.uploader} → To: ${fileDoc.target}`);
                    console.log(`Metadata:`, JSON.stringify(metadata, null, 2));
                    
                    // Check room memberships
                    if (fileDoc.target) {
                        const targetRoom = io.sockets.adapter.rooms.get(fileDoc.target);
                        console.log(`🔍 Room [${fileDoc.target}] has ${targetRoom ? targetRoom.size : 0} sockets`);
                        io.to(fileDoc.target).emit('file:new', metadata);
                        console.log(`✅ Emitted file:new to target: ${fileDoc.target}`);
                    }
                    
                    const uploaderRoom = io.sockets.adapter.rooms.get(fileDoc.uploader);
                    console.log(`🔍 Room [${fileDoc.uploader}] has ${uploaderRoom ? uploaderRoom.size : 0} sockets`);
                    
                    io.to(fileDoc.uploader).emit('file:new', metadata);
                    console.log(`✅ Emitted file:new to uploader: ${fileDoc.uploader}`);
                    
                    io.to(fileDoc.uploader).emit('file:uploaded', metadata);
                    console.log(`✅ Emitted file:uploaded to uploader: ${fileDoc.uploader}`);
                    
                    io.to('admin').emit('file:new', metadata);
                    console.log(`✅ Emitted file:new to admin room`);
                    console.log(`🏁 === END FILE:NEW BROADCAST ===\n`);
                } else {
                    console.log('⚠️ WARNING: global.io not available for socket emission');
                }
            } catch (emitErr) {
                console.error('❌ Socket emit error after file finalize:', emitErr);
            }
        }

        return res.json({ success: true, receivedSize });

    } catch (error) {
        console.error('uploadChunk error:', error);
        return res.status(500).json({ error: 'Failed to append chunk' });
    }
};

// GET /upload/files/:fileId (now also mounted at /files/:fileId)
exports.getFile = async (req, res) => {
    try {
        const { fileId } = req.params;
        const forceDownload = req.query.download === 'true';
        
        const fileDoc = await File.findOne({ fileId });
        if (!fileDoc) return res.status(404).json({ error: 'File not found' });

        if (!fileDoc.completed) return res.status(400).json({ error: 'File not fully uploaded yet' });

        const filePath = fileDoc.path;
        if (!fs.existsSync(filePath)) return res.status(404).json({ error: 'Stored file not found' });

        const stat = await fs.promises.stat(filePath);
        const fileSize = stat.size;
        const mimeType = getMimeType(fileDoc.filename);

        // Determine Content-Disposition: inline for preview, attachment for download
        const disposition = forceDownload ? 'attachment' : 'inline';
        const contentDisposition = `${disposition}; filename="${encodeURIComponent(fileDoc.filename)}"`;

        const range = req.headers.range;

        if (range) {
            // Parse Range header: "bytes=start-end" or "bytes=start-" or "bytes=-length"
            const parts = range.replace(/bytes=/, '').split('-');
            const start = parseInt(parts[0], 10);
            const end = parts[1] ? parseInt(parts[1], 10) : fileSize - 1;

            if (start >= fileSize || isNaN(start) || isNaN(end) || start > end) {
                res.status(416).set('Content-Range', `bytes */${fileSize}`).end();
                return;
            }

            const chunkSize = (end - start) + 1;
            const headers = {
                'Content-Range': `bytes ${start}-${end}/${fileSize}`,
                'Accept-Ranges': 'bytes',
                'Content-Length': chunkSize,
                'Content-Type': mimeType,
                'Content-Disposition': contentDisposition,
            };

            res.writeHead(206, headers);
            fs.createReadStream(filePath, { start, end }).pipe(res);
        } else {
            // No range: send full file with 200
            res.writeHead(200, {
                'Content-Type': mimeType,
                'Content-Length': fileSize,
                'Content-Disposition': contentDisposition,
                'Accept-Ranges': 'bytes',
            });

            fs.createReadStream(filePath).pipe(res);
        }

    } catch (error) {
        console.error('getFile error:', error);
        return res.status(500).json({ error: 'Failed to stream file' });
    }
};
