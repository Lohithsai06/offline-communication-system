const dotenv = require('dotenv');
const connectDB = require('./config/db');
const app = require('./app');
const http = require('http');
const initializeSockets = require('./sockets');
const { getLocalIpv4 } = require('./utils/network');

dotenv.config();

const PORT = process.env.PORT || 5000;
const LOCAL_IP = getLocalIpv4();

// Store server info globally
global.serverInfo = {
    ip: LOCAL_IP,
    port: PORT,
};

const server = http.createServer(app);

initializeSockets(server);
server.on('error', (err) => {
    if (err && err.code === 'EADDRINUSE') {
        console.error('❌ Port already in use. Shutting down.');
        process.exit(1);
    } else {
        console.error('❌ Server error:', err);
    }
});

// Start server first, then connect to MongoDB
server.listen(PORT, '0.0.0.0', () => {
    console.log('\n========================================');
    console.log('🚀 Server Started Successfully!');
    console.log('========================================');
    console.log(`📡 Local IP: http://${LOCAL_IP}:${PORT}`);
    console.log(`🔌 Port: ${PORT}`);
    console.log(`📍 Listening on: 0.0.0.0:${PORT}`);
    console.log('========================================\n');
    console.log('Share this URL with mobile devices on the same network:');
    console.log(`👉 http://${LOCAL_IP}:${PORT}`);
    console.log('\n');
    
    // Connect to MongoDB after server is listening
    connectDB().catch(err => {
        console.error('MongoDB connection failed, but server will continue:', err.message);
    });
});
