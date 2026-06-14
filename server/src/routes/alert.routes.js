const express = require('express');
const router = express.Router();

// Placeholder alerts routes
router.get('/', (req, res) => res.json({ success: true, alerts: [] }));

module.exports = router;
