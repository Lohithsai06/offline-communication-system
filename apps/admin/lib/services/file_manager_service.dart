import 'dart:async';
import 'package:flutter/foundation.dart';
import '../services/admin_api_service.dart';
import '../services/admin_socket_service.dart';

class FileManagerService {
  final _controller = StreamController<List<Map<String, dynamic>>>.broadcast();
  Stream<List<Map<String, dynamic>>> get stream => _controller.stream;

  final List<Map<String, dynamic>> files = [];

  final AdminApiService _api = AdminApiService();
  // Do NOT create a local socket instance here; accept one during init

  bool _inited = false;
  String? _serverBase;

  String? get serverBase => _serverBase;
  bool get isInited => _inited;

  /// Initialize the service with an existing [socket]. The socket MUST be connected.
  Future<void> init(AdminSocketService? socket) async {
    if (_inited) return;

    _inited = true;

    // Load initial files and server base
    _serverBase = await _api.getServerBaseUrl();
    final data = await _api.fetchFiles();
    files.clear();
    files.addAll(data.map((e) => Map<String, dynamic>.from(e)).toList());
    _controller.add(List<Map<String, dynamic>>.from(files));

    // If a connected socket was provided, subscribe to realtime events
    if (socket != null && socket.isConnected) {
      socket.fileStream.listen((payload) {
        try {
          final file = Map<String, dynamic>.from(payload);
          files.insert(0, file);
          _controller.add(List<Map<String, dynamic>>.from(files));
        } catch (e) {
          debugPrint('FileManagerService: error processing file:new - $e');
        }
      });
    } else {
      debugPrint('FileManagerService: initialized without socket — realtime updates disabled');
    }
  }

  Future<bool> deleteFile(String fileId) async {
    final ok = await _api.deleteFile(fileId);
    if (ok) {
      files.removeWhere((f) => (f['fileId'] ?? f['_id']) == fileId);
      _controller.add(List<Map<String, dynamic>>.from(files));
    }
    return ok;
  }

  void dispose() {
    _controller.close();
  }
}
