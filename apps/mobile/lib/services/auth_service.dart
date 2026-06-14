import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import '../utils/app_config.dart';

class AuthService {
  Future<Map<String, dynamic>> register(
    String username,
    String password,
  ) async {
    try {
      final baseUrl = await AppConfig.getBaseUrl();
      final response = await http.post(
        Uri.parse('$baseUrl/auth/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'username': username,
          'deviceId': 'device_${DateTime.now().millisecondsSinceEpoch}',
          'password': password,
        }),
      );
      final code = response.statusCode;
      final body = response.body.isNotEmpty ? jsonDecode(response.body) : {};
      if (code == 200 || code == 201) {
        return {'success': true, 'data': body};
      }
      return {
        'success': false,
        'status': code,
        'error': body['message'] ?? 'Registration failed',
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> login(String username, String password) async {
    try {
      final baseUrl = await AppConfig.getBaseUrl();
      final response = await http.post(
        Uri.parse('$baseUrl/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': username, 'password': password}),
      );

      final code = response.statusCode;
      final body = response.body.isNotEmpty ? jsonDecode(response.body) : {};

      if (code == 200) {
        return {'success': true, 'data': body};
      } else if (code == 404) {
        return {
          'success': false,
          'status': 404,
          'error': body['message'] ?? 'User not found',
        };
      } else if (code == 401) {
        return {
          'success': false,
          'status': 401,
          'error': body['message'] ?? 'Wrong password',
        };
      } else {
        return {
          'success': false,
          'status': code,
          'error': body['message'] ?? 'Unable to login',
        };
      }
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<void> saveUserToLocal(UserModel user, String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', token);
    await prefs.setString('userId', user.id);
    await prefs.setString('deviceId', user.deviceId);
    await prefs.setString('username', user.username);
    await prefs.setString('role', user.role);
  }

  Future<UserModel?> getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString('userId');
    final deviceId = prefs.getString('deviceId');
    final username = prefs.getString('username');
    final role = prefs.getString('role');

    if (userId != null && deviceId != null && username != null) {
      return UserModel(
        id: userId,
        deviceId: deviceId,
        username: username,
        role: role ?? 'user',
      );
    }
    return null;
  }

  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('token');
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    // Keep SERVER_IP when logging out
    final serverIp = prefs.getString('SERVER_IP');
    await prefs.clear();
    if (serverIp != null) {
      await prefs.setString('SERVER_IP', serverIp);
    }
  }

  Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey('token');
  }
}
