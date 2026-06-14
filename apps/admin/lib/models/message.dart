class Message {
  final String id;
  final String from;
  final String to;
  final String type;
  final String content;
  final String? fileId;
  final DateTime timestamp;

  Message({
    required this.id,
    required this.from,
    required this.to,
    required this.type,
    required this.content,
    this.fileId,
    required this.timestamp,
  });

  factory Message.fromJson(Map<String, dynamic> json) {
    return Message(
      id: json['_id'] ?? '',
      from: json['from'] ?? '',
      to: json['to'] ?? '',
      type: json['type'] ?? 'text',
      content: json['content'] ?? '',
      fileId: json['fileId'],
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'])
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'from': from,
      'to': to,
      'type': type,
      'content': content,
      'fileId': fileId,
      'timestamp': timestamp.toIso8601String(),
    };
  }
}
