const Message = require('../models/Message');

/**
 * Save a new message to the database
 * @param {Object} data - Message data { from, to, type, content, fileId }
 * @returns {Promise<Object>} Saved message object
 */
const saveMessage = async (data) => {
    try {
        // Expected input: { senderId, receiverId, type, content, fileUrl, roomId }
        console.log('💾 Attempting to save message:', { senderId: data.senderId, receiverId: data.receiverId, type: data.type });

        const User = require('../models/User');

        let senderName = data.senderId;
        let receiverName = data.receiverId;

        try {
            const sender = await User.findOne({ deviceId: data.senderId }).lean();
            if (sender) senderName = sender.name || sender.username || data.senderId;
        } catch (e) {
            console.log('⚠️  Could not fetch sender info:', e.message);
        }

        try {
            const receiver = await User.findOne({ deviceId: data.receiverId }).lean();
            if (receiver) receiverName = receiver.name || receiver.username || data.receiverId;
        } catch (e) {
            console.log('⚠️  Could not fetch receiver info:', e.message);
        }

        // If roomId not provided, create deterministic roomId
        let roomId = data.roomId;
        if (!roomId && data.senderId && data.receiverId) {
            const ids = [data.senderId, data.receiverId].sort();
            roomId = `${ids[0]}_${ids[1]}`;
        }

        const messageObj = {
            senderId: data.senderId || data.from,
            receiverId: data.receiverId || data.to,
            from: data.from || data.senderId,
            to: data.to || data.receiverId,
            senderName,
            receiverName,
            type: data.type,
            content: data.content || '',
            fileUrl: data.fileUrl || '',
            fileId: data.fileId,
            roomId,
            timestamp: data.timestamp || new Date(),
            delivered: data.delivered || false,
            read: data.read || false
        };

        // Prevent duplicates: check for existing identical message within short window
        const exists = await Message.findOne({
            $or: [
                { senderId: messageObj.senderId, receiverId: messageObj.receiverId },
                { from: messageObj.from, to: messageObj.to }
            ],
            content: messageObj.content,
            timestamp: { $gte: new Date(Date.now() - 1000 * 60) }
        }).lean();

        if (exists) {
            console.log('⚠️ Duplicate message detected, returning existing message id:', exists._id);
            return exists;
        }

        const message = new Message(messageObj);
        const savedMessage = await message.save();

        console.log(`✅ Message saved successfully with ID: ${savedMessage._id}`);
        return savedMessage;
    } catch (error) {
        console.error('❌ Error saving message to database:', error);
        throw error;
    }
};

/**
 * Get chat history between two users
 * @param {String} user1 - First user ID
 * @param {String} user2 - Second user ID
 * @returns {Promise<Array>} Array of messages sorted by timestamp
 */
const getChatHistory = async (user1, user2) => {
    try {
        const messages = await Message.find({
            $or: [
                { from: user1, to: user2 },
                { from: user2, to: user1 },
                { senderId: user1, receiverId: user2 },
                { senderId: user2, receiverId: user1 }
            ]
        }).sort({ timestamp: 1 });

        return messages;
    } catch (error) {
        console.error('Error fetching chat history:', error);
        throw error;
    }
};

/**
 * Delete a message by ID
 * @param {String} messageId - Message ID to delete
 * @returns {Promise<Boolean>} Success boolean
 */
const deleteMessage = async (messageId) => {
    try {
        const result = await Message.findByIdAndDelete(messageId);
        return !!result;
    } catch (error) {
        console.error('Error deleting message:', error);
        throw error;
    }
};

module.exports = {
    saveMessage,
    getChatHistory,
    deleteMessage
};
