const mongoose = require('mongoose');

const connectDB = async () => {
    try {
        // Set strictQuery to false to prepare for Mongoose 7
        mongoose.set('strictQuery', false);
        
        const mongoURI = process.env.MONGO_URI || 'mongodb://localhost:27017/offlineCommDB';
        
        console.log(`Attempting to connect to MongoDB at: ${mongoURI}`);
        
        // Remove deprecated options - Mongoose 6+ handles these automatically
        const conn = await mongoose.connect(mongoURI, {
            serverSelectionTimeoutMS: 5000, // 5 second timeout
        });

        console.log(`✅ MongoDB Connected: ${conn.connection.host}`);
        console.log(`📊 Database: ${conn.connection.name}`);
        
        // Handle connection events
        mongoose.connection.on('error', (err) => {
            console.error('❌ MongoDB connection error:', err);
        });
        
        mongoose.connection.on('disconnected', () => {
            console.warn('⚠️  MongoDB disconnected');
        });
        
        mongoose.connection.on('reconnected', () => {
            console.log('✅ MongoDB reconnected');
        });
        
    } catch (error) {
        console.error(`❌ MongoDB Connection Error: ${error.message}`);
        console.error('');
        console.error('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
        console.error('💡 MongoDB Not Connected - 3 Options:');
        console.error('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
        console.error('');
        console.error('1️⃣  Install MongoDB Locally:');
        console.error('   https://www.mongodb.com/try/download/community');
        console.error('   Then run: net start MongoDB');
        console.error('');
        console.error('2️⃣  Use MongoDB Atlas (FREE - Recommended):');
        console.error('   https://www.mongodb.com/cloud/atlas/register');
        console.error('   Get connection string & update .env file');
        console.error('');
        console.error('3️⃣  Use Docker:');
        console.error('   docker run -d -p 27017:27017 --name mongodb mongo');
        console.error('');
        console.error('📖 Full guide: See MONGODB_SETUP.md');
        console.error('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
        console.error('⚠️  Server will continue but messages won\'t be saved');
        console.error('');
        // Don't exit, allow server to run without DB for development
        // process.exit(1);
    }
};

module.exports = connectDB;
