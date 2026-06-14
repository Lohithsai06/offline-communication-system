const express = require('express');
const router = express.Router();
const uploadController = require('../controllers/upload.controller');

// Serve file stream/download via upload controller
router.get('/:fileId', uploadController.getFile);

module.exports = router;
