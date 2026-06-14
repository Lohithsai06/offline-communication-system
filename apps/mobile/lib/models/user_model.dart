class UserModel {
  final String id;
  final String deviceId;
  final String username;
  final String role;

  UserModel({
    required this.id,
    required this.deviceId,
    required this.username,
    required this.role,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['_id'] ?? json['id'] ?? '',
      deviceId: json['deviceId'] ?? '',
      username: json['name'] ?? json['username'] ?? '',
      role: json['role'] ?? 'user',
    );
  }

  Map<String, dynamic> toJson() {
    return {'id': id, 'deviceId': deviceId, 'username': username, 'role': role};
  }
}
