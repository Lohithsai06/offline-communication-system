const express = require('express');
const router = express.Router();
const uploadController = require('../controllers/upload.controller');

// Initialize upload and get fileId + chunk size
router.post('/init', express.json(), uploadController.initUpload);

// Receive chunk (raw binary). Use express.raw to access Buffer in req.body
router.post('/:fileId/chunk', express.raw({ type: '*/*', limit: '20mb' }), uploadController.uploadChunk);

// Stream final file back to client
router.get('/files/:fileId', uploadController.getFile);

module.exports = router;
