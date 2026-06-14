const { getChatHistory, saveMessage } = require('../services/message.service');
const User = require('../models/User');
const Message = require('../models/Message');

// Get message history between two users
const getHistory = async (req, res) => {
    try {
        const { user1, user2 } = req.params;
        if (!user1 || !user2) {
            return res.status(400).json({ success: false, message: 'user1 and user2 required' });
        }

        const messages = await Message.find({
            $or: [
                { from: user1, to: user2 },
                { from: user2, to: user1 },
                { senderId: user1, receiverId: user2 },
                { senderId: user2, receiverId: user1 },
            ],
        })
            .sort({ timestamp: 1, createdAt: 1 })
            .lean();

        res.status(200).json(messages);
    } catch (error) {
        console.error('Error fetching message history:', error);
        res.status(500).json({
            success: false,
            message: 'Error fetching message history',
            error: error.message,
        });
    }
};

// Send a message
// POST /messages/send
const sendMessage = async (req, res) => {
    try {
        const { senderId, receiverId, type, content, fileUrl, roomId } = req.body;
        if (!senderId || !receiverId || !type) {
            return res.status(400).json({ success: false, message: 'senderId, receiverId and type are required' });
        }

        // Validate users exist (at least create placeholder user if not)
        let sender = await User.findOne({ deviceId: senderId }).lean();
        let receiver = await User.findOne({ deviceId: receiverId }).lean();

        if (!sender) {
            // create lightweight user record
            try { await User.create({ username: senderId, deviceId: senderId }); } catch(e){}
            sender = { deviceId: senderId, username: senderId, name: senderId };
        }
        if (!receiver) {
            try { await User.create({ username: receiverId, deviceId: receiverId }); } catch(e){}
            receiver = { deviceId: receiverId, username: receiverId, name: receiverId };
        }

        // Ensure deterministic roomId
        let finalRoomId = roomId;
        if (!finalRoomId) {
            const ids = [senderId, receiverId].sort();
            finalRoomId = `${ids[0]}_${ids[1]}`;
        }

        // Save message (service will dedupe)
        const savedMessage = await saveMessage({
            senderId,
            receiverId,
            type,
            content,
            fileUrl,
            roomId: finalRoomId
        });

        // Emit once: either to room or to sender/receiver; also notify admin
        const io = global.io;
        const payload = (savedMessage && savedMessage.toObject) ? savedMessage.toObject() : savedMessage;
        // Include clientId if passed in the request body so clients can reconcile
        if (req.body && req.body.clientId) payload.clientId = req.body.clientId;
        if (io) {
            if (finalRoomId) {
                io.to(finalRoomId).emit('message:new', payload);
            } else {
                if (receiverId) io.to(receiverId).emit('message:new', payload);
                if (senderId) io.to(senderId).emit('message:new', payload);
            }
            io.to('admin').emit('message:new', payload);
        }

        return res.status(201).json(savedMessage);
    } catch (error) {
        console.error('Error sending message:', error);
        return res.status(500).json({ success: false, message: 'Error sending message', error: error.message });
    }
};

// GET /messages/conversation/:roomId
const getConversation = async (req, res) => {
    try {
        const { roomId } = req.params;
        if (!roomId) return res.status(400).json({ success: false, message: 'roomId required' });

        // Extract deviceIds from roomId (format: deviceA_deviceB)
        const parts = roomId.split('_');
        const query = roomId.includes('_') && parts.length === 2
            ? {
                $or: [
                    { roomId },
                    { from: parts[0], to: parts[1] },
                    { from: parts[1], to: parts[0] },
                    { senderId: parts[0], receiverId: parts[1] },
                    { senderId: parts[1], receiverId: parts[0] }
                ]
              }
            : { roomId };

        const messages = await Message.find(query).sort({ timestamp: 1 }).lean();
        return res.status(200).json({ success: true, messages });
    } catch (error) {
        console.error('Error fetching conversation:', error);
        return res.status(500).json({ success: false, message: 'Error fetching conversation', error: error.message });
    }
};

// GET /messages/latest
const getLatestMessages = async (req, res) => {
    try {
        const limit = parseInt(req.query.limit, 10) || 50;
        const messages = await Message.find()
            .sort({ timestamp: -1, createdAt: -1 })
            .limit(limit)
            .lean();
        return res.status(200).json({ success: true, messages });
    } catch (error) {
        console.error('Error fetching latest messages:', error);
        return res.status(500).json({ success: false, message: 'Error fetching latest messages', error: error.message });
    }
};

module.exports = {
    getHistory,
    sendMessage,
    getConversation,
    getLatestMessages,
};
