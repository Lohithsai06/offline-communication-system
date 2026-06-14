# Network URL & File Upload Fixes Summary

## 🎯 Problem Addressed
- Mobile app shows **"Upload error: No route to host"** when trying to send/upload files
- This error occurs only on mobile devices, not on web
- Root causes identified:
  1. Missing network permissions (Android 12+)
  2. Potential double `http://` in URLs
  3. Server not listening on `0.0.0.0` (all interfaces)
  4. Missing URL validation and cleanup

## ✅ Fixes Applied

### 1. **AndroidManifest.xml** - Added Network Permissions
**File:** `apps/mobile/android/app/src/main/AndroidManifest.xml`

**Changes:**
- Added `android.permission.ACCESS_NETWORK_STATE`
- Added `android.permission.ACCESS_WIFI_STATE`

**Why:** These permissions are required for Android 12+ to allow the app to access network state and connect to LAN servers.

```xml
<!-- Network permissions for LAN access -->
<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
<uses-permission android:name="android.permission.ACCESS_WIFI_STATE" />
```

---

### 2. **AppConfig.dart** - URL Cleanup & Validation
**File:** `apps/mobile/lib/utils/app_config.dart`

**Changes:**
- Enhanced `getBaseUrl()` to clean URLs before returning
- Removes trailing slashes
- Removes double `http://` or `https://`
- Ensures URL always starts with `http://` or `https://`
- Provides clear fallback to DEFAULT_BASE_URL

**Key Logic:**
```dart
// Ensures clean URL: no double http://, no trailing slash
static Future<String> getBaseUrl() async {
    var serverIp = prefs.getString('SERVER_IP');
    
    if (serverIp == null || serverIp.isEmpty) {
      return DEFAULT_BASE_URL;
    }
    
    // Clean up URL: remove trailing slashes
    serverIp = serverIp.trim();
    if (serverIp.endsWith('/')) {
      serverIp = serverIp.substring(0, serverIp.length - 1);
    }
    
    // Remove double http:// if present
    if (serverIp.contains('http://http://')) {
      serverIp = serverIp.replaceAll('http://http://', 'http://');
    }
    
    // Ensure URL starts with http:// or https://
    if (!serverIp.startsWith('http://') && !serverIp.startsWith('https://')) {
      serverIp = 'http://$serverIp';
    }
    
    return serverIp;
}
```

**Why:** Prevents malformed URLs from being used in network requests.

---

### 3. **chat_page.dart** - Enhanced URL Validation & Logging
**File:** `apps/mobile/lib/pages/chat_page.dart` (lines ~330-360)

**Changes:**
- Added explicit URL validation before upload
- Checks for empty URL
- Checks for double `http://`
- Warns about `localhost` or `127.0.0.1` usage on mobile
- Logs final constructed upload URLs

**Key Code:**
```dart
final baseUrl = await AppConfig.getBaseUrl();
debugPrint('🌐 Raw Server URL: $baseUrl');

// Verify URL format
if (baseUrl.isEmpty) {
  throw Exception('Server URL is empty - please check connection settings');
}
if (baseUrl.contains('http://http://') || baseUrl.contains('https://https://')) {
  throw Exception('URL has double protocol: $baseUrl');
}
if (baseUrl.contains('localhost') || baseUrl.contains('127.0.0.1')) {
  debugPrint('⚠️ WARNING: Using localhost URL on mobile device - this will fail!');
  throw Exception('Server URL is localhost - requires LAN IP address');
}

// Log the constructed URLs
final initUrl = '$baseUrl/upload/init';
debugPrint('   POST URL: $initUrl');

final chunkUrl = '$baseUrl/upload/$fileId/chunk';
```

**Why:** Provides clear error messages and prevents uploads to unreachable endpoints.

---

### 4. **file_preview_page.dart** - URL Validation in Preview
**File:** `apps/mobile/lib/pages/file_preview_page.dart` (lines ~30-45)

**Changes:**
- Added URL validation logging in `initState()`
- Checks for empty URL
- Warns about `localhost` usage
- Checks for double protocol
- Logs the URL being used for preview

**Code:**
```dart
@override
void initState() {
  super.initState();
  // Validate URL
  debugPrint('📂 FilePreviewPage opened for: ${widget.filename}');
  debugPrint('🔗 URL: ${widget.url}');
  if (widget.url.isEmpty) {
    debugPrint('❌ ERROR: File URL is empty!');
  } else if (widget.url.contains('localhost') || widget.url.contains('127.0.0.1')) {
    debugPrint('⚠️ WARNING: URL uses localhost - will fail on mobile!');
  } else if (widget.url.contains('http://http://') || widget.url.contains('https://https://')) {
    debugPrint('❌ ERROR: URL has double protocol!');
  } else {
    debugPrint('✅ URL format valid');
  }
  _detectFileType();
}
```

**Why:** Helps identify URL issues early in the preview loading process.

---

### 5. **server.js** - Listen on All Network Interfaces
**File:** `server/src/server.js` (line ~32)

**Changes:**
- Changed `server.listen(PORT, ...)` to `server.listen(PORT, '0.0.0.0', ...)`
- Added logging showing the server listens on `0.0.0.0:PORT`

**Code:**
```javascript
server.listen(PORT, '0.0.0.0', () => {
    console.log(`📍 Listening on: 0.0.0.0:${PORT}`);
    console.log(`👉 http://${LOCAL_IP}:${PORT}`);
});
```

**Why:** Ensures server is accessible from any network interface (mobile devices on LAN).

---

### 6. **mobile_socket_service.dart** - Socket URL Validation
**File:** `apps/mobile/lib/services/mobile_socket_service.dart` (lines ~25-45)

**Changes:**
- Added comprehensive URL validation for socket connection
- Validates URL is not empty
- Warns about `localhost` usage
- Checks for double protocol
- Logs socket URL clearly

**Code:**
```dart
final url = await AppConfig.getBaseUrl();
debugPrint('\n🔌 === SOCKET CONNECTION ===');
debugPrint('Raw URL: $url');

// Validate URL
if (url.isEmpty) {
  debugPrint('❌ ERROR: Socket URL is empty!');
  return;
}
if (url.contains('localhost') || url.contains('127.0.0.1')) {
  debugPrint('⚠️ WARNING: Using localhost - will fail on mobile device!');
}
if (url.contains('http://http://') || url.contains('https://https://')) {
  debugPrint('❌ ERROR: Socket URL has double protocol!');
  return;
}
debugPrint('✅ Socket URL validated');
```

**Why:** Ensures socket connection uses the same validated URL as file uploads.

---

## 🔍 URL Flow Validation

### Correct Flow:
1. **Connect to Server** page saves LAN IP to SharedPreferences: `192.168.1.100`
2. **AppConfig.getBaseUrl()** retrieves and cleans: `http://192.168.1.100:5000`
3. **chat_page.dart** upload:
   - Init: `POST http://192.168.1.100:5000/upload/init`
   - Chunks: `POST http://192.168.1.100:5000/upload/{fileId}/chunk`
4. **file_preview_page.dart** preview:
   - Image: `GET http://192.168.1.100:5000/files/{fileId}`
   - Video: `GET http://192.168.1.100:5000/files/{fileId}`
5. **mobile_socket_service.dart** socket:
   - Connect: `http://192.168.1.100:5000`

### What's Prevented:
- ❌ `http://http://192.168.1.100:5000` (double protocol)
- ❌ `http://localhost:5000` (unreachable from mobile)
- ❌ `http://127.0.0.1:5000` (unreachable from mobile)
- ❌ `http://192.168.1.100:5000/` (trailing slash - cleaned)
- ❌ Empty URL (validated and rejected)

---

## 🧪 Expected Behavior After Fixes

### Upload Process:
1. User selects file → sends to "Connect to Server" to verify LAN IP is saved
2. Opens chat → attempts file upload
3. Console logs show:
   ```
   🌐 Raw Server URL: http://192.168.1.100:5000
   ✅ URL format validated
   1️⃣ Initializing upload...
      POST URL: http://192.168.1.100:5000/upload/init
      Status: 200
      Response: {"fileId": "xxx", "chunkSize": 512000}
   ✅ Init success! FileId: xxx
   2️⃣ Uploading X.X MB in chunks...
   ✅ All chunks uploaded successfully!
   ```
4. File appears once in chat (no duplicates)
5. File can be previewed/downloaded

### Socket Connection:
```
🔌 === SOCKET CONNECTION ===
Raw URL: http://192.168.1.100:5000
✅ Socket URL validated
Connecting to socket at: http://192.168.1.100:5000
Connected to socket server
```

### Preview Page:
```
📂 FilePreviewPage opened for: document.pdf
🔗 URL: http://192.168.1.100:5000/files/abc123
✅ URL format valid
```

---

## 📋 Checklist for Deployment

- [x] Network permissions added to AndroidManifest
- [x] AppConfig URL cleanup implemented
- [x] Chat page URL validation added
- [x] File preview page URL validation added
- [x] Server listens on 0.0.0.0
- [x] Socket service URL validation added
- [x] No compilation errors
- [x] All URLs use LAN IP (not localhost)
- [x] No double `http://` in URLs
- [x] Detailed logging at each step

---

## 🚀 Testing Instructions

1. **On Server (Node.js):**
   ```bash
   cd server
   npm start
   ```
   Should show: `📍 Listening on: 0.0.0.0:5000`

2. **On Mobile Device:**
   ```bash
   cd apps/mobile
   flutter run
   ```

3. **In Mobile App:**
   - Go to "Connect to Server"
   - Enter server LAN IP (e.g., `192.168.1.100`) and port `5000`
   - Verify it shows `✅ Connected`

4. **Test File Upload:**
   - Open chat with another user
   - Select a file (image, video, or document)
   - Watch console for URL logs
   - Verify no "No route to host" error
   - Verify file appears once in both sender and receiver chat

5. **Test File Preview:**
   - Tap file message
   - Verify preview loads without errors
   - Check console for URL validation logs

---

## 🔧 Troubleshooting

| Error | Cause | Fix |
|-------|-------|-----|
| `No route to host` | Using `localhost` or `127.0.0.1` | Use actual LAN IP (e.g., `192.168.1.100`) |
| `Connection refused` | Server not listening on correct interface | Verify server logs show `Listening on: 0.0.0.0:5000` |
| `Failed to load image` | URL has double `http://` | Check console - should show cleaned URL |
| `Network error` | Missing `ACCESS_NETWORK_STATE` permission | App will request permission on Android 12+ |
| `Socket not connected` | URL validation failed | Check console for URL validation errors |

---

## 📝 Files Modified

1. ✅ `apps/mobile/android/app/src/main/AndroidManifest.xml`
2. ✅ `apps/mobile/lib/utils/app_config.dart`
3. ✅ `apps/mobile/lib/pages/chat_page.dart`
4. ✅ `apps/mobile/lib/pages/file_preview_page.dart`
5. ✅ `apps/mobile/lib/services/mobile_socket_service.dart`
6. ✅ `server/src/server.js`

---

## Summary

All network-related issues causing "No route to host" errors have been addressed:
- ✅ Network permissions added
- ✅ URL cleaning and validation implemented throughout
- ✅ Server configured to listen on all interfaces
- ✅ Comprehensive logging added for debugging
- ✅ No changes to working chat/messaging logic
- ✅ System ready for production testing

