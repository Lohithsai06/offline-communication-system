const User = require('../models/User');

// Get all users
const getUsers = async (req, res) => {
    try {
        const users = await User.find().sort({ lastSeen: -1 });
        res.status(200).json(users);
    } catch (error) {
        console.error('Error fetching users:', error);
        res.status(500).json({
            success: false,
            message: 'Error fetching users',
            error: error.message,
        });
    }
};

// Get all messages
const getAllMessages = async (req, res) => {
    try {
        const Message = require('../models/Message');
        const messages = await Message.find().sort({ timestamp: -1 }).limit(100);
        res.status(200).json(messages);
    } catch (error) {
        console.error('Error fetching messages:', error);
        res.status(500).json({
            success: false,
            message: 'Error fetching messages',
            error: error.message,
        });
    }
};

// Get all locations
const getAllLocations = async (req, res) => {
    try {
        const Location = require('../models/Location');
        const locations = await Location.find().sort({ timestamp: -1 }).limit(100);
        res.status(200).json(locations);
    } catch (error) {
        console.error('Error fetching locations:', error);
        res.status(500).json({
            success: false,
            message: 'Error fetching locations',
            error: error.message,
        });
    }
};

// Get all uploaded files
const getAllFiles = async (req, res) => {
    try {
        const FileModel = require('../models/File');
        const serverInfo = global.serverInfo || { ip: 'localhost', port: 5000 };
        const base = `http://${serverInfo.ip}:${serverInfo.port}`;
        const files = await FileModel.find().sort({ timestamp: -1 }).lean();
        const withUrls = files.map(f => ({
            ...f,
            url: `${base}/files/${f.fileId}`,
            fileUrl: `${base}/files/${f.fileId}`,
            mimeType: f.mimeType || null,
        }));
        res.status(200).json(withUrls);
    } catch (error) {
        console.error('Error fetching files:', error);
        res.status(500).json({ success: false, message: 'Error fetching files', error: error.message });
    }
};

// Delete a file by fileId
const deleteFile = async (req, res) => {
    try {
        const { fileId } = req.params;
        const FileModel = require('../models/File');
        const fileDoc = await FileModel.findOneAndDelete({ fileId });
        if (!fileDoc) return res.status(404).json({ success: false, message: 'File not found' });

        // Remove file from disk if exists
        const fs = require('fs');
        if (fileDoc.path && fs.existsSync(fileDoc.path)) {
            try { fs.unlinkSync(fileDoc.path); } catch (e) { console.error('Failed to delete file on disk:', e); }
        }

        return res.status(200).json({ success: true, message: 'File deleted' });
    } catch (error) {
        console.error('Error deleting file:', error);
        return res.status(500).json({ success: false, message: 'Error deleting file', error: error.message });
    }
};

// Delete a message by ID
const deleteMessage = async (req, res) => {
    try {
        const { messageId } = req.params;
        const Message = require('../models/Message');
        const messageDoc = await Message.findByIdAndDelete(messageId);
        if (!messageDoc) return res.status(404).json({ success: false, message: 'Message not found' });

        console.log(`[ADMIN] Deleted message: ${messageId}`);
        return res.status(200).json({ success: true, message: 'Message deleted', messageId });
    } catch (error) {
        console.error('Error deleting message:', error);
        return res.status(500).json({ success: false, message: 'Error deleting message', error: error.message });
    }
};

module.exports = {
    getUsers,
    getAllMessages,
    getAllLocations,
    getAllFiles,
    deleteFile,
    deleteMessage,
};
