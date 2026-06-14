import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/message.dart';

class AdminSocketService {
  static final AdminSocketService _instance = AdminSocketService._internal();
  factory AdminSocketService() => _instance;
  AdminSocketService._internal();

  io.Socket? _socket;
  final _messageController = StreamController<Message>.broadcast();
  final _messageDeletedController = StreamController<String>.broadcast();
  final _fileController = StreamController<Map<String, dynamic>>.broadcast();
  final _alertController = StreamController<Map<String, dynamic>>.broadcast();

  Stream<Message> get messageStream => _messageController.stream;
  Stream<String> get messageDeletedStream => _messageDeletedController.stream;
  Stream<Map<String, dynamic>> get fileStream => _fileController.stream;
  Stream<Map<String, dynamic>> get alertStream => _alertController.stream;

  bool get isConnected => _socket?.connected ?? false;

  Future<void> connect([String? serverUrl]) async {
    try {
      String? server = serverUrl;
      if (server == null || server.isEmpty) {
        final prefs = await SharedPreferences.getInstance();
        server = prefs.getString('SERVER_IP');
      }

      if (server == null || server.isEmpty) {
        debugPrint('AdminSocketService: SERVER_IP not set, skipping connect');
        return;
      }

      // Clean and ensure url has protocol
      String cleanIp = server.replaceAll('http://', '').replaceAll('https://', '');
      if (cleanIp.endsWith('/')) {
        cleanIp = cleanIp.substring(0, cleanIp.length - 1);
      }
      server = 'http://$cleanIp';

      _socket = io.io(
        server,
        io.OptionBuilder()
            .setTransports(['websocket'])
            .setQuery({'role': 'admin'})
            .disableAutoConnect()
            .build(),
      );

      _socket!.connect();

      _socket!.onConnect((_) {
        debugPrint('Connected to socket server');
        // Emit admin:join-room to ensure admin receives broadcasts
        _socket!.emit('admin:join-room');
      });

      _socket!.onDisconnect((_) {
        debugPrint('Disconnected from socket server');
      });

      _socket!.on('message:new', (data) {
        try {
          final message = Message.fromJson(data);
          _messageController.add(message);
        } catch (e) {
          debugPrint('Error parsing message: $e');
        }
      });

      _socket!.on('message:deleted', (data) {
        try {
          final messageId = data['messageId'] as String;
          _messageDeletedController.add(messageId);
        } catch (e) {
          debugPrint('Error parsing deleted message: $e');
        }
      });

      _socket!.on('file:new', (data) {
        try {
          _fileController.add(Map<String, dynamic>.from(data));
        } catch (e) {
          debugPrint('Error parsing file:new event: $e');
        }
      });

      // Alerts from server
      _socket!.on('alert:new', (data) {
        try {
          _alertController.add(Map<String, dynamic>.from(data));
        } catch (e) {
          debugPrint('Error parsing alert:new event: $e');
        }
      });

      _socket!.onConnectError((e) {
        debugPrint('SOCKET ERROR: $e');
      });

      _socket!.onError((e) {
        debugPrint('SOCKET GENERAL ERROR: $e');
      });
    } catch (e) {
      debugPrint('AdminSocketService.connect error: $e');
    }
  }

  void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }

  void dispose() {
    _messageController.close();
    _messageDeletedController.close();
    _fileController.close();
    _alertController.close();
    disconnect();
  }

  /// Emit an arbitrary event to the socket server.
  void emitEvent(String event, dynamic payload) {
    try {
      _socket?.emit(event, payload);
    } catch (e) {
      debugPrint('AdminSocketService.emitEvent error: $e');
    }
  }
}
