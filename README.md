# Offline Communication System

A complete offline LAN-based communication system with real-time messaging, file sharing, location tracking, and **WebRTC voice/video calling**.

## 🚀 Features

### Core Communication
- ✅ **Real-time messaging** (text, files, media)
- ✅ **File sharing** with preview and download
- ✅ **Voice & Video Calling** (WebRTC peer-to-peer)
- ✅ **Location tracking** with geofencing
- ✅ **Checkpoint management**
- ✅ **User authentication** and device management

### Mobile App (Flutter)
- One-to-one chat with typing indicators
- Voice and video calling with camera controls
- File picker and media gallery
- Real-time location updates with map view
- QR code scanning for quick pairing
- Offline-first architecture with local caching

### Admin Panel (Flutter Desktop/Web)
- **Dashboard** with real-time statistics
- **Messages Monitor** - view all conversations
- **Files Manager** - browse and manage shared files
- **Call Monitor** - track active calls and history
- **User Management** - view connected devices
- **Alerts Monitor** - geofence and range warnings
- Real-time updates via WebSocket

### Server (Node.js + MongoDB)
- Socket.IO for real-time communication
- WebRTC signaling server for calls
- RESTful API for data access
- File upload/download with streaming
- Location and checkpoint tracking
- Call logging and statistics

## 📁 Structure

- **server**: Backend Node.js application with Socket.IO and WebRTC signaling
- **apps/mobile**: Flutter mobile app for Android/iOS
- **apps/admin**: Flutter desktop/web admin panel
- **database**: MongoDB data and backups

## 🔧 Setup & Installation

### Prerequisites
- Node.js v14+
- MongoDB
- Flutter SDK
- Android Studio / Xcode (for mobile)

### Quick Start

#### 1. Server Setup
```bash
cd server
npm install
npm run dev
```

#### 2. Mobile App
```bash
cd apps/mobile
flutter pub get
flutter run
```

#### 3. Admin Panel
```bash
cd apps/admin
flutter pub get
flutter run -d windows  # or chrome, macos, linux
```

## 📚 Documentation

- **[WebRTC Implementation](WEBRTC_IMPLEMENTATION.md)** - Complete calling system architecture
- **[Integration Guide](WEBRTC_INTEGRATION_GUIDE.md)** - API reference and usage
- **[Mobile Integration Steps](WEBRTC_MOBILE_INTEGRATION.md)** - Required code changes

## 🎯 Key Technologies

- **Backend**: Node.js, Express, Socket.IO, MongoDB, Mongoose
- **Frontend**: Flutter, Dart
- **Real-time**: WebSocket (Socket.IO)
- **WebRTC**: flutter_webrtc, peer-to-peer media streaming
- **Storage**: MongoDB (data), File system (uploads)
- **Location**: geolocator, flutter_map

## 🔐 Security Features

- End-to-end encrypted calls (DTLS-SRTP)
- Device-based authentication
- LAN-only operation (no internet required)
- Geofence alerts and range warnings
- Admin monitoring without media interception

## 📊 Admin Dashboard Features

- Total users, active connections, message count, file count
- Active calls with real-time status updates
- Call history with duration and participants
- File manager with search and filters
- Location map with all devices
- Alert monitoring (geofence, range, checkpoint)

## 🎥 WebRTC Calling Features

### Voice Calls
- One-to-one voice communication
- Mute/unmute controls
- Auto-reject after 30 seconds
- Call duration tracking

### Video Calls
- HD video streaming (up to 720p)
- Camera toggle (on/off)
- Camera flip (front/back)
- Picture-in-picture local preview
- Adaptive quality based on bandwidth

### Call Management
- Incoming call screen with accept/reject
- Call history and logs
- Real-time admin monitoring
- Duration and status tracking
- MongoDB-backed call logs

## 🛠️ Development

### Running Tests
```bash
cd server
npm test
```

### Building for Production
```bash
# Mobile
cd apps/mobile
flutter build apk --release

# Admin (Windows)
cd apps/admin
flutter build windows --release
```

## 📱 Platform Support

- **Mobile**: Android, iOS
- **Admin Panel**: Windows, macOS, Linux, Web
- **Server**: Cross-platform (Node.js)

## 🚧 Roadmap

- [ ] Group video/voice calls
- [ ] Call recording
- [ ] Screen sharing
- [ ] Push notifications for background calls
- [ ] Message encryption
- [ ] End-to-end message encryption
- [ ] File encryption
- [ ] Multi-language support

## 📄 License

MIT License - see LICENSE file for details

## 🤝 Contributing

Contributions welcome! Please read CONTRIBUTING.md for guidelines.

## 📞 Support

For issues and questions, please open a GitHub issue or contact the development team.
