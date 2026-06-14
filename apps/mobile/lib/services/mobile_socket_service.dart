import 'dart:async';
import 'dart:io' as io;
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/message_model.dart';
import '../utils/app_config.dart';

class MobileSocketService {
  static final MobileSocketService _instance = MobileSocketService._internal();
  static MobileSocketService get instance => _instance;
  factory MobileSocketService() => _instance;
  MobileSocketService._internal();

  io.Socket? _socket;
  // Optional navigator key for legacy callers that show SnackBars or navigate
  // from socket event handlers. Kept for backward compatibility.
  GlobalKey<NavigatorState>? _navigatorKey;
  final _messageController = StreamController<MessageModel>.broadcast();
  // Stream for file:new events (treated as MessageModel)
  final _fileStream = StreamController<MessageModel>.broadcast();
  // Combined messages list stream (accumulates messages and emits the list)
  final _messagesListController =
      StreamController<List<MessageModel>>.broadcast();
  final List<MessageModel> _accumulatedMessages = [];
  bool _handlersRegistered = false;
  final _messageDeletedController = StreamController<String>.broadcast();
  final _fileUploadedController =
      StreamController<Map<String, dynamic>>.broadcast();

  // Canonical public streams used by the app
  Stream<MessageModel> get messageStream => _messageController.stream;
  Stream<MessageModel> get fileStream => _fileStream.stream;
  // Backwards-compatible alias used in some pages
  Stream<MessageModel> get messageStream$ => messageStream;
  // Optional: accumulated list snapshot stream
  Stream<List<MessageModel>> get messagesListStream =>
      _messagesListController.stream;

  /// Snapshot of messages received so far. Useful for UIs that subscribe
  /// after the socket has already received messages to catch up.
  List<MessageModel> get currentMessages =>
      List.unmodifiable(_accumulatedMessages);
  Stream<String> get messageDeletedStream => _messageDeletedController.stream;
  Stream<Map<String, dynamic>> get fileUploadedStream =>
      _fileUploadedController.stream;

  // Navigator key and popup helpers removed to avoid SnackBar interruptions

  // SnackBar popups were intentionally removed to avoid interrupting the UI
  // and slowing down the message stream.

  /// Backwards-compatible method used by older code to provide the
  /// app-wide `navigatorKey` so the socket service can show SnackBars or
  /// perform navigation. This was previously removed, but kept as a
  /// no-op-compatible helper to avoid breaking callers.
  void setNavigatorKey(GlobalKey<NavigatorState> key) {
    _navigatorKey = key;
  }

  GlobalKey<NavigatorState>? get navigatorKey => _navigatorKey;

  bool get isConnected => _socket?.connected ?? false;

  Future<void> connectSocket(String deviceId) async {
    // Prevent multiple connections
    if (_socket != null && _socket!.connected) {
      debugPrint('Socket already connected');
      return;
    }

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
    debugPrint('Connecting to socket at: $url');

    _socket = io.io(
      url,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setQuery({'deviceId': deviceId})
          .disableAutoConnect()
          .build(),
    );

    _socket!.connect();

    _socket!.onConnect((_) {
      debugPrint('✅ Connected to socket server');
      debugPrint('🏠 Auto-joined room: $deviceId');
      // Explicitly confirm room join (redundant but safe)
      // Some server handlers listen for different join events. Emit both
      // forms to be compatible: legacy 'join-room' (string) and
      // 'room:join' (object with roomId).
      _socket!.emit('join-room', deviceId);
      _socket!.emit('room:join', {'roomId': deviceId});
    });

    _socket!.onDisconnect((_) {
      debugPrint('❌ Disconnected from socket server');
    });

    // Ensure we only register listeners once to avoid duplicate handlers
    if (!_handlersRegistered) {
      _handlersRegistered = true;
      // Clean handler for textual messages
      _socket!.on('message:new', (data) async {
        try {
          debugPrint('\n📨 === SOCKET MESSAGE:NEW (raw) === 📨');
          debugPrint('RAW payload: $data');
          final Map<String, dynamic> map = Map<String, dynamic>.from(data);
          final message = MessageModel.fromJson(map);
          debugPrint(
            '✓ Parsed: from=${message.from} to=${message.to} type=${message.type} id=${message.id} room=${message.roomId}',
          );

          // ADD TO GLOBAL IN-MEMORY LIST FIRST (guarantee ordering)
          _accumulatedMessages.add(message);
          // Notify listeners with the full accumulated list
          _messagesListController.add(List.unmodifiable(_accumulatedMessages));

          // THEN emit the single-message stream for convenience
          _messageController.add(message);

          debugPrint('✅ === ADDED TO accumulated & STREAMS === ✅\n');
        } catch (e) {
          debugPrint('❌ Error parsing message:new: $e');
        }
      });

      // Handler for file messages (server emits file:new)
      _socket!.on('file:new', (data) async {
        try {
          debugPrint('\n🔔 === SOCKET FILE:NEW === 🔔');
          debugPrint('Payload: $data');
          final Map<String, dynamic> payload = Map<String, dynamic>.from(data);

          // Extract all required fields from server
          final fileId = payload['fileId'] ?? payload['id'] ?? '';
          final filename = payload['filename'] ?? payload['name'] ?? '';
          final from =
              payload['from'] ?? payload['uploader'] ?? payload['uploaderId'] ?? '';
          final to = payload['to'] ?? payload['target'] ?? '';
          final mime = payload['mimeType'] ?? payload['mime'] ?? payload['mimetype'];
          String fileUrl = payload['fileUrl'] ?? payload['url'] ?? '';
          final ts = payload['timestamp'] ?? payload['ts'] ?? DateTime.now().toIso8601String();

          // If server didn't include a fileUrl but included a fileId, construct a canonical URL
          if (fileUrl.isEmpty && fileId != null && fileId.toString().isNotEmpty) {
            try {
              final base = await AppConfig.getBaseUrl();
              if (base.isNotEmpty) {
                fileUrl = '${base.replaceAll(RegExp(r'\/$'), '')}/files/$fileId';
              }
            } catch (_) {
              // ignore
            }
          }

          // Determine file type
          String fileType = 'file';
          if (_looksLikeImage(filename)) {
            fileType = 'image';
          } else if (_looksLikeVideo(filename)) {
            fileType = 'video';
          } else if (mime != null && mime.toString().startsWith('image/')) {
            fileType = 'image';
          } else if (mime != null && mime.toString().startsWith('video/')) {
            fileType = 'video';
          }

          // Create MessageModel with all fields preserved
          final message = MessageModel(
            id: (payload['clientId'] ?? fileId).toString(),
            from: from.toString(),
            to: to.toString(),
            type: fileType,
            content: filename.toString(),
            fileId: fileId.toString(),
            fileUrl: fileUrl.toString(),
            mimeType: mime?.toString(),
            timestamp: DateTime.tryParse(ts.toString()) ?? DateTime.now(),
            roomId: payload['roomId'] ?? payload['room'] ?? null,
          );

          debugPrint('✅ File message: from=$from to=$to type=$fileType url=$fileUrl');

          // If we previously added an optimistic message with the same
          // client-generated id (or same fileId), replace it with the
          // authoritative server message instead of appending a duplicate.
          final existingIndex = _accumulatedMessages.indexWhere((m) {
            final sameId = (m.id.isNotEmpty && m.id == message.id);
            final sameFileId = (m.fileId != null && m.fileId!.isNotEmpty && message.fileId != null && message.fileId!.isNotEmpty && m.fileId == message.fileId);
            return sameId || sameFileId;
          });

          if (existingIndex != -1) {
            _accumulatedMessages[existingIndex] = message;
          } else {
            _accumulatedMessages.add(message);
          }

          // Emit updated snapshot and single-message streams
          _messagesListController.add(List.unmodifiable(_accumulatedMessages));
          _fileStream.add(message);
          _messageController.add(message);

          debugPrint('✅ file:new merged into accumulated & emitted');
        } catch (e) {
          debugPrint('❌ Error parsing file:new: $e');
        }
      });
    }

    _socket!.on('message:deleted', (data) {
      try {
        final messageId = data['messageId'] ?? data['id'] as String;
        debugPrint('\n🗑️ === MESSAGE DELETED === 🗑️');
        debugPrint('ID: $messageId');
        _messageDeletedController.add(messageId);
        debugPrint('✅ === DELETION NOTIFIED === ✅\n');
      } catch (e) {
        debugPrint('❌ Error parsing message:deleted: $e');
      }
    });

    _socket!.on('file:deleted', (data) {
      try {
        final fileId = data['fileId'] ?? data['id'] as String;
        debugPrint('\n🗑️ === FILE DELETED === 🗑️');
        debugPrint('ID: $fileId');
        _messageDeletedController.add(fileId);
        debugPrint('✅ === DELETION NOTIFIED === ✅\n');
      } catch (e) {
        debugPrint('❌ Error parsing file:deleted: $e');
      }
    });

    _socket!.onError((error) {
      debugPrint('Socket error: $error');
    });
  }

  /// Initialize socket service. Will ensure a deviceId exists and connect.
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    String? deviceId = prefs.getString('DEVICE_ID');
    if (deviceId == null || deviceId.isEmpty) {
      deviceId = DateTime.now().millisecondsSinceEpoch.toString();
      await prefs.setString('DEVICE_ID', deviceId);
    }
    await connectSocket(deviceId);
  }

  void sendMessage(Map<String, dynamic> messageData) {
    // Ensure roomId is present when possible
    try {
      if ((messageData['roomId'] == null || messageData['roomId'].toString().isEmpty) &&
          messageData['from'] != null &&
          messageData['to'] != null) {
        final parts = [messageData['from'].toString(), messageData['to'].toString()];
        parts.sort();
        messageData['roomId'] = parts.join('_');
      }
    } catch (_) {}

    if (_socket?.connected == true) {
      _socket!.emit('message:send', messageData);
    } else {
      debugPrint('Socket not connected');
    }
  }

  void sendFile(Map<String, dynamic> fileData) {
    // Ensure roomId is present when possible
    try {
      if ((fileData['roomId'] == null || fileData['roomId'].toString().isEmpty) &&
          fileData['from'] != null &&
          fileData['to'] != null) {
        final parts = [fileData['from'].toString(), fileData['to'].toString()];
        parts.sort();
        fileData['roomId'] = parts.join('_');
      }
    } catch (_) {}

    if (_socket?.connected == true) {
      _socket!.emit('file:send', fileData);
    } else {
      debugPrint('Socket not connected for file:send');
    }
  }

  /// Join a specific room (chat room or device room)
  void joinRoom(String roomId) {
    if (_socket?.connected == true) {
      _socket!.emit('join-room', roomId);
      _socket!.emit('room:join', {'roomId': roomId});
      debugPrint('🔗 Joined room: $roomId');
    } else {
      debugPrint('Cannot join room, socket not connected');
    }
  }

  /// Leave a specific room
  void leaveRoom(String roomId) {
    if (_socket?.connected == true) {
      _socket!.emit('room:leave', {'roomId': roomId});
      _socket!.emit('leave-room', roomId);
      debugPrint('⛔ Left room: $roomId');
    }
  }

  /// Uploads a file from local path to the server using the same chunked
  /// protocol the app uses and emits `file:send` on completion.
  Future<Map<String, dynamic>> sendFileFromPath({
    required String receiverId,
    required String filePath,
    required String fileName,
    String? mimeType,
    String? clientId,
  }) async {
    try {
      final bytes = await io.File(filePath).readAsBytes();
      final baseUrl = await AppConfig.getBaseUrl();
      if (baseUrl.isEmpty) {
        throw Exception('Server base URL is empty');
      }

      // Init upload
      final initUrl = '$baseUrl/upload/init';
      // Assign a clientId if caller didn't provide one. This allows the
      // client to add an optimistic message with a stable id that the
      // server will echo back in `file:new` so we can replace the
      // optimistic entry with the authoritative one.
      final clientIdParam = clientId ?? DateTime.now().millisecondsSinceEpoch.toString();

      final initResp = await http
          .post(
            Uri.parse(initUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'filename': fileName,
              'size': bytes.length,
              'uploader': await _getDeviceId(),
              'clientId': clientIdParam,
              'target': receiverId,
            }),
          )
          .timeout(const Duration(seconds: 20));

      if (initResp.statusCode != 200) {
        throw Exception('Upload init failed: ${initResp.statusCode}');
      }

      final initJson = jsonDecode(initResp.body) as Map<String, dynamic>;
      final fileId = initJson['fileId'] as String;
      final chunkSize = initJson['chunkSize'] as int? ?? 512000;

      // Upload chunks
      int offset = 0;
      final total = bytes.length;
      while (offset < total) {
        final end = (offset + chunkSize) < total ? (offset + chunkSize) : total;
        final chunk = bytes.sublist(offset, end);
        final chunkUrl = '$baseUrl/upload/$fileId/chunk';
        final resp = await http
            .post(
              Uri.parse(chunkUrl),
              headers: {'Content-Type': 'application/octet-stream'},
              body: chunk,
            )
            .timeout(const Duration(seconds: 30));

        if (resp.statusCode != 200) {
          throw Exception('Chunk upload failed: ${resp.statusCode}');
        }
        offset = end;
      }

      // After upload complete emit file:send (server will finalize and broadcast file:new)
      final fileUrl = '$baseUrl/files/$fileId';
      final uploaderId = await _getDeviceId();
      final payload = {
        'fileId': fileId,
        'filename': fileName,
        'url': fileUrl,
        'fileUrl': fileUrl,
        'uploader': uploaderId,
        'target': receiverId,
        'clientId': clientIdParam,
        // include canonical keys server expects
        'from': uploaderId,
        'to': receiverId,
        'mimeType': mimeType ?? 'application/octet-stream',
        'timestamp': DateTime.now().toIso8601String(),
      };

      sendFile(payload);
      return payload;
    } catch (e) {
      debugPrint('❌ sendFileFromPath error: $e');
      rethrow;
    }
  }

  /// Adds a local optimistic message into the in-memory accumulated list
  /// and notifies listeners. Use this for optimistic UI insertion.
  void addLocalMessage(MessageModel message) {
    try {
      _accumulatedMessages.add(message);
      _messagesListController.add(List.unmodifiable(_accumulatedMessages));
      _messageController.add(message);
      debugPrint('✅ Local optimistic message added to accumulated messages: ${message.id}');
    } catch (e) {
      debugPrint('❌ addLocalMessage error: $e');
    }
  }

  Future<String> _getDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('DEVICE_ID') ??
        DateTime.now().millisecondsSinceEpoch.toString();
  }

  bool _looksLikeImage(String filename) {
    final f = filename.toLowerCase();
    return f.endsWith('.png') ||
        f.endsWith('.jpg') ||
        f.endsWith('.jpeg') ||
        f.endsWith('.gif');
  }

  bool _looksLikeVideo(String filename) {
    final f = filename.toLowerCase();
    return f.endsWith('.mp4') || f.endsWith('.mov') || f.endsWith('.webm');
  }

  void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }

  void dispose() {
    _messageController.close();
    _messageDeletedController.close();
    _fileUploadedController.close();
    disconnect();
  }
}
