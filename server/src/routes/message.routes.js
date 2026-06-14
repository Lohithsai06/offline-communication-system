const express = require('express');
const router = express.Router();
const messageController = require('../controllers/message.controller');
const Message = require('../models/Message');
const User = require('../models/User');

// Routes for message handling
router.get('/history/:user1/:user2', messageController.getHistory);
router.post('/send', messageController.sendMessage);
router.get('/latest', messageController.getLatestMessages);

// Conversation by roomId
router.get('/conversation/:roomId', messageController.getConversation);

// GET /messages - Fetch all messages for admin dashboard
router.get('/', async (req, res) => {
  try {
    console.log('[MESSAGES] Fetching all messages from MongoDB...');
    
    // Get all messages sorted by timestamp DESC
    const messages = await Message.find()
      .sort({ timestamp: -1, createdAt: -1 })
      .lean();

    console.log(`[MESSAGES] Found ${messages.length} messages`);

    // Enrich messages with usernames
    const enrichedMessages = await Promise.all(
      messages.map(async (msg) => {
        const fromUser = await User.findOne({ deviceId: msg.from || msg.senderId }).select('username').lean();
        const toUser = await User.findOne({ deviceId: msg.to || msg.receiverId }).select('username').lean();
        
        return {
          _id: msg._id,
          from: msg.from || msg.senderId,
          to: msg.to || msg.receiverId,
          fromUsername: fromUser?.username || msg.from || msg.senderId || 'Unknown',
          toUsername: toUser?.username || msg.to || msg.receiverId || 'Unknown',
          type: msg.type || 'text',
          content: msg.content || '',
          fileId: msg.fileId,
          timestamp: msg.timestamp || msg.createdAt,
        };
      })
    );

    res.json({
      success: true,
      total: enrichedMessages.length,
      messages: enrichedMessages,
      timestamp: new Date(),
    });
    console.log('[MESSAGES] Response sent successfully');
  } catch (error) {
    console.error('[MESSAGES] Error:', error);
    res.status(500).json({ success: false, error: error.message });
  }
});

module.exports = router;
