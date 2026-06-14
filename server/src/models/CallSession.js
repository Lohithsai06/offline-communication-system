const mongoose = require('mongoose');
const { Schema } = mongoose;

const CallSessionSchema = new Schema({
  callId: { type: String, required: true, index: true, unique: true },
  fromUserId: { type: String, required: true },
  fromUserName: { type: String },
  toUserId: { type: String, required: true },
  toUserName: { type: String },
  type: { type: String, enum: ['voice', 'video'], default: 'voice' },
  status: { type: String, default: 'ringing' },
  startedAt: { type: Date },
  endedAt: { type: Date },
  duration: { type: Number },
  createdAt: { type: Date, default: Date.now }
});

module.exports = mongoose.model('CallSession', CallSessionSchema);
