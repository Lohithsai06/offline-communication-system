const { saveMessage, getChatHistory, deleteMessage } = require('../services/message.service');

const registerMessageHandlers = (io, socket) => {
    console.log('Message handlers registered for socket:', socket.id);
    
    // Allow joining conversation rooms
    socket.on('room:join', (data) => {
        try {
            const { roomId } = data;
            if (roomId) {
                socket.join(roomId);
                console.log(`Socket ${socket.id} joined room ${roomId}`);
            }
        } catch (err) {
            console.error('Error joining room:', err);
        }
    });

    socket.on('room:leave', (data) => {
        try {
            const { roomId } = data;
            if (roomId) {
                socket.leave(roomId);
                console.log(`Socket ${socket.id} left room ${roomId}`);
            }
        } catch (err) {
            console.error('Error leaving room:', err);
        }
    });
    
    // Handle sending a new message
    socket.on('message:send', async (data) => {
        try {
            const { from, to, type, content, fileId } = data;
            
            console.log(`📨 Message received - From: ${from}, To: ${to}, Type: ${type}`);

            // Validate required fields
            if (!from || !to || !type) {
                console.error('Missing required fields:', { from, to, type });
                socket.emit('message:error', { error: 'Missing required fields' });
                return;
            }

            // Compute canonical chat room key and include as roomId
            const roomKey = [from, to].sort().join('_');

            // Save message to database (use both field names for compatibility)
            const savedMessage = await saveMessage({
                senderId: from,
                receiverId: to,
                from: from,
                to: to,
                type,
                content,
                fileUrl: fileId || data.fileUrl,
                fileId: fileId,
                roomId: data.roomId || roomKey
            });
            console.log(`✅ Message saved to DB with ID: ${savedMessage._id || savedMessage._id}`);

            // Convert to plain object for socket emission. `saveMessage` may
            // return a Mongoose document or a plain object (when a duplicate
            // was found and `.lean()` was used). Guard against calling
            // `.toObject()` on a plain object to avoid TypeError.
            let messageObj;
            if (savedMessage && typeof savedMessage.toObject === 'function') {
                messageObj = savedMessage.toObject();
            } else {
                // Already a plain object (e.g., returned from .lean())
                messageObj = savedMessage || {};
            }
            // Preserve clientId if provided by the sender so clients can reconcile
            if (data && data.clientId) {
                messageObj.clientId = data.clientId;
            }

            // Ensure canonical fields exist and default values are present
            messageObj.timestamp = messageObj.timestamp || new Date().toISOString();
            messageObj.fileUrl = messageObj.fileUrl || messageObj.url || null;
            messageObj.type = messageObj.type || 'text';

            // Ensure canonical from/to fields exist on the emitted object
            messageObj.from = messageObj.from || messageObj.senderId || data.from || messageObj.sender || null;
            messageObj.to = messageObj.to || messageObj.receiverId || data.to || null;

            // Emit 'message:new' to the chat room (use roomId if present)
            const targetRoom = messageObj.roomId || roomKey;
            io.to(targetRoom).emit('message:new', messageObj);
            console.log(`📤 Message emitted to room: ${targetRoom}`);
            
            // Broadcast stats update to admin
            const { broadcastStats } = require('./index');
            if (broadcastStats) broadcastStats(io);

            console.log(`✅ Message successfully sent from ${from} to ${to}`);

        } catch (error) {
            console.error('❌ Error handling message:send:', error);
            socket.emit('message:error', { error: 'Failed to send message', details: error.message });
        }
    });

    // Handle direct file send events (after upload completes)
    socket.on('file:send', (data) => {
        try {
            const payload = {
                fileId: data.fileId,
                filename: data.filename,
                url: data.url || data.fileUrl,
                fileUrl: data.url || data.fileUrl,
                mimeType: data.mimeType,
                from: data.from,
                fromName: data.fromName || data.from,
                to: data.to,
                toName: data.toName || data.to,
                timestamp: data.timestamp || new Date().toISOString(),
                clientId: data.clientId || null,
            };

            // Compute room key and attach
            const roomKey = [payload.from, payload.to].sort().join('_');
            payload.roomId = data.roomId || roomKey;

            // Emit file:new to the chat room
            io.to(payload.roomId).emit('file:new', payload);
            console.log(`📤 file:new emitted to room: ${payload.roomId}`);
        } catch (e) {
            console.error('file:send handler error:', e);
        }
    });

    // Handle fetching message history
    socket.on('message:history', async (data) => {
        try {
            const { user1, user2 } = data;

            // Get chat history between two users
            const messages = await getChatHistory(user1, user2);

            // Send history back to requesting socket
            socket.emit('message:history:response', messages);

        } catch (error) {
            console.error('Error handling message:history:', error);
            socket.emit('message:error', { error: 'Failed to fetch message history' });
        }
    });

    // Handle deleting a message
    socket.on('message:delete', async (data) => {
        try {
            const { messageId, from, to } = data;

            // Delete message from database
            const success = await deleteMessage(messageId);

            if (success) {
                // Emit deletion event to both users
                io.to(to).emit('message:deleted', { messageId, from, to });
                io.to(from).emit('message:deleted', { messageId, from, to });
            } else {
                socket.emit('message:error', { error: 'Message not found' });
            }

        } catch (error) {
            console.error('Error handling message:delete:', error);
            socket.emit('message:error', { error: 'Failed to delete message' });
        }
    });
};

module.exports = registerMessageHandlers;
