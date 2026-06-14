const Location = require('../models/Location');
const Checkpoint = require('../models/Checkpoint');
const { v4: uuidv4 } = require('uuid');

/**
 * Register location & checkpoint socket handlers
 * @param {import('socket.io').Server} io
 * @param {import('socket.io').Socket} socket
 */
module.exports = function registerLocationHandlers(io, socket) {
    // location:update -> save location, emit to admin room and ack sender
    socket.on('location:update', async (data) => {
        try {
            const { deviceId, lat, lon, accuracy, battery, rssi } = data || {};
            if (!deviceId || lat === undefined || lon === undefined || accuracy === undefined) {
                socket.emit('location:ack', { ok: false, message: 'Missing required fields' });
                return;
            }

            const location = new Location({ deviceId, lat, lon, accuracy, battery, rssi });
            await location.save();

            // emit to admin room and to device room
            try {
                io.to('admin').emit('location:new', location);
                io.to(deviceId).emit('location:ack', { ok: true, locationId: location._id });
            } catch (emitErr) {
                console.error('Emit error (location):', emitErr);
            }
        } catch (error) {
            console.error('Error saving location via socket:', error);
            socket.emit('location:ack', { ok: false, message: error.message });
        }
    });

    // checkpoint:create -> create checkpoint, emit to admin and ack device
    socket.on('checkpoint:create', async (data) => {
        try {
            const { deviceId, lat, lon, label, note } = data || {};
            if (!deviceId || lat === undefined || lon === undefined || !label) {
                socket.emit('checkpoint:ack', { ok: false, message: 'Missing required fields' });
                return;
            }

            const checkpointId = uuidv4();
            const checkpoint = new Checkpoint({ checkpointId, deviceId, lat, lon, label, note });
            await checkpoint.save();

            try {
                io.to('admin').emit('checkpoint:new', checkpoint);
                io.to(deviceId).emit('checkpoint:ack', checkpoint);
            } catch (emitErr) {
                console.error('Emit error (checkpoint):', emitErr);
            }

        } catch (error) {
            console.error('Error creating checkpoint via socket:', error);
            socket.emit('checkpoint:ack', { ok: false, message: error.message });
        }
    });
};
