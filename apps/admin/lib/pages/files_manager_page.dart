import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:socket_io_client/socket_io_client.dart' as io;

class FilesManagerPage extends StatefulWidget {
  const FilesManagerPage({super.key});

  @override
  State<FilesManagerPage> createState() => _FilesManagerPageState();
}

class _FilesManagerPageState extends State<FilesManagerPage> {
  String _query = '';
  String _filter = 'All';
  String? _serverIp;
  List<Map<String, dynamic>> _files = [];
  bool _isLoading = true;
  String? _errorMessage;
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

    await _fetchFiles();
    await _setupSocket(ip);
  }

  Future<void> _fetchFiles() async {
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
      final url = 'http://$cleanIp/admin/files/all';
      debugPrint('Fetching files from: $url');

      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final fileList = data
            .map<Map<String, dynamic>>((f) => {
                  'fileId': f['fileId'] ?? f['_id'] ?? '',
                  'filename': f['filename'] ?? f['name'] ?? 'file',
                  'uploader': f['uploader'] ?? 'Unknown',
                  'size': f['size'],
                  'timestamp': f['timestamp'] ?? DateTime.now().toIso8601String(),
                  'type': f['type'] ?? (f['mimeType'] != null && f['mimeType'].toString().startsWith('video/') ? 'video' : (f['mimeType'] != null && f['mimeType'].toString().startsWith('image/') ? 'image' : 'file')),
                  'url': f['url'] ?? f['fileUrl'] ?? '',
                  'mimeType': f['mimeType'],
                })
            .toList();

        if (mounted) {
          setState(() {
            _files = fileList;
            _isLoading = false;
          });
        }
      } else {
        setState(() {
          _errorMessage = 'Failed to load files (${response.statusCode})';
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

      _socket?.on('file:new', (data) {
        try {
          final payload = Map<String, dynamic>.from(data);
          final incomingId = payload['fileId'] ?? payload['_id'] ?? '';
          if (incomingId.isEmpty) return;
          if (_files.any((f) => (f['fileId'] ?? '') == incomingId)) return;
          final entry = {
            'fileId': incomingId,
            'filename': payload['filename'] ?? payload['name'] ?? 'file',
            'uploader': payload['from'] ?? payload['uploader'] ?? 'Unknown',
            'size': payload['size'],
            'timestamp': payload['timestamp'] ?? DateTime.now().toIso8601String(),
            'type': payload['mimeType'] != null && payload['mimeType'].toString().startsWith('video/')
                ? 'video'
                : (payload['mimeType'] != null && payload['mimeType'].toString().startsWith('image/') ? 'image' : 'file'),
            'url': payload['url'] ?? payload['fileUrl'] ?? '',
            'mimeType': payload['mimeType'],
          };
          setState(() {
            _files.insert(0, entry);
          });
        } catch (e) {
          debugPrint('file:new parse error: $e');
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
    super.dispose();
  }

  Future<void> _deleteFile(String fileId) async {
    try {
      if (fileId.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File ID is empty')),
        );
        return;
      }

      if (_serverIp == null) return;
      
      String cleanIp = _serverIp!.replaceAll('http://', '').replaceAll('https://', '');
      if (cleanIp.endsWith('/')) {
        cleanIp = cleanIp.substring(0, cleanIp.length - 1);
      }
      
      final url = 'http://$cleanIp/admin/files/$fileId';
      debugPrint('Deleting file at: $url');
      
      final response = await http.delete(Uri.parse(url));
      
      if (response.statusCode == 200) {
        setState(() {
          _files.removeWhere((f) => (f['fileId'] ?? '') == fileId);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('File deleted successfully'),
            backgroundColor: Colors.red,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete file: ${response.statusCode}')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  String _formatSize(num? bytes) {
    if (bytes == null) return '';
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    final mb = kb / 1024;
    if (mb < 1024) return '${mb.toStringAsFixed(1)} MB';
    final gb = mb / 1024;
    return '${gb.toStringAsFixed(2)} GB';
  }

  Widget _buildFileCard(Map<String, dynamic> file) {
    final filename = file['filename'] ?? 'file';
    final uploader = file['uploader'] ?? '';
    final ts = file['timestamp'] ?? DateTime.now().toIso8601String();
    final size = file['size'];
    final url = file['url'] ?? '';
    final type = file['type'] ?? '';

    final ext = filename.toString().toLowerCase();
    final isImage = type == 'image' || ext.endsWith('.png') || ext.endsWith('.jpg') || ext.endsWith('.jpeg') || ext.endsWith('.gif');
    final isVideo = type == 'video' || ext.endsWith('.mp4') || ext.endsWith('.mov') || ext.endsWith('.webm');

    return Card(
      child: ListTile(
        leading: isImage
            ? (url.isNotEmpty
                ? Image.network(url, width: 56, height: 56, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image))
                : const Icon(Icons.image))
            : isVideo
                ? const Icon(Icons.videocam)
                : const Icon(Icons.insert_drive_file),
        title: Text(filename),
        subtitle: Text('$uploader • ${DateFormat.yMd().add_Hm().format(DateTime.parse(ts))} • ${_formatSize(size)}'),
        trailing: Wrap(
          spacing: 8,
          children: [
            IconButton(
              icon: const Icon(Icons.download),
              onPressed: () async {
                if (url.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Download URL not available')));
                  return;
                }
                await Clipboard.setData(ClipboardData(text: url));
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Download URL copied')));
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete_forever, color: Colors.red),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Delete file?'),
                    content: Text('Delete "$filename"?\n\nThis will remove the file from storage and database.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                      TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Delete', style: TextStyle(color: Colors.red)),
                      ),
                    ],
                  ),
                );
                if (ok == true) {
                  await _deleteFile(file['fileId'] ?? '');
                }
              },
            ),
          ],
        ),
        onTap: () {
          if (isImage && url.isNotEmpty) {
            showDialog(
              context: context,
              builder: (_) => Dialog(
                child: Image.network(url, fit: BoxFit.contain),
              ),
            );
          } else if (isVideo) {
            showDialog(
              context: context,
              builder: (_) => AlertDialog(
                title: Text(filename),
                content: const Text('Video preview not implemented; use Download.'),
                actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
              ),
            );
          } else {
            showDialog(
              context: context,
              builder: (_) => AlertDialog(
                title: Text(filename),
                content: const Text('Download this file?'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Download'),
                  ),
                ],
              ),
            );
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Files Manager'),
        backgroundColor: const Color(0xFF667eea),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchFiles,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            // Search Bar
            TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search by filename or uploader'),
              onChanged: (v) {
                setState(() {
                  _query = v;
                });
              },
            ),
            const SizedBox(height: 8),
            // Filter chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['All', 'Images', 'Videos', 'Documents', 'Others'].map((label) {
                  final selected = _filter == label;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: selected,
                      onSelected: (_) {
                        setState(() {
                          _filter = label;
                        });
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),

            // Error message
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
            const SizedBox(height: 12),

            // Content
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _files.isEmpty
                      ? const Center(child: Text('No files uploaded yet'))
                      : _buildFileList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFileList() {
    // Apply client-side filtering
    final filtered = _files.where((f) {
      final name = (f['filename'] ?? '').toString().toLowerCase();
      final uploader = (f['uploader'] ?? '').toString().toLowerCase();
      final q = _query.toLowerCase();
      if (q.isNotEmpty && !(name.contains(q) || uploader.contains(q))) return false;

      if (_filter == 'All') return true;
      final type = f['type'] ?? '';
      final isImage = type == 'image' || name.endsWith('.png') || name.endsWith('.jpg') || name.endsWith('.jpeg') || name.endsWith('.gif');
      final isVideo = type == 'video' || name.endsWith('.mp4') || name.endsWith('.mov') || name.endsWith('.webm');
      final isDoc = name.endsWith('.pdf') || name.endsWith('.doc') || name.endsWith('.docx') || name.endsWith('.txt');

      if (_filter == 'Images') return isImage;
      if (_filter == 'Videos') return isVideo;
      if (_filter == 'Documents') return isDoc;
      if (_filter == 'Others') return !(isImage || isVideo || isDoc);
      return true;
    }).toList();

    if (filtered.isEmpty) {
      return const Center(child: Text('No files match filter'));
    }

    return ListView.builder(
      itemCount: filtered.length,
      itemBuilder: (context, i) => _buildFileCard(filtered[i]),
    );
  }
}
