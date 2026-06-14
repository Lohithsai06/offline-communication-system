# 🔧 API Configuration Guide

## How to Configure the Backend URL

The mobile app needs to connect to your backend server. The URL depends on where you're running the app.

---

## 📍 Configuration File

All API URLs are configured in:
```
lib/utils/app_config.dart
```

---

## 🎯 Choose Your Configuration

### 1. **Running on Web (Chrome)** 🌐
```dart
static const String BASE_URL = 'http://localhost:5000';
```
✅ Use this for testing in Chrome browser

---

### 2. **Running on Android Emulator** 📱
```dart
static const String BASE_URL = 'http://10.0.2.2:5000';
```
✅ `10.0.2.2` is the special IP that Android emulator uses to access the host machine's localhost

---

### 3. **Running on iOS Simulator** 🍎
```dart
static const String BASE_URL = 'http://localhost:5000';
```
✅ iOS simulator can access localhost directly

---

### 4. **Running on Real Device (Android/iOS)** 📲

**Step 1:** Find your computer's IP address

**Windows:**
```bash
ipconfig
```
Look for "IPv4 Address" (e.g., `192.168.1.100`)

**Mac/Linux:**
```bash
ifconfig
```
Look for "inet" address (e.g., `192.168.1.100`)

**Step 2:** Update the config
```dart
static const String BASE_URL = 'http://192.168.1.100:5000';
```
Replace `192.168.1.100` with your actual IP address

⚠️ **Important:** Your phone and computer must be on the same WiFi network!

---

## 🔄 Auto-Detection (Advanced)

You can also make the app automatically detect the platform:

```dart
import 'dart:io';

class AppConfig {
  static String get BASE_URL {
    if (Platform.isAndroid) {
      return 'http://10.0.2.2:5000';  // Android Emulator
    } else if (Platform.isIOS) {
      return 'http://localhost:5000';  // iOS Simulator
    } else {
      return 'http://localhost:5000';  // Web/Desktop
    }
  }
}
```

---

## ✅ How to Apply Changes

1. **Edit the file:**
   ```
   lib/utils/app_config.dart
   ```

2. **Change the BASE_URL:**
   ```dart
   static const String BASE_URL = 'http://YOUR_IP:5000';
   ```

3. **Hot restart the app:**
   - Press `R` in the terminal where Flutter is running
   - Or stop and run `flutter run` again

---

## 🧪 Testing the Connection

### 1. **Check if backend is running:**
```bash
# In the server directory
node src/server.js
```
You should see: `Server running on port 5000`

### 2. **Test the API manually:**

**From your browser:**
```
http://localhost:5000/admin/users
```

**From your phone (if using real device):**
```
http://YOUR_IP:5000/admin/users
```

If you see JSON data, the connection works! ✅

---

## 🐛 Troubleshooting

### Problem: "Connection refused" or "Network error"

**Solutions:**
1. ✅ Make sure backend server is running
2. ✅ Check firewall settings (allow port 5000)
3. ✅ Verify you're using the correct IP address
4. ✅ Ensure phone and computer are on same WiFi
5. ✅ Try disabling Windows Firewall temporarily

### Problem: "Socket connection failed"

**Solutions:**
1. ✅ Check BASE_URL in `app_config.dart`
2. ✅ Verify Socket.IO server is running
3. ✅ Check browser console for errors
4. ✅ Try hot restart (press `R`)

### Problem: "Cannot fetch users"

**Solutions:**
1. ✅ Check if `/admin/users` endpoint exists
2. ✅ Verify backend is connected to MongoDB
3. ✅ Check network tab in browser DevTools
4. ✅ Look at backend server logs

---

## 📝 Quick Reference

| Platform | BASE_URL |
|----------|----------|
| Web (Chrome) | `http://localhost:5000` |
| Android Emulator | `http://10.0.2.2:5000` |
| iOS Simulator | `http://localhost:5000` |
| Real Device | `http://YOUR_IP:5000` |

---

## 🎯 Current Configuration

The app is currently configured for:
```dart
BASE_URL = 'http://localhost:5000'
```

This works for:
- ✅ Web (Chrome)
- ✅ iOS Simulator
- ❌ Android Emulator (needs `10.0.2.2`)
- ❌ Real Device (needs your IP)

---

## 🚀 Ready to Test!

1. Make sure backend is running
2. Configure the correct BASE_URL
3. Run the app: `flutter run -d chrome`
4. Try logging in and sending messages!

**Need help?** Check the troubleshooting section above! 👆
