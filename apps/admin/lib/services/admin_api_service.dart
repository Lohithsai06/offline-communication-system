import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AdminApiService {
  static final AdminApiService _instance = AdminApiService._internal();
  factory AdminApiService() => _instance;
  AdminApiService._internal();

  Future<String?> _getServerIp() async {
    final prefs = await SharedPreferences.getInstance();
    // Prefer unified key 'SERVER_IP'
    final current = prefs.getString('SERVER_IP');
    if (current != null && current.isNotEmpty) return current;
    // Fallback to legacy key
    final legacy = prefs.getString('server_url');
    if (legacy != null && legacy.isNotEmpty) {
      await prefs.setString('SERVER_IP', legacy);
      return legacy;
    }
    return null;
  }

  Future<List<dynamic>> fetchUsers() async {
    try {
      final serverIp = await _getServerIp();
      if (serverIp == null || serverIp.isEmpty) {
        debugPrint('ADMIN ERROR: Server IP is null or empty');
        return [];
      }

      String cleanIp = serverIp.replaceAll('http://', '').replaceAll('https://', '');
      if (cleanIp.endsWith('/')) {
        cleanIp = cleanIp.substring(0, cleanIp.length - 1);
      }
      final url = Uri.parse('http://$cleanIp/admin/users');
      debugPrint('Fetching users from: $url');

      final response = await http.get(url).timeout(
        const Duration(seconds: 5),
        onTimeout: () {
          debugPrint('ADMIN ERROR: Connection timed out');
          throw TimeoutException('Connection timed out');
        },
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        debugPrint('ADMIN ERROR: Failed to load users. Status: ${response.statusCode}');
        return [];
      }
    } catch (e) {
      debugPrint('ADMIN ERROR: $e');
      return [];
    }
  }

  Future<bool> checkConnection() async {
    try {
      final serverIp = await _getServerIp();
      if (serverIp == null || serverIp.isEmpty) return false;

      String cleanIp = serverIp.replaceAll('http://', '').replaceAll('https://', '');
      if (cleanIp.endsWith('/')) {
        cleanIp = cleanIp.substring(0, cleanIp.length - 1);
      }

      final response = await http.get(
        Uri.parse('http://$cleanIp/server-info'),
      ).timeout(const Duration(seconds: 3));

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('ADMIN ERROR: Connection check failed: $e');
      return false;
    }
  }

  Future<List<dynamic>> fetchFiles() async {
    try {
      final serverIp = await _getServerIp();
      if (serverIp == null || serverIp.isEmpty) return [];

      String cleanIp = serverIp.replaceAll('http://', '').replaceAll('https://', '');
      if (cleanIp.endsWith('/')) {
        cleanIp = cleanIp.substring(0, cleanIp.length - 1);
      }
      final url = Uri.parse('http://$cleanIp/admin/files/all');
      final response = await http.get(url).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      return [];
    } catch (e) {
      debugPrint('ADMIN ERROR fetching files: $e');
      return [];
    }
  }

  Future<List<dynamic>> fetchLatestMessages() async {
    try {
      final serverIp = await _getServerIp();
      if (serverIp == null || serverIp.isEmpty) return [];

      String cleanIp = serverIp.replaceAll('http://', '').replaceAll('https://', '');
      if (cleanIp.endsWith('/')) {
        cleanIp = cleanIp.substring(0, cleanIp.length - 1);
      }
      final url = Uri.parse('http://$cleanIp/messages/latest');
      final response = await http.get(url).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      return [];
    } catch (e) {
      debugPrint('ADMIN ERROR fetching latest messages: $e');
      return [];
    }
  }

  Future<bool> deleteFile(String fileId) async {
    try {
      final serverIp = await _getServerIp();
      if (serverIp == null || serverIp.isEmpty) return false;

      String cleanIp = serverIp.replaceAll('http://', '').replaceAll('https://', '');
      if (cleanIp.endsWith('/')) {
        cleanIp = cleanIp.substring(0, cleanIp.length - 1);
      }
      final url = Uri.parse('http://$cleanIp/admin/files/$fileId');
      final response = await http.delete(url).timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('ADMIN ERROR deleting file: $e');
      return false;
    }
  }

  /// Public helper to get the server base URL (adds http:// if needed)
  Future<String?> getServerBaseUrl() async {
    final s = await _getServerIp();
    if (s == null) return null;
    String cleanIp = s.replaceAll('http://', '').replaceAll('https://', '');
    if (cleanIp.endsWith('/')) {
      cleanIp = cleanIp.substring(0, cleanIp.length - 1);
    }
    return 'http://$cleanIp';
  }
}
