# Mobile App - Offline Communication System

A beautiful Flutter mobile application for offline peer-to-peer communication with real-time messaging.

## Features

### 🔐 Authentication
- **Login & Register** pages with modern gradient UI
- Secure local storage using SharedPreferences
- Auto-login on app restart
- Beautiful splash screen

### 💬 Real-Time Messaging
- **WhatsApp-style chat interface** with message bubbles
- Real-time messaging via Socket.IO
- Offline message storage using SQLite
- Auto-scroll to latest messages
- Message timestamps

### 👥 User Management
- **Chat list** showing all available users
- Search functionality
- Online/offline status indicators
- User avatars with initials

### 📱 UI/UX
- **Modern gradient design** (blue → purple)
- Clean, intuitive interface
- Smooth animations
- Responsive layouts
- Material Design 3

## Project Structure

```
lib/
├── main.dart                           # App entry point with splash screen
├── models/
│   ├── user_model.dart                 # User data model
│   └── message_model.dart              # Message data model
├── pages/
│   ├── login_page.dart                 # Login screen
│   ├── register_page.dart              # Registration screen
│   ├── chat_list_page.dart             # List of users/chats
│   └── chat_page.dart                  # Chat interface
├── services/
│   ├── auth_service.dart               # Authentication & local storage
│   └── mobile_socket_service.dart      # Socket.IO real-time service
├── utils/
│   └── chat_database.dart              # SQLite database for messages
├── widgets/
│   └── (custom widgets)
└── state/
    └── (state management - future)
```

## Installation

1. Navigate to the mobile folder:
   ```bash
   cd apps/mobile
   ```

2. Install dependencies:
   ```bash
   flutter pub get
   ```

3. Enable web platform (for testing in Chrome):
   ```bash
   flutter config --enable-web
   flutter create --platforms=web .
   ```

## Running the App

### On Chrome (Web):
```bash
flutter run -d chrome
```

### On Android Emulator:
```bash
flutter run
```

### On iOS Simulator:
```bash
flutter run
```

## Configuration

Update the server URL in the service files:

**`lib/services/auth_service.dart`:**
```dart
static const String baseUrl = 'http://localhost:5000';
```

**`lib/services/mobile_socket_service.dart`:**
```dart
void connectSocket(String deviceId, {String serverUrl = 'http://localhost:5000'})
```

For mobile devices, replace `localhost` with your computer's IP address.

## Dependencies

- `http: ^1.1.0` - HTTP requests for authentication
- `socket_io_client: ^2.0.3+1` - Real-time Socket.IO connection
- `shared_preferences: ^2.2.2` - Local storage for user data
- `sqflite: ^2.3.0` - SQLite database for offline messages
- `path: ^1.8.3` - Path utilities for database
- `intl: ^0.19.0` - Date and time formatting

## Features in Detail

### Authentication Flow
1. **Splash Screen** - Checks if user is logged in
2. **Login/Register** - Beautiful gradient UI with validation
3. **Auto-save** - User credentials saved locally
4. **Auto-login** - Automatic login on app restart

### Messaging Flow
1. **Chat List** - Shows all available users
2. **Select User** - Tap to open chat
3. **Load History** - Fetches messages from local SQLite
4. **Real-time** - Socket.IO for instant messaging
5. **Offline Storage** - All messages saved locally

### Database Schema

**Messages Table:**
```sql
CREATE TABLE messages (
  id TEXT PRIMARY KEY,
  from_user TEXT NOT NULL,
  to_user TEXT NOT NULL,
  content TEXT NOT NULL,
  type TEXT NOT NULL,
  fileId TEXT,
  timestamp INTEGER NOT NULL
)
```

## Socket Events

### Emitted Events:
- `message:send` - Send a new message

### Listened Events:
- `message:new` - New message received
- `message:deleted` - Message deleted

## UI Screenshots

### Login Page
- Gradient background (blue → purple)
- White card with rounded corners
- Username & password fields
- Loading indicator
- Register link

### Chat List
- Search bar
- Current user info with online status
- List of users with avatars
- Green online indicators

### Chat Page
- AppBar with user info
- WhatsApp-style message bubbles
- Blue bubbles for sent messages (right-aligned)
- White bubbles for received messages (left-aligned)
- Input bar with attach and send buttons
- Timestamps on each message

## Future Enhancements

- [ ] File attachments
- [ ] Image sharing
- [ ] Location sharing
- [ ] Voice messages
- [ ] Group chats
- [ ] Message reactions
- [ ] Read receipts
- [ ] Push notifications
- [ ] End-to-end encryption

## Development Notes

- Uses Material Design 3
- Follows Flutter best practices
- Modular architecture for easy maintenance
- Offline-first approach with local caching
- Real-time updates via streams

## Troubleshooting

### Socket Connection Issues
- Ensure backend server is running
- Check server URL configuration
- For mobile devices, use computer's IP instead of localhost

### Database Issues
- Clear app data to reset database
- Check SQLite permissions on device

### Build Issues
- Run `flutter clean`
- Run `flutter pub get`
- Restart IDE
