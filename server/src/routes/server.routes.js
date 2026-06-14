const express = require('express');
const router = express.Router();
const uploadController = require('../controllers/upload.controller');

// Get server information (IP and port)
router.get('/server-info', (req, res) => {
    const serverInfo = global.serverInfo || {
        ip: 'localhost',
        port: 5000,
    };

    res.status(200).json({
        success: true,
        ip: serverInfo.ip,
        port: serverInfo.port,
        url: `http://${serverInfo.ip}:${serverInfo.port}`,
        timestamp: new Date().toISOString(),
    });
});

// Provide a friendly file download/stream endpoint at /files/:fileId
router.get('/files/:fileId', uploadController.getFile);

module.exports = router;
