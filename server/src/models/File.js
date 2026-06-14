const mongoose = require('mongoose');

const fileSchema = new mongoose.Schema({
    fileId: {
        type: String,
        required: true,
    },
    filename: {
        type: String,
        required: true,
    },
    size: {
        type: Number,
        required: true,
    },
    uploader: {
        type: String,
        required: true,
    },
    path: {
        type: String,
        required: true,
    },
    completed: {
        type: Boolean,
        default: false,
    },
    target: {
        type: String,
        required: false,
    },
    clientId: {
        type: String,
        required: false,
    },
    timestamp: {
        type: Date,
        default: Date.now,
    },
});

module.exports = mongoose.model('File', fileSchema);
