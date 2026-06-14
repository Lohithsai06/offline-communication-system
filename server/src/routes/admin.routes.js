const express = require('express');
const router = express.Router();
const adminController = require('../controllers/admin.controller');

router.get('/users', adminController.getUsers);
router.get('/messages/all', adminController.getAllMessages);
router.get('/locations/all', adminController.getAllLocations);
router.get('/files/all', adminController.getAllFiles);
router.delete('/files/:fileId', adminController.deleteFile);
router.delete('/messages/:messageId', adminController.deleteMessage);

module.exports = router;
