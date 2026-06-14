import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/message_model.dart';
import '../utils/app_config.dart';
import 'package:url_launcher/url_launcher.dart';

class MessagePreviewPage extends StatelessWidget {
  final MessageModel message;
  final String currentUserId;

  const MessagePreviewPage({
    super.key,
    required this.message,
    required this.currentUserId,
  });

  static Route<void> route(MessageModel message, String currentUserId) =>
      MaterialPageRoute(
        builder: (_) =>
            MessagePreviewPage(message: message, currentUserId: currentUserId),
      );

  @override
  Widget build(BuildContext context) {
    final isMe = message.from == currentUserId;
    final timeFormat = DateFormat('yyyy-MM-dd HH:mm:ss');

    return Scaffold(
      appBar: AppBar(title: const Text('Message Preview')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  child: Text(
                    isMe ? 'Me' : message.from.substring(0, 1).toUpperCase(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isMe ? 'You' : message.from,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        timeFormat.format(message.timestamp),
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            if (message.type == 'file') ...[
              Row(
                children: [
                  const Icon(Icons.insert_drive_file, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      message.content,
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                icon: const Icon(Icons.open_in_new),
                label: const Text('Open / Download'),
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  try {
                    final baseUrl = await AppConfig.getBaseUrl();
                    final urlStr =
                        message.fileUrl ?? '$baseUrl/files/${message.fileId}';
                    final url = Uri.parse(urlStr);
                    await launchUrl(url);
                  } catch (e) {
                    messenger.showSnackBar(
                      SnackBar(content: Text('Failed to open file: $e')),
                    );
                  }
                },
              ),
            ] else ...[
              Text(message.content, style: const TextStyle(fontSize: 16)),
            ],
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 12),
            Text('From: ${message.from}'),
            Text('To: ${message.to}'),
            if (message.fileId != null) Text('FileId: ${message.fileId}'),
          ],
        ),
      ),
    );
  }
}
