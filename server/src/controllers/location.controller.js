const Location = require('../models/Location');

/**
 * Update or insert a location report for a device.
 * Expects JSON body: { deviceId, lat, lon, accuracy, battery?, rssi? }
 */
async function updateLocation(req, res) {
  try {
    const { deviceId, lat, lon, accuracy, battery, rssi } = req.body || {};
    if (!deviceId || lat === undefined || lon === undefined || accuracy === undefined) {
      return res.status(400).json({ error: 'Missing required fields' });
    }

    const loc = new Location({ deviceId, lat, lon, accuracy, battery, rssi, timestamp: new Date() });
    await loc.save();

    return res.json({ success: true, location: loc });
  } catch (err) {
    console.error('location.controller.updateLocation error', err);
    return res.status(500).json({ error: 'Internal server error' });
  }
}

/**
 * Get the last known location for a device
 */
async function getLastLocation(req, res) {
  try {
    const { deviceId } = req.params;
    if (!deviceId) return res.status(400).json({ error: 'deviceId required' });

    const loc = await Location.findOne({ deviceId }).sort({ timestamp: -1 }).lean();
    if (!loc) return res.status(404).json({ error: 'Not found' });
    return res.json({ success: true, location: loc });
  } catch (err) {
    console.error('location.controller.getLastLocation error', err);
    return res.status(500).json({ error: 'Internal server error' });
  }
}

/**
 * Get the latest location per device
 */
async function getAllLatest(req, res) {
  try {
    // Aggregate to get the most recent document per deviceId
    const results = await Location.aggregate([
      { $sort: { deviceId: 1, timestamp: -1 } },
      { $group: { _id: '$deviceId', doc: { $first: '$$ROOT' } } },
      { $replaceRoot: { newRoot: '$doc' } },
      { $sort: { timestamp: -1 } }
    ]);
    return res.json({ success: true, locations: results });
  } catch (err) {
    console.error('location.controller.getAllLatest error', err);
    return res.status(500).json({ error: 'Internal server error' });
  }
}

module.exports = {
  updateLocation,
  getLastLocation,
  getAllLatest,
};
