const express = require('express');
const router = express.Router();
const User = require('../models/User');
const Message = require('../models/Message');

// GET /stats/overview - Aggregate real data from MongoDB
router.get('/overview', async (req, res) => {
  try {
    console.log('[STATS] Fetching overview stats from MongoDB...');
    
    // Get total users count
    const totalUsers = await User.countDocuments();
    console.log('[STATS] Total users:', totalUsers);

    // Get active users (defined by lastSeen within last 5 minutes or online status if tracked)
    const fiveMinutesAgo = new Date(Date.now() - 5 * 60 * 1000);
    const activeUsers = await User.countDocuments({
      lastSeen: { $gte: fiveMinutesAgo }
    });
    console.log('[STATS] Active users (last 5 min):', activeUsers);

    // Get messages from today
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    const tomorrow = new Date(today);
    tomorrow.setDate(tomorrow.getDate() + 1);

    const messagesToday = await Message.countDocuments({
      timestamp: { $gte: today, $lt: tomorrow }
    });
    console.log('[STATS] Messages today:', messagesToday);

    // Get files shared (messages with type in ['image', 'file', 'video'])
    const filesShared = await Message.countDocuments({
      type: { $in: ['image', 'file', 'video'] }
    });
    console.log('[STATS] Files shared:', filesShared);

    // Get recent activity (latest 10 messages)
    const recentActivity = await Message.find()
      .sort({ timestamp: -1 })
      .limit(10)
      .lean();

    // Lookup usernames for recent activity
    const enrichedActivity = await Promise.all(
      recentActivity.map(async (msg) => {
        const fromUser = await User.findOne({ deviceId: msg.from }).select('username').lean();
        const toUser = await User.findOne({ deviceId: msg.to }).select('username').lean();
        return {
          ...msg,
          fromUsername: fromUser?.username || 'Unknown',
          toUsername: toUser?.username || 'Unknown',
          displayType: msg.type === 'text' ? 'Message' : msg.type.charAt(0).toUpperCase() + msg.type.slice(1),
        };
      })
    );

    res.json({
      success: true,
      totalUsers,
      activeUsers: activeUsers,
      activeNow: activeUsers,
      messagesToday,
      filesShared,
      recentActivity: enrichedActivity,
      timestamp: new Date(),
      uptime: process.uptime(),
    });
    console.log('[STATS] Response sent successfully');
  } catch (error) {
    console.error('[STATS] Overview error:', error);
    res.status(500).json({ success: false, error: error.message });
  }
});

// GET /stats/messages - Fetch all messages with usernames
router.get('/messages', async (req, res) => {
  try {
    console.log('[STATS] Fetching all messages from MongoDB...');
    
    // Get all messages sorted by timestamp/createdAt DESC (latest first)
    const messages = await Message.find()
      .sort({ timestamp: -1, createdAt: -1 })
      .lean();

    console.log(`[STATS] Found ${messages.length} messages`);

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
          timestamp: msg.timestamp || msg.createdAt,
          createdAt: msg.createdAt || msg.timestamp,
          delivered: msg.delivered || false,
          read: msg.read || false,
          fileUrl: msg.fileUrl || msg.url || '',
          fileId: msg.fileId || '',
        };
      })
    );

    res.json(enrichedMessages);
    console.log('[STATS] Messages sent successfully');
  } catch (error) {
    console.error('[STATS] Messages fetch error:', error);
    res.status(500).json({ success: false, error: error.message });
  }
});

module.exports = router;
