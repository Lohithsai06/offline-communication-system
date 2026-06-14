const express = require('express');
const cors = require('cors');
const mongoose = require('mongoose');
const path = require('path');
const app = express();

// Load routes
const authRoutes = require('./routes/auth.routes');
const uploadRoutes = require('./routes/upload.routes');
const messageRoutes = require('./routes/message.routes');
const locationRoutes = require('./routes/location.routes');
const checkpointRoutes = require('./routes/checkpoint.routes');
const adminRoutes = require('./routes/admin.routes');
// const filesRoutes = require('./routes/files.routes'); // Not used - using express.static instead
const statsRoutes = require('./routes/stats.routes');
const callRoutes = require('./routes/call.routes');
const serverRoutes = require('./routes/server.routes');
const alertRoutes = require('./routes/alert.routes');

// Enable CORS for all routes
app.use(cors({
    origin: '*',
    methods: ['GET', 'POST', 'PUT', 'DELETE', 'OPTIONS'],
    allowedHeaders: ['Content-Type', 'Authorization', 'Range'],
    exposedHeaders: ['Content-Range', 'Accept-Ranges', 'Content-Length']
}));

// Body parsing middleware
app.use(express.json());

// Health check endpoint
app.get('/health', (req, res) => {
    const dbStatus = mongoose.connection.readyState;
    const dbStatusText = {
        0: 'disconnected',
        1: 'connected',
        2: 'connecting',
        3: 'disconnecting'
    }[dbStatus] || 'unknown';

    res.json({
        status: 'ok',
        timestamp: new Date().toISOString(),
        database: {
            status: dbStatusText,
            connected: dbStatus === 1,
            name: mongoose.connection.name || 'N/A',
            host: mongoose.connection.host || 'N/A'
        },
        server: {
            uptime: process.uptime(),
            memory: process.memoryUsage(),
            nodeVersion: process.version
        }
    });
});

app.use('/auth', authRoutes);
app.use('/upload', uploadRoutes);
app.use('/messages', messageRoutes);
app.use('/location', locationRoutes);
app.use('/checkpoint', checkpointRoutes);
app.use('/admin', adminRoutes);
app.use('/stats', statsRoutes);
app.use('/calls', callRoutes);
app.use('/alerts', alertRoutes);
app.use('/', serverRoutes);

module.exports = app;
