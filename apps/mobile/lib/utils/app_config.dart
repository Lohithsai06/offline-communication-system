import 'package:shared_preferences/shared_preferences.dart';

class AppConfig {
  // Default BASE_URL for fallback
  // Use emulator-friendly default; real devices should override via settings
  static const String DEFAULT_BASE_URL = 'http://10.0.2.2:5000';

  // Get the saved server URL from SharedPreferences
  // Ensures clean URL: no double http://, no trailing slash
  static Future<String> getBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    var serverIp = prefs.getString('SERVER_IP');

    // If no saved URL, use default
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
    if (serverIp.contains('https://https://')) {
      serverIp = serverIp.replaceAll('https://https://', 'https://');
    }

    // Ensure URL starts with http:// or https://
    if (!serverIp.startsWith('http://') && !serverIp.startsWith('https://')) {
      serverIp = 'http://$serverIp';
    }

    return serverIp;
  }

  // For synchronous access (use with caution, may return default)
  static String get BASE_URL => DEFAULT_BASE_URL;
}
