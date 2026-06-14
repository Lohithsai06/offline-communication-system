import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:file_picker/file_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'dart:io' as io;
import 'dart:typed_data';
import 'dart:async';
import 'dart:convert';
import '../models/user_model.dart';
import '../models/message_model.dart';
import '../services/mobile_socket_service.dart';
import '../utils/chat_database.dart';
import '../utils/app_config.dart';
import 'image_preview_page.dart';
import 'video_preview_page.dart';
import 'file_preview_page.dart';
import 'message_preview_page.dart';

class ChatPage extends StatefulWidget {
  final UserModel currentUser;
  final UserModel otherUser;

  const ChatPage({
    super.key,
    required this.currentUser,
    required this.otherUser,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _FileMessageBubble extends StatelessWidget {
  final MessageModel message;
  final bool isMe;
  final VoidCallback onOpen;

  const _FileMessageBubble({
    Key? key,
    required this.message,
    required this.isMe,
    required this.onOpen,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final filename = message.content.isNotEmpty
        ? message.content
        : (message.fileId ?? 'file');
    return InkWell(
      onTap: onOpen,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.grey[200],
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Icon(
                message.type == 'image'
                    ? Icons.image
                    : message.type == 'video'
                    ? Icons.videocam
                    : Icons.insert_drive_file,
                color: Colors.black54,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  filename,
                  style: TextStyle(
                    color: isMe ? Colors.white : Colors.black87,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  message.mimeType ?? '',
                  style: TextStyle(
                    color: isMe ? Colors.white70 : Colors.grey[600],
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: Icon(
              Icons.download_rounded,
              color: isMe ? Colors.white : Colors.black54,
            ),
            onPressed: () {
              // Optional: download action can be implemented later
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Download not implemented')),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ChatPageState extends State<ChatPage> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final _socketService =
      MobileSocketService.instance; // Use singleton instance!
  final _database = ChatDatabase();

  List<MessageModel> _messages = [];
  bool _isSending = false;
  bool _isNavigating = false;
  bool _isLoading = true;
  // File upload state
  double _uploadProgress = 0.0;
  bool _isUploadingFile = false;
  String? _selectedFileName;
  int? _selectedFileSize;
  Uint8List? _selectedFileBytes;
  String? _selectedFilePath;

  // Stream subscriptions for proper cleanup
  StreamSubscription<MessageModel>? _messagesSubscription;
  StreamSubscription<MessageModel>? _filesSubscription;
  StreamSubscription<List<MessageModel>>? _messagesListSubscription;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    debugPrint('\n🚀 === INITIALIZING CHAT PAGE === 🚀');
    debugPrint('Current user: ${widget.currentUser.deviceId}');
    debugPrint('Other user: ${widget.otherUser.deviceId}');
    debugPrint('Socket connected: ${_socketService.isConnected}');

    // Ensure socket is initialized and connected before subscribing
    try {
      await _socketService.init();
    } catch (e) {
      debugPrint('⚠️ Socket init error (continuing to subscribe): $e');
    }

    // Start listeners first so any incoming messages are captured immediately
    _listenToNewMessages();

    // Join the chat room (and device room was joined at socket init)
    final roomKey = _chatRoomKey();
    _socketService.joinRoom(roomKey);

    // Then fetch server history and local messages
    await _fetchHistoryFromServer();
    await _loadLocalMessages();

    debugPrint('✅ Chat page initialized, total messages: ${_messages.length}');
    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _loadLocalMessages() async {
    try {
      final messages = await _database.getChatMessages(
        widget.currentUser.deviceId,
        widget.otherUser.deviceId,
      );
      if (mounted) {
        setState(() {
          _messages = messages;
        });
        _scrollToBottom();
      }
    } catch (e) {
      debugPrint('Error loading local messages: $e');
    }
  }

  Future<void> _fetchHistoryFromServer() async {
    try {
      final baseUrl = await AppConfig.getBaseUrl();
      if (!mounted) return;
      final response = await http.get(
        Uri.parse(
          '$baseUrl/messages/history/${widget.currentUser.deviceId}/${widget.otherUser.deviceId}',
        ),
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final serverMessages = data
            .map((json) => MessageModel.fromJson(json))
            .toList();

        if (mounted) {
          setState(() {
            // Merge server messages with local, avoiding duplicates
            for (var msg in serverMessages) {
              if (!_messages.any((m) => m.id == msg.id)) {
                _messages.add(msg);
              }
            }
            // Sort by timestamp
            _messages.sort((a, b) => a.timestamp.compareTo(b.timestamp));
          });
          _scrollToBottom();
        }
      }
    } catch (e) {
      debugPrint('Error fetching history: $e');
    }
  }

  void _listenToNewMessages() {
    // Cancel any existing subscriptions
    _messagesSubscription?.cancel();
    _filesSubscription?.cancel();
    _messagesListSubscription?.cancel();

    debugPrint('🎧 ChatPage listeners active for: ${widget.currentUser.deviceId} <-> ${widget.otherUser.deviceId}');

    // Primary: subscribe to the accumulated messages list so we always get a
    // consistent snapshot (global in-memory list) and can filter per-chat.
    _messagesListSubscription = _socketService.messagesListStream.listen(
      (allMessages) {
        try {
          final roomKey = _chatRoomKey();
          // Filter messages that belong to this chat. Prefer roomId match.
          final filtered = allMessages.where((m) {
            if (m.roomId != null && m.roomId!.isNotEmpty) {
              return m.roomId == roomKey;
            }
            // Fallback to strict from/to matching
            return (m.from == widget.currentUser.deviceId && m.to == widget.otherUser.deviceId) ||
                (m.from == widget.otherUser.deviceId && m.to == widget.currentUser.deviceId);
          }).toList();

          // Deduplicate by id and fileId only
          final seenIds = <String>{};
          final seenFileIds = <String>{};
          final deduped = <MessageModel>[];
          for (final m in filtered) {
            final mid = m.id ?? '';
            final fid = m.fileId ?? '';
            if (mid.isNotEmpty && seenIds.contains(mid)) continue;
            if (fid.isNotEmpty && seenFileIds.contains(fid)) continue;
            if (mid.isNotEmpty) seenIds.add(mid);
            if (fid.isNotEmpty) seenFileIds.add(fid);
            deduped.add(m);
          }

          // Sort by timestamp
          deduped.sort((a, b) => a.timestamp.compareTo(b.timestamp));

          if (mounted) {
            setState(() {
              _messages = deduped;
            });
            _scrollToBottom();
            // Persist any new messages into local DB
            for (final m in deduped) {
              try {
                _database.saveMessage(m);
              } catch (_) {}
            }
          }
        } catch (e) {
          debugPrint('❌ Error processing messagesListStream: $e');
        }
      },
      onError: (err) {
        debugPrint('messagesListStream error: $err');
      },
    );
  }

  

  String _chatRoomKey() {
    final parts = [widget.currentUser.deviceId, widget.otherUser.deviceId];
    parts.sort();
    return parts.join('_');
  }

  void _scrollToBottom() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        if (_scrollController.hasClients &&
            _scrollController.position.maxScrollExtent > 0) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
        }
      } catch (e) {
        debugPrint('⚠️ Scroll error: $e');
      }
    });
  }

  Future<void> _sendMessage() async {
    if (_isSending || _messageController.text.trim().isEmpty) return;
    setState(() => _isSending = true);

    try {
      final clientId = DateTime.now().millisecondsSinceEpoch.toString();
      final text = _messageController.text.trim();
      _messageController.clear();
      // Emit to server

      final roomKey = _chatRoomKey();
      _socketService.sendMessage({
        'from': widget.currentUser.deviceId,
        'to': widget.otherUser.deviceId,
        'type': 'text',
        'content': text,
        'clientId': clientId,
        'roomId': roomKey,
      });

      debugPrint('📤 Message sent (optimistic UI)');
    } catch (e) {
      debugPrint('❌ Error sending message: $e');
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _pickFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: false,
        type: FileType.any,
        withData: true,
      );

      if (result == null) return;

      final file = result.files.first;
      _selectedFileName = file.name;
      _selectedFileSize = file.size;
      if (file.bytes != null) {
        _selectedFileBytes = file.bytes;
        _selectedFilePath = null;
      } else if (file.path != null) {
        _selectedFilePath = file.path;
        _selectedFileBytes = await io.File(file.path!).readAsBytes();
      }

      // Show bottom sheet to confirm/send
      if (!mounted) return;
      showModalBottomSheet(
        context: context,
        builder: (_) => _buildFilePreviewSheet(),
      );
    } catch (e) {
      debugPrint('File pick error: $e');
    }
  }

  Widget _buildFilePreviewSheet() {
    final sizeText = _selectedFileSize != null
        ? '${(_selectedFileSize! / 1024).toStringAsFixed(1)} KB'
        : '';

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _selectedFileName ?? 'File',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(sizeText),
            const SizedBox(height: 16),
            if (_isUploadingFile) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: _uploadProgress,
                  minHeight: 8,
                  backgroundColor: Colors.grey[300],
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFF667eea),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${(_uploadProgress * 100).toStringAsFixed(0)}%',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 16),
            ],
            Row(
              children: [
                ElevatedButton.icon(
                  onPressed: _isUploadingFile
                      ? null
                      : () async {
                          // ISSUE 4: Close bottom sheet immediately
                          Navigator.of(context).pop();

                          if (!mounted) return;
                          setState(() {
                            _isUploadingFile = true;
                            _uploadProgress = 0.0;
                          });

                          try {
                            // Generate a clientId to be used for optimistic UI and
                            // so the server can echo it back in `file:new`.
                            final clientId = DateTime.now().millisecondsSinceEpoch.toString();
                            final roomKey = _chatRoomKey();

                            // Create optimistic message so sender sees file bubble immediately
                            final mime = _guessMimeType(_selectedFileName ?? 'file');
                            String ftype = 'file';
                            if (_looksLikeImage(_selectedFileName ?? '')) ftype = 'image';
                            if (_looksLikeVideo(_selectedFileName ?? '')) ftype = 'video';

                            final optimistic = MessageModel(
                              id: clientId,
                              from: widget.currentUser.deviceId,
                              to: widget.otherUser.deviceId,
                              type: ftype,
                              content: _selectedFileName ?? 'file',
                              fileUrl: null,
                              fileId: null,
                              mimeType: mime,
                              timestamp: DateTime.now(),
                              roomId: roomKey,
                            );

                            // Add optimistic to in-memory list so UI updates immediately
                            MobileSocketService.instance.addLocalMessage(optimistic);

                            // If we have a real file path (mobile), use service helper
                            if (_selectedFilePath != null &&
                                _selectedFilePath!.isNotEmpty) {
                              await MobileSocketService.instance.sendFileFromPath(
                                receiverId: widget.otherUser.deviceId,
                                filePath: _selectedFilePath!,
                                fileName: _selectedFileName ?? 'file',
                                mimeType: _guessMimeType(_selectedFileName ?? 'file'),
                                clientId: clientId,
                              );
                              debugPrint('📤 File sent, waiting for file:new event');
                            } else {
                              // Fallback to existing byte-based upload
                              // _uploadSelectedFile already generates a clientId internally,
                              // so it will add its own optimistic message there.
                              await _uploadSelectedFile();
                            }
                          } catch (e) {
                            debugPrint('❌ Error sending file from sheet: $e');
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('File send error: $e')),
                              );
                            }
                          } finally {
                            // ISSUE 4: Reset state immediately after upload completes
                            if (mounted) {
                              setState(() {
                                _isUploadingFile = false;
                                _uploadProgress = 0.0;
                                _selectedFileBytes = null;
                                _selectedFileName = null;
                                _selectedFileSize = null;
                                _selectedFilePath = null;
                              });
                            }
                          }
                        },
                  icon: _isUploadingFile
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        )
                      : const Icon(Icons.send),
                  label: Text(_isUploadingFile ? 'Uploading...' : 'Send'),
                ),
                const SizedBox(width: 12),
                TextButton(
                  onPressed: _isUploadingFile
                      ? null
                      : () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _uploadSelectedFile() async {
    if (_selectedFileBytes == null || _selectedFileName == null) return;

    final clientId = DateTime.now().millisecondsSinceEpoch.toString();
    debugPrint('\n🚀 === STARTING FILE UPLOAD === 🚀');
    debugPrint('📄 File: $_selectedFileName, Size: $_selectedFileSize bytes');
    debugPrint('👤 From: ${widget.currentUser.deviceId}');
    debugPrint('👥 To: ${widget.otherUser.deviceId}');

    // Insert optimistic message immediately so sender sees the file bubble
    // while the upload proceeds. The clientId is included in upload init
    // request so the server will echo it back in `file:new` and the
    // socket service can replace this optimistic entry with the
    // authoritative message.
    try {
      final ftype = _looksLikeImage(_selectedFileName ?? '')
          ? 'image'
          : (_looksLikeVideo(_selectedFileName ?? '') ? 'video' : 'file');
      final optimistic = MessageModel(
        id: clientId,
        from: widget.currentUser.deviceId,
        to: widget.otherUser.deviceId,
        type: ftype,
        content: _selectedFileName ?? 'file',
        fileUrl: null,
        fileId: null,
        mimeType: _guessMimeType(_selectedFileName ?? 'file'),
        timestamp: DateTime.now(),
        roomId: _chatRoomKey(),
      );
      MobileSocketService.instance.addLocalMessage(optimistic);
    } catch (_) {}

    setState(() {
      _isUploadingFile = true;
      _uploadProgress = 0.0;
    });

    try {
      final baseUrl = await AppConfig.getBaseUrl();
      debugPrint('🌐 Raw Server URL: $baseUrl');

      // Verify URL format
      if (baseUrl.isEmpty) {
        throw Exception(
          'Server URL is empty - please check connection settings',
        );
      }
      if (baseUrl.contains('http://http://') ||
          baseUrl.contains('https://https://')) {
        throw Exception('URL has double protocol: $baseUrl');
      }
      if (baseUrl.contains('localhost') || baseUrl.contains('127.0.0.1')) {
        debugPrint(
          '⚠️ WARNING: Using localhost URL on mobile device - this will fail!',
        );
        throw Exception('Server URL is localhost - requires LAN IP address');
      }
      debugPrint('✅ URL format validated');

      // Step 1: Init upload
      debugPrint('\n1️⃣ Initializing upload...');
      final initUrl = '$baseUrl/upload/init';
      debugPrint('   POST URL: $initUrl');
      final initResp = await http
          .post(
            Uri.parse(initUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'filename': _selectedFileName,
              'size': _selectedFileSize,
              'uploader': widget.currentUser.deviceId,
              'target': widget.otherUser.deviceId,
              'clientId': clientId,
            }),
          )
          .timeout(const Duration(seconds: 15));

      debugPrint('   Status: ${initResp.statusCode}');
      debugPrint('   Response: ${initResp.body}');

      if (initResp.statusCode != 200) {
        debugPrint('❌ Upload init failed: ${initResp.body}');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Upload init failed: ${initResp.statusCode}'),
            ),
          );
        }
        return;
      }

      final initJson = jsonDecode(initResp.body) as Map<String, dynamic>;
      final fileId = initJson['fileId'] as String;
      final chunkSize = initJson['chunkSize'] as int? ?? 512000;
      debugPrint('✅ Init success! FileId: $fileId');

      // Step 2: Upload chunks
      debugPrint(
        '\n2️⃣ Uploading ${(_selectedFileBytes!.length / (1024 * 1024)).toStringAsFixed(1)} MB in chunks...',
      );
      final bytes = _selectedFileBytes!;
      final total = bytes.length;
      int offset = 0;
      int sent = 0;
      int chunkNum = 0;

      while (offset < total) {
        final end = (offset + chunkSize) < total ? (offset + chunkSize) : total;
        final chunk = bytes.sublist(offset, end);
        chunkNum++;

        final chunkUrl = '$baseUrl/upload/$fileId/chunk';
        final resp = await http
            .post(
              Uri.parse(chunkUrl),
              headers: {'Content-Type': 'application/octet-stream'},
              body: chunk,
            )
            .timeout(const Duration(seconds: 30));

        if (resp.statusCode != 200) {
          debugPrint('❌ Chunk $chunkNum upload failed: ${resp.body}');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Chunk upload failed: ${resp.statusCode}'),
              ),
            );
          }
          return;
        }

        sent = end;
        offset = end;
        final progressPercent = (sent / total * 100).toStringAsFixed(1);
        debugPrint(
          '   Chunk $chunkNum: ${(sent / 1024).toStringAsFixed(0)} KB / ${(total / 1024).toStringAsFixed(0)} KB ($progressPercent%)',
        );

        setState(() {
          _uploadProgress = sent / total;
        });
      }

      debugPrint('\n✅ All chunks uploaded successfully!');
      debugPrint('⏳ Waiting for server to emit file:new event...');
      debugPrint('🚀 === FILE UPLOAD COMPLETE === 🚀\n');

      // Emit file:send; socket listener will add via file:new
      final fileUrl = '$baseUrl/files/$fileId';
      debugPrint('\n📤 Emitting file:send via socket');
      _socketService.sendFile({
        'fileId': fileId,
        'filename': _selectedFileName,
        'url': fileUrl,
        'fileUrl': fileUrl,
        'uploader': widget.currentUser.deviceId,
        'target': widget.otherUser.deviceId,
        'clientId': clientId,
        // include canonical keys server expects
        'from': widget.currentUser.deviceId,
        'to': widget.otherUser.deviceId,
        'mimeType': _guessMimeType(_selectedFileName!),
        'timestamp': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      debugPrint('❌ Upload error: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Upload error: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingFile = false;
          _uploadProgress = 0.0;
          _selectedFileBytes = null;
          _selectedFileName = null;
          _selectedFileSize = null;
        });
      }
    }
  }

  @override
  void dispose() {
    _messagesSubscription?.cancel();
    _filesSubscription?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF667eea),
        foregroundColor: Colors.white,
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: Colors.white,
              child: Text(
                widget.otherUser.username[0].toUpperCase(),
                style: const TextStyle(color: Color(0xFF667eea)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.otherUser.username,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Colors.greenAccent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        'Online',
                        style: TextStyle(fontSize: 12, color: Colors.white70),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isMobile = constraints.maxWidth < 600;
          return Center(
            child: SizedBox(
              width: isMobile ? double.infinity : 800,
              child: Column(
                children: [
                  // Messages List
                  Expanded(
                    child: _isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : _messages.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.chat_bubble_outline,
                                  size: 64,
                                  color: Colors.grey[300],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No messages yet',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Start the conversation!',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey[500],
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Container(
                            decoration: BoxDecoration(color: Colors.grey[100]),
                            child: ListView.builder(
                              key: ValueKey(
                                'messages_${_messages.length}',
                              ), // ISSUE 11: Force rebuild on count change
                              controller: _scrollController,
                              padding: const EdgeInsets.all(16),
                              itemCount: _messages.length,
                              itemBuilder: (context, index) {
                                final message = _messages[index];
                                final isMe =
                                    message.from == widget.currentUser.deviceId;
                                return _buildMessageBubble(message, isMe);
                              },
                            ),
                          ),
                  ),

                  // Input Bar
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 5,
                          offset: const Offset(0, -2),
                        ),
                      ],
                    ),
                    child: SafeArea(
                      child: Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.attach_file),
                            color: Colors.grey[600],
                            onPressed: _pickFile,
                          ),
                          Expanded(
                            child: TextField(
                              controller: _messageController,
                              decoration: InputDecoration(
                                hintText: 'Type a message...',
                                filled: true,
                                fillColor: Colors.grey[100],
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(25),
                                  borderSide: BorderSide.none,
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 10,
                                ),
                              ),
                              maxLines: null,
                              textCapitalization: TextCapitalization.sentences,
                              // Removed onSubmitted to prevent double sending
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            decoration: const BoxDecoration(
                              color: Color(0xFF667eea),
                              shape: BoxShape.circle,
                            ),
                            child: IconButton(
                              icon: _isSending
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.send),
                              color: Colors.white,
                              onPressed: _sendMessage,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Upload progress bar
                  if (_isUploadingFile)
                    LinearProgressIndicator(value: _uploadProgress),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMessageBubble(MessageModel message, bool isMe) {
    final timeFormat = DateFormat('HH:mm');
    final isFile = _isFileLike(message);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: InkWell(
        onTap: isFile
            ? () async {
                await openPreview(context, message);
              }
            : null,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.75,
          ),
          decoration: BoxDecoration(
            color: isMe ? const Color(0xFF667eea) : Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(isMe ? 16 : 4),
              bottomRight: Radius.circular(isMe ? 4 : 16),
            ),
            boxShadow: [
              BoxShadow(
                color: const Color.fromRGBO(0, 0, 0, 0.05),
                blurRadius: 5,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Image message
              if (message.type == 'image' && message.fileUrl != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: CachedNetworkImage(
                    imageUrl: message.fileUrl!,
                    width: 200,
                    height: 200,
                    fit: BoxFit.cover,
                    httpHeaders: const {
                      'Accept': 'image/*',
                      'Cache-Control': 'no-cache',
                    },
                    placeholder: (context, url) => Container(
                      width: 200,
                      height: 200,
                      color: Colors.grey[300],
                      child: const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                    errorWidget: (context, url, error) => Container(
                      width: 200,
                      height: 200,
                      color: Colors.grey[300],
                      child: const Icon(
                        Icons.image_not_supported,
                        color: Colors.grey,
                      ),
                    ),
                  ),
                )
              // Video message
              else if (message.type == 'video' && message.fileUrl != null)
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 200,
                      height: 200,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.videocam,
                        color: Colors.white,
                        size: 40,
                      ),
                    ),
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.6),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.play_arrow,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                  ],
                )
              // File message
              else if (message.type == 'file' ||
                  (message.fileId != null && message.fileId!.isNotEmpty))
                _FileMessageBubble(
                  message: message,
                  isMe: isMe,
                  onOpen: () async => await openPreview(context, message),
                )
              // Text message
              else
                Text(
                  message.content,
                  style: TextStyle(
                    color: isMe ? Colors.white : Colors.black87,
                    fontSize: 15,
                    height: 1.4,
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                timeFormat.format(message.timestamp),
                style: TextStyle(
                  color: isMe ? Colors.white70 : Colors.grey[600],
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> openPreview(BuildContext context, MessageModel message) async {
    if (_isNavigating) return;
    if (!_isFileLike(message)) return;
    _isNavigating = true;

    try {
      final navigator = Navigator.of(context);
      final baseUrl = await AppConfig.getBaseUrl();
      // Prefer explicit fileUrl if provided by server
      final fileUrl =
          message.fileUrl ??
          (message.fileId != null ? '$baseUrl/files/${message.fileId}' : null);

      debugPrint(
        '🔍 Opening preview - type: ${message.type}, fileUrl: $fileUrl',
      );

      if (fileUrl == null || fileUrl.isEmpty) {
        debugPrint('⚠️ Cannot open preview: fileUrl is null or empty');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('File URL not available')),
          );
        }
        return;
      }

      // ISSUE 7 & 8: Validate URL format before opening preview
      if (!fileUrl.startsWith('http://') && !fileUrl.startsWith('https://')) {
        debugPrint('⚠️ Invalid URL format: $fileUrl');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Invalid file URL format')),
          );
        }
        return;
      }

      if (message.type == 'image' ||
          (fileUrl.isNotEmpty && _looksLikeImage(fileUrl))) {
        debugPrint('📷 Opening image preview');
        await navigator.push(ImagePreviewPage.route(fileUrl));
      } else if (message.type == 'video' ||
          (fileUrl.isNotEmpty && _looksLikeVideo(fileUrl))) {
        debugPrint('🎥 Opening video preview');
        await navigator.push(VideoPreviewPage.route(fileUrl));
      } else if (message.type == 'file' || fileUrl.isNotEmpty) {
        final filename = message.content.isNotEmpty
            ? message.content
            : (message.fileId ?? 'file');
        debugPrint('📄 Opening file preview: $filename');
        await navigator.push(
          FilePreviewPage.route(fileUrl, filename, mimeType: message.mimeType),
        );
      } else {
        debugPrint('📋 Opening generic message preview');
        await navigator.push(
          MessagePreviewPage.route(message, widget.currentUser.deviceId),
        );
      }
    } catch (e) {
      debugPrint('❌ Preview navigation error: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to open preview: $e')));
      }
    } finally {
      _isNavigating = false;
    }
  }

  bool _looksLikeImage(String url) {
    final u = url.toLowerCase();
    return u.endsWith('.png') ||
        u.endsWith('.jpg') ||
        u.endsWith('.jpeg') ||
        u.endsWith('.gif') ||
        u.contains('image/');
  }

  bool _looksLikeVideo(String url) {
    final u = url.toLowerCase();
    return u.endsWith('.mp4') ||
        u.endsWith('.mov') ||
        u.endsWith('.webm') ||
        u.contains('video/');
  }

  bool _isFileLike(MessageModel message) {
    // ISSUE 10 & 15: Strict file type detection
    // Text messages should NEVER be treated as files
    if (message.type == 'text') return false;

    // Check explicit file types
    final lower = message.type.toLowerCase();
    if (lower == 'file' || lower == 'image' || lower == 'video') return true;

    // Check if fileId exists and is not empty
    if (message.fileId != null && message.fileId!.isNotEmpty) return true;

    // Check fileUrl patterns as fallback
    final url = message.fileUrl ?? '';
    if (url.isNotEmpty) {
      return _looksLikeImage(url) ||
          _looksLikeVideo(url) ||
          url.contains('/files/');
    }

    // Default: not a file
    return false;
  }

  String _guessMimeType(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.mp4')) return 'video/mp4';
    if (lower.endsWith('.mov')) return 'video/quicktime';
    if (lower.endsWith('.webm')) return 'video/webm';
    if (lower.endsWith('.mkv')) return 'video/x-matroska';
    return 'application/octet-stream';
  }
}
