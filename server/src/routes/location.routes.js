const express = require('express');
const router = express.Router();
const locationController = require('../controllers/location.controller');

router.post('/update', locationController.updateLocation);
router.get('/last/:deviceId', locationController.getLastLocation);
router.get('/all', locationController.getAllLatest);

module.exports = router;
