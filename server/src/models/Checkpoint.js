const mongoose = require('mongoose');
const { Schema } = mongoose;

const CheckpointSchema = new Schema({
  checkpointId: { type: String, required: true, unique: true },
  deviceId: { type: String, required: true, index: true },
  label: { type: String, required: true },
  lat: { type: Number, required: true },
  lon: { type: Number, required: true },
  note: { type: String },
  timestamp: { type: Date, default: Date.now }
});

module.exports = mongoose.model('Checkpoint', CheckpointSchema);
