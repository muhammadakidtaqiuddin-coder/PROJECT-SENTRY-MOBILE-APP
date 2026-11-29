class UserModel {
  const UserModel({
    required this.id,
    required this.displayName,
    required this.email,
    this.phoneNumber,
    this.avatarUrl,
    this.isOnline = false,
    this.lastSeen,
  });

  final String id;
  final String displayName;
  final String email;
  final String? phoneNumber;
  final String? avatarUrl;
  final bool isOnline;
  final DateTime? lastSeen;

  UserModel copyWith({
    String? displayName,
    String? email,
    String? phoneNumber,
    String? avatarUrl,
    bool? isOnline,
    DateTime? lastSeen,
  }) {
    return UserModel(
      id: id,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isOnline: isOnline ?? this.isOnline,
      lastSeen: lastSeen ?? this.lastSeen,
    );
  }
}
