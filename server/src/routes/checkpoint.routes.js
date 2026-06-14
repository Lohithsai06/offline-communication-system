const express = require('express');
const router = express.Router();

// Placeholder checkpoint routes
router.get('/ping', (req, res) => res.json({ success: true, msg: 'checkpoint OK' }));

module.exports = router;
