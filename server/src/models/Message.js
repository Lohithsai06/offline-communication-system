const mongoose = require('mongoose');

const messageSchema = new mongoose.Schema({
  // Support both old and new field names for backward compatibility
  senderId: { type: String, index: true },
  receiverId: { type: String, index: true },
  from: { type: String, index: true },
  to: { type: String, index: true },
  senderName: { type: String, default: '' },
  receiverName: { type: String, default: '' },
  type: { type: String, enum: ['text', 'image', 'file', 'video', 'location'], required: true },
  content: { type: String, default: '' },
  fileUrl: { type: String, default: '' },
  fileId: { type: String },
  roomId: { type: String, index: true },
  timestamp: { type: Date, default: Date.now, index: true },
  delivered: { type: Boolean, default: false },
  read: { type: Boolean, default: false }
}, { strict: false });

// Compound indexes for faster conversation queries
messageSchema.index({ roomId: 1, timestamp: 1 });
messageSchema.index({ senderId: 1, receiverId: 1, timestamp: 1 });
messageSchema.index({ from: 1, to: 1, timestamp: 1 });
messageSchema.index({ to: 1, from: 1, timestamp: 1 });

module.exports = mongoose.model('Message', messageSchema);
