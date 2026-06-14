# Quick Reference: File Upload "No Route to Host" Fix

## 🔴 Problem
```
Upload error: No route to host
```
- Occurs only on mobile, not web
- File upload fails immediately

## 🟢 Root Causes Fixed

| Issue | Fix | File |
|-------|-----|------|
| Missing network permissions | Added `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE` | `AndroidManifest.xml` |
| Double `http://` in URLs | URL cleanup in `getBaseUrl()` | `app_config.dart` |
| Trailing slashes in URLs | Removed by AppConfig | `app_config.dart` |
| localhost on mobile device | Validation + error thrown | `chat_page.dart`, `mobile_socket_service.dart` |
| Server not listening to mobile | Changed to listen on `0.0.0.0` | `server.js` |
| No URL validation | Added logging and checks | Multiple files |

## 🧪 How to Test

### 1. Start Server
```bash
cd server
npm start
```
**Look for:** `📍 Listening on: 0.0.0.0:5000`

### 2. Connect Mobile to Server
- Open app → "Connect to Server"
- Enter: `192.168.1.100` (or your actual LAN IP)
- Port: `5000`
- Press "Connect"

### 3. Test File Upload
- Open chat
- Select file
- Send

### 4. Check Console Logs
**Correct sequence:**
```
🌐 Raw Server URL: http://192.168.1.100:5000
✅ URL format validated
1️⃣ Initializing upload...
   POST URL: http://192.168.1.100:5000/upload/init
   Status: 200
✅ Init success! FileId: abc123
2️⃣ Uploading X.X MB in chunks...
✅ All chunks uploaded successfully!
```

**ERROR signs to avoid:**
```
❌ Upload error: No route to host
❌ URL has double protocol: http://http://...
⚠️ WARNING: Using localhost URL on mobile device
❌ ERROR: Server URL is localhost
```

## 📋 Files Changed

1. **AndroidManifest.xml** - Added network permissions
2. **app_config.dart** - URL cleaning + validation
3. **chat_page.dart** - Upload URL validation logging
4. **file_preview_page.dart** - Preview URL validation
5. **mobile_socket_service.dart** - Socket URL validation
6. **server.js** - Listen on 0.0.0.0 instead of default

## ✅ Expected Results

After fix:
- ✅ File upload completes without "No route to host"
- ✅ Console shows clean LAN IP URL (not localhost)
- ✅ File appears once in sender and receiver chat
- ✅ File preview loads successfully
- ✅ Download works properly

## ❌ If Still Getting Error

1. **Check server logs:**
   ```
   npm start
   ```
   Should show: `📍 Listening on: 0.0.0.0:5000`

2. **Check mobile logs:**
   - Open Flutter console
   - Look for "Raw Server URL: http://XXX:5000"
   - Should NOT be `localhost` or `127.0.0.1`

3. **Verify mobile device is on same network:**
   - Ping server IP from phone (if possible)
   - Try connecting to `http://192.168.1.100:5000/health` in browser

4. **Check saved IP in app:**
   - Open "Connect to Server" page
   - Verify it shows your actual LAN IP
   - NOT showing localhost

## 📞 Support

If error persists, check:
1. ✅ Server listening on `0.0.0.0:5000`
2. ✅ Mobile saved correct LAN IP (not localhost)
3. ✅ Both devices on same WiFi network
4. ✅ Firewall not blocking port 5000
5. ✅ Console shows clean URL (not double `http://`)

