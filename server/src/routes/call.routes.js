const express = require('express');
const router = express.Router();

// Placeholder for call-related routes
router.get('/status', (req, res) => res.json({ success: true, calls: 0 }));

module.exports = router;
