const User = require('../models/User');
const Message = require('../models/Message');

module.exports = (io, socket) => {
    // Admin requests stats update
    socket.on('admin:request-stats', async () => {
        try {
            const totalUsers = await User.countDocuments();
            const fiveMinutesAgo = new Date(Date.now() - 5 * 60 * 1000);
            const activeUsers = await User.countDocuments({ lastSeen: { $gte: fiveMinutesAgo } });
            
            const today = new Date();
            today.setHours(0, 0, 0, 0);
            const tomorrow = new Date(today);
            tomorrow.setDate(tomorrow.getDate() + 1);
            const messagesToday = await Message.countDocuments({ timestamp: { $gte: today, $lt: tomorrow } });
            const filesShared = await Message.countDocuments({ type: { $in: ['image', 'file', 'video'] } });

            socket.emit('admin:stats', {
                totalUsers,
                activeUsers,
                messagesToday,
                filesShared,
                timestamp: new Date(),
            });
        } catch (error) {
            console.error('Error gathering admin stats:', error);
            socket.emit('admin:error', { message: 'Failed to gather stats' });
        }
    });

    // Listen for new messages and forward to admin room
    socket.on('message:send', (data) => {
        io.to('admin').emit('messages:new', {
            from: data.from,
            to: data.to,
            type: data.type,
            content: data.content,
            timestamp: new Date(),
        });
    });

    // Listen for new files and forward to admin room
    socket.on('file:uploaded', (data) => {
        io.to('admin').emit('files:new', {
            fileId: data.fileId,
            filename: data.filename,
            uploader: data.uploader,
            size: data.size,
            timestamp: new Date(),
        });
    });

    // Admin joins admin room for receiving broadcasts
    socket.on('admin:join-room', () => {
        socket.join('admin');
        socket.emit('admin:room-joined', { status: 'Admin monitoring active' });
    });

    // Admin leaves admin room
    socket.on('admin:leave-room', () => {
        socket.leave('admin');
        socket.emit('admin:room-left', { status: 'Admin monitoring stopped' });
    });
};
