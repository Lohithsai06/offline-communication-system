const { Server } = require('socket.io');
const registerMessageHandlers = require('./message.socket');
const locationSocket = require('./location.socket');
const webrtcSocket = require('./webrtc.socket');
const adminSocket = require('./admin.socket');

const initializeSockets = (server) => {
    const io = new Server(server, {
        cors: {
            origin: '*',
        },
    });

    // Make the io instance available globally for controllers to emit events
    global.io = io;

    io.on('connection', (socket) => {
        console.log('✅ User connected:', socket.id);

        // Get deviceId from handshake query and join room
        const deviceId = socket.handshake.query.deviceId;
        if (deviceId) {
            socket.join(deviceId);
            console.log(`🏠 Device ${deviceId} joined room ${deviceId}`);
            
            // List all rooms this socket is in
            const rooms = Array.from(socket.rooms);
            console.log(`📋 Socket ${socket.id} is in rooms:`, rooms);
        } else {
            console.log('⚠️ WARNING: No deviceId in connection handshake!');
        }

        // Check if this is an admin connection and join admin room
        const role = socket.handshake.query.role;
        if (role === 'admin') {
            socket.join('admin');
            console.log(`👨‍💼 Admin ${socket.id} joined admin room`);
        }

        // Handle explicit room join requests (redundant but safe)
        socket.on('join-room', (roomId) => {
            socket.join(roomId);
            console.log(`🔄 Socket ${socket.id} explicitly joined room ${roomId}`);
        });

        registerMessageHandlers(io, socket);
        locationSocket(io, socket);
        webrtcSocket(io, socket);
        adminSocket(io, socket);

        socket.on('disconnect', () => {
            console.log('❌ User disconnected:', socket.id);
            if (deviceId) {
                console.log(`👋 Device ${deviceId} left room`);
            }
        });
    });
};

module.exports = initializeSockets;
