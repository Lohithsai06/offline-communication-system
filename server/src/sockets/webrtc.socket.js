const CallSession = require('../models/CallSession');
const User = require('../models/User');
const { v4: uuidv4 } = require('uuid');

const registerWebRTCHandlers = (io, socket) => {
    
    // Handle call offer (initiate call)
    socket.on('call:offer', async (data) => {
        try {
            const { to, from, offer, type } = data; // type = 'voice' | 'video'
            const callId = uuidv4();

            // Look up user names
            const fromUser = await User.findOne({ deviceId: from });
            const toUser = await User.findOne({ deviceId: to });

            // Create call session in DB (status="ringing")
            const callSession = new CallSession({
                callId,
                fromUserId: from,
                fromUserName: fromUser?.username || 'Unknown',
                toUserId: to,
                toUserName: toUser?.username || 'Unknown',
                type: type || 'voice',
                status: 'ringing'
            });
            await callSession.save();

            // Emit to receiver (legacy event) and also emit 'call:offer' for clients listening
            const payload = {
                from,
                fromUserName: fromUser?.username || 'Unknown',
                to,
                offer,
                type,
                callId
            };
            io.to(to).emit('call:incoming', payload);
            io.to(to).emit('call:offer', payload);

            // Notify admin room with full call session
            io.to('admin').emit('call:update', callSession.toObject());

            console.log(`Call initiated: ${from} -> ${to} (${type}) [${callId}]`);

        } catch (error) {
            console.error('Error handling call:offer:', error);
            socket.emit('call:error', { error: 'Failed to initiate call' });
        }
    });

    // Handle call answer (accept call)
    socket.on('call:answer', async (data) => {
        try {
            const { to, from, answer, callId } = data;

            // Update call session to active with timestamp
            const callSession = await CallSession.findOne({ callId });
            if (callSession) {
                callSession.status = 'active';
                callSession.startedAt = new Date();
                await callSession.save();
                
                // Notify admin with updated session
                io.to('admin').emit('call:update', callSession.toObject());
            }

            // Emit to caller
            io.to(to).emit('call:accepted', {
                from,
                to,
                answer,
                callId
            });

            console.log(`Call answered: ${callId}`);

        } catch (error) {
            console.error('Error handling call:answer:', error);
        }
    });

    // Handle ICE candidate exchange
    socket.on('call:candidate', (data) => {
        try {
            const { to, from, candidate, callId } = data;

            // Forward ICE candidate to the other peer
            io.to(to).emit('call:candidate', {
                from,
                candidate,
                callId
            });

        } catch (error) {
            console.error('Error handling call:candidate:', error);
        }
    });

    // Handle call rejection
    socket.on('call:reject', async (data) => {
        try {
            const { to, from, callId } = data;

            // Update call session to rejected
            const callSession = await CallSession.findOne({ callId });
            if (callSession) {
                callSession.status = 'rejected';
                callSession.endedAt = new Date();
                await callSession.save();
                
                // Notify admin
                io.to('admin').emit('call:update', callSession.toObject());
            }

            // Notify caller
            io.to(to).emit('call:rejected', {
                from,
                callId
            });

            console.log(`Call rejected: ${callId}`);

        } catch (error) {
            console.error('Error handling call:reject:', error);
        }
    });

    // Handle call end
    socket.on('call:end', async (data) => {
        try {
            const { to, from, callId } = data;

            // Update call session to ended
            const callSession = await CallSession.findOne({ callId });
            if (callSession) {
                callSession.status = 'ended';
                callSession.endedAt = new Date();
                await callSession.save();
                
                // Notify admin and emit call log
                io.to('admin').emit('call:update', callSession.toObject());
                io.to('admin').emit('call:log', callSession.toObject());
            }

            // Notify the other peer
            io.to(to).emit('call:ended', {
                from,
                callId
            });

            console.log(`Call ended: ${callId} (duration: ${callSession?.duration}s)`);

        } catch (error) {
            console.error('Error handling call:end:', error);
        }
    });

    // Admin force-end call
    socket.on('admin:forceEndCall', async (data) => {
        try {
            const { callId, fromUserId, toUserId } = data;
            
            console.log(`Admin force-ending call: ${callId}`);

            // Update call session
            const callSession = await CallSession.findOne({ callId });
            if (callSession) {
                callSession.status = 'ended';
                callSession.endedAt = new Date();
                await callSession.save();
                
                // Notify admin
                io.to('admin').emit('call:update', callSession.toObject());
                io.to('admin').emit('call:log', callSession.toObject());
            }

            // Force end call for both users
            io.to(fromUserId).emit('call:ended', { 
                reason: 'admin',
                callId,
                message: 'Call ended by administrator'
            });
            
            io.to(toUserId).emit('call:ended', { 
                reason: 'admin',
                callId,
                message: 'Call ended by administrator'
            });

            console.log(`Call ${callId} force-ended by admin`);

        } catch (error) {
            console.error('Error handling admin:forceEndCall:', error);
        }
    });

    // Legacy support for old event names
    socket.on('offer', (data) => {
        socket.to(data.to).emit('offer', data);
    });

    socket.on('answer', (data) => {
        socket.to(data.to).emit('answer', data);
    });

    socket.on('ice-candidate', (data) => {
        socket.to(data.to).emit('ice-candidate', data);
    });
};

module.exports = registerWebRTCHandlers;
