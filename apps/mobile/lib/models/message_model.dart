class MessageModel {
  final String id;
  final String from;
  final String to;
  final String type;
  final String content;
  final String? fileUrl;
  final String? fileId;
  final String? mimeType;
  final String? roomId;
  final DateTime timestamp;

  MessageModel({
    required this.id,
    required this.from,
    required this.to,
    required this.type,
    required this.content,
    this.fileUrl,
    this.fileId,
    this.mimeType,
    required this.timestamp,
    this.roomId,
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    return MessageModel(
      id:
          json['clientId'] ??
          json['_id'] ??
          json['id'] ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      from: json['from'] ?? json['senderId'] ?? '',
      to: json['to'] ?? json['receiverId'] ?? '',
      type: json['type'] ?? 'text',
      content: json['content'] ?? '',
      fileUrl: json['fileUrl'] ?? json['url'],
      fileId: json['fileId'],
      mimeType: json['mimeType'],
      roomId: json['roomId'] ?? json['room'],
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'])
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'from': from,
      'to': to,
      'type': type,
      'content': content,
      'fileId': fileId,
      'fileUrl': fileUrl,
      'mimeType': mimeType,
      'roomId': roomId,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'from': from,
      'to': to,
      'type': type,
      'content': content,
      'fileId': fileId,
      'mimeType': mimeType,
      'roomId': roomId,
      'timestamp': timestamp.millisecondsSinceEpoch,
    };
  }

  factory MessageModel.fromMap(Map<String, dynamic> map) {
    return MessageModel(
      id: map['id'],
      from: map['from'],
      to: map['to'],
      type: map['type'],
      content: map['content'],
      fileUrl: map['fileUrl'],
      fileId: map['fileId'],
      mimeType: map['mimeType'],
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp']),
    );
  }
}
