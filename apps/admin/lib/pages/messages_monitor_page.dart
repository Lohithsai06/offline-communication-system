import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:intl/intl.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

class MessagesMonitorPage extends StatefulWidget {
  const MessagesMonitorPage({super.key});

  @override
  State<MessagesMonitorPage> createState() => _MessagesMonitorPageState();
}

class _MessagesMonitorPageState extends State<MessagesMonitorPage> {
  final List<Map<String, dynamic>> _messages = [];
  final ScrollController _scrollController = ScrollController();
  bool _isLoading = true;
  String? _errorMessage;
  String? _serverIp;
  String _filterType = 'All';
  io.Socket? _socket;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final ip = prefs.getString('SERVER_IP') ?? '10.0.2.2:5000';

    setState(() {
      _serverIp = ip;
    });

    await _loadInitialMessages();
    await _setupSocket(ip);
  }

  Future<void> _loadInitialMessages() async {
    if (_serverIp == null) return;

    try {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });

      String cleanIp = _serverIp!.replaceAll('http://', '').replaceAll('https://', '');
      if (cleanIp.endsWith('/')) {
        cleanIp = cleanIp.substring(0, cleanIp.length - 1);
      }
      final url = 'http://$cleanIp/stats/messages';
      debugPrint('Fetching messages from: $url');

      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final sortedMessages = data
          .map<Map<String, dynamic>>((msg) => {
              'id': msg['_id'] ?? msg['id'] ?? msg['messageId'] ?? '',
              'from': msg['from'] ?? msg['senderId'] ?? 'Unknown',
              'fromUsername': msg['fromUsername'] ?? msg['from'] ?? 'Unknown',
              'to': msg['to'] ?? msg['receiverId'] ?? 'Unknown',
              'toUsername': msg['toUsername'] ?? msg['to'] ?? 'Unknown',
              'type': msg['type'] ?? 'text',
              'content': msg['content'] ?? '',
              'timestamp': msg['timestamp'] ?? DateTime.now().toIso8601String(),
              'read': msg['read'] ?? false,
            })
          .toList();

        // Sort by timestamp descending (latest first)
        sortedMessages.sort((a, b) => DateTime.parse(b['timestamp']).compareTo(DateTime.parse(a['timestamp'])));

        if (mounted) {
          setState(() {
            _messages.clear();
            _messages.addAll(sortedMessages);
            _isLoading = false;
          });
          _scrollToBottom();
        }
      } else {
        setState(() {
          _errorMessage = 'Failed to load messages (${response.statusCode})';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _setupSocket(String ip) async {
    String cleanIp = ip.replaceAll('http://', '').replaceAll('https://', '');
    if (cleanIp.endsWith('/')) {
      cleanIp = cleanIp.substring(0, cleanIp.length - 1);
    }
    final baseUrl = 'http://$cleanIp';

    try {
      _socket = io.io(baseUrl, io.OptionBuilder().setTransports(['websocket']).build());

      _socket?.on('messages:new', (data) {
        if (mounted) {
          setState(() {
            final newMsg = {
              'id': data['_id'] ?? data['id'] ?? data['messageId'] ?? '',
              'from': data['from'] ?? 'Unknown',
              'fromUsername': data['fromUsername'] ?? data['from'] ?? 'Unknown',
              'to': data['to'] ?? 'Unknown',
              'toUsername': data['toUsername'] ?? data['to'] ?? 'Unknown',
              'type': data['type'] ?? 'text',
              'content': data['content'] ?? '',
              'timestamp': data['timestamp'] ?? DateTime.now().toIso8601String(),
              'read': false,
            };
            _messages.insert(0, newMsg);
          });
          _scrollToBottom();
        }
      });

      _socket?.on('file:new', (data) {
        try {
          final payload = Map<String, dynamic>.from(data);
          final id = payload['fileId'] ?? payload['_id'] ?? '';
          if (id.isEmpty) return;
          if (_messages.any((m) => (m['fileId'] ?? m['id']) == id)) return;
          final msg = {
            'id': id,
            'fileId': id,
            'from': payload['from'] ?? payload['uploader'] ?? 'Unknown',
            'fromUsername': payload['fromName'] ?? payload['from'] ?? 'Unknown',
            'to': payload['to'] ?? payload['target'] ?? 'Unknown',
            'toUsername': payload['toName'] ?? payload['to'] ?? 'Unknown',
            'type': 'file',
            'content': payload['filename'] ?? 'file',
            'timestamp': payload['timestamp'] ?? DateTime.now().toIso8601String(),
            'read': false,
          };
          if (mounted) {
            setState(() {
              _messages.insert(0, msg);
            });
            _scrollToBottom();
          }
        } catch (e) {
          debugPrint('file:new handling error: $e');
        }
      });

      _socket?.onError((error) {
        debugPrint('Socket error: $error');
      });
    } catch (e) {
      debugPrint('Socket setup error: $e');
    }
  }

  @override
  void dispose() {
    _socket?.disconnect();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      Future.delayed(const Duration(milliseconds: 100), () {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Real-Time Messages',
                style: TextStyle(
                  color: Color(0xFF9CA3AF),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              ElevatedButton.icon(
                onPressed: _loadInitialMessages,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh'),
              ),
            ],
          ),
          const SizedBox(height: 24),

          if (_errorMessage != null)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.shade900.withOpacity(0.3),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error, color: Colors.red),
                  const SizedBox(width: 12),
                  Expanded(child: Text(_errorMessage!, style: const TextStyle(color: Colors.red))),
                ],
              ),
            ),
          const SizedBox(height: 16),

          // Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['All', 'Text', 'Images', 'Files', 'Videos'].map((label) {
                final selected = _filterType == label;
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: selected,
                    onSelected: (_) {
                      setState(() {
                        _filterType = label;
                      });
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 24),

          // Messages List
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF1F2937),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF374151)),
              ),
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _messages.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.message_rounded,
                                size: 64,
                                color: Colors.white.withOpacity(0.1),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No messages yet',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.3),
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.all(16),
                          itemCount: _filteredMessages().length,
                          itemBuilder: (context, index) {
                            final message = _filteredMessages()[index];
                            return _MessageItem(
                              message: message,
                              onDelete: message['id'] != null && (message['id'] as String).isNotEmpty
                                  ? () => _deleteMessage(message['id'] as String)
                                  : null,
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _filteredMessages() {
    if (_filterType == 'All') {
      return _messages;
    }

    return _messages.where((msg) {
      final type = msg['type'] ?? '';
      switch (_filterType) {
        case 'Text':
          return type == 'text';
        case 'Images':
          return type == 'image';
        case 'Files':
          return type == 'file';
        case 'Videos':
          return type == 'video';
        default:
          return true;
      }
    }).toList();
  }

  Future<void> _deleteMessage(String messageId) async {
    if (_serverIp == null || messageId.isEmpty) return;

    try {
      String cleanIp = _serverIp!.replaceAll('http://', '').replaceAll('https://', '');
      if (cleanIp.endsWith('/')) {
        cleanIp = cleanIp.substring(0, cleanIp.length - 1);
      }
      final url = 'http://$cleanIp/admin/messages/$messageId';
      final resp = await http.delete(Uri.parse(url));
      if (resp.statusCode == 200) {
        if (mounted) {
          setState(() {
            _messages.removeWhere((m) => m['id'] == messageId);
          });
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Message deleted'), backgroundColor: Colors.red),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete (${resp.statusCode})')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }
}

class _MessageItem extends StatelessWidget {
  final Map<String, dynamic> message;
  final VoidCallback? onDelete;

  const _MessageItem({required this.message, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final fromUsername = message['fromUsername'] ?? 'Unknown';
    final toUsername = message['toUsername'] ?? 'Unknown';
    final from = message['from'] ?? '';
    final to = message['to'] ?? '';
    final type = message['type'] ?? 'text';
    final content = message['content'] ?? '';
    final timestamp = message['timestamp'] ?? DateTime.now().toIso8601String();
    final displayType = type == 'text' ? 'Message' : type.replaceFirst(type[0], type[0].toUpperCase());

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF374151),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$displayType: $fromUsername → $toUsername',
                      style: const TextStyle(
                        color: Color(0xFF6366F1),
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '($from → $to)',
                      style: const TextStyle(
                        color: Color(0xFF9CA3AF),
                        fontSize: 10,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Text(
                DateFormat('HH:mm:ss').format(DateTime.parse(timestamp)),
                style: const TextStyle(
                  color: Color(0xFF9CA3AF),
                  fontSize: 10,
                ),
              ),
              if (onDelete != null)
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                  tooltip: 'Delete message',
                  onPressed: onDelete,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            content,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
