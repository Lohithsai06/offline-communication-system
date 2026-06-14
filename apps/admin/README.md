# Admin Desktop App

A beautiful Flutter desktop application for monitoring the offline communication system in real-time.

## Features

- 🎨 **Modern WhatsApp-style UI** with dark/light theme toggle
- 📡 **Real-time message monitoring** via Socket.IO
- 🔍 **Search functionality** to filter messages
- 🏷️ **Filter by message type** (All, Text, Image, File, Location)
- 📊 **Live connection status** indicator
- 🔄 **Auto-scroll** to latest messages
- 💬 **Beautiful message cards** showing sender, receiver, timestamp, and content

## Prerequisites

- Flutter SDK installed and configured for Windows desktop
- Node.js server running on `http://localhost:5000`

## Installation

1. Navigate to the admin folder:
   ```bash
   cd apps/admin
   ```

2. Install dependencies:
   ```bash
   flutter pub get
   ```

## Running the App

Run the application on Windows:
```bash
flutter run -d windows
```

Or build a release version:
```bash
flutter build windows
```

The executable will be in `build/windows/x64/runner/Release/`

## Configuration

To change the server URL, edit `lib/services/admin_socket_service.dart`:
```dart
void _connectToServer() {
  _socketService.connect('http://localhost:5000'); // Change this URL
}
```

## Project Structure

```
lib/
├── main.dart                           # App entry point
├── models/
│   └── message.dart                    # Message data model
├── pages/
│   └── all_messages_page.dart          # Main messages monitor page
├── services/
│   └── admin_socket_service.dart       # Socket.IO service
└── widgets/
    └── (future custom widgets)
```

## Socket Events

The app listens to the following Socket.IO events:

- `message:new` - New message received
- `message:deleted` - Message deleted

## UI Components

### AppBar
- Title: "Admin - Messages Monitor"
- Theme toggle button
- Connection status indicator

### Search Bar
- Real-time search across sender, receiver, and content
- Clear button

### Filter Chips
- All
- Text
- Image
- File
- Location

### Message Cards
- Sender and receiver device IDs
- Message type icon and badge
- Timestamp (date and time)
- Message content
- File ID (if applicable)

### Floating Action Button
- Refresh and scroll to bottom

## Theme

The app supports both light and dark themes:
- **Dark Theme**: WhatsApp-inspired dark green (#00A884) with dark backgrounds
- **Light Theme**: Clean white with accent colors

## Dependencies

- `socket_io_client: ^2.0.3+1` - Real-time Socket.IO connection
- `intl: ^0.19.0` - Date and time formatting
