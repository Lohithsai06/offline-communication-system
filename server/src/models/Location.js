const mongoose = require('mongoose');
const { Schema } = mongoose;

const LocationSchema = new Schema({
  deviceId: { type: String, required: true, index: true },
  lat: { type: Number, required: true },
  lon: { type: Number, required: true },
  accuracy: { type: Number, required: true },
  battery: { type: Number },
  rssi: { type: Number },
  timestamp: { type: Date, default: Date.now }
});

module.exports = mongoose.model('Location', LocationSchema);
// legacy duplicate removed
