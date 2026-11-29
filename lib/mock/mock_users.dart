import '../models/user_model.dart';

class MockUsers {
  MockUsers._();

  static const currentUser = UserModel(
    id: 'user_001',
    displayName: 'Demo User',
    email: 'demo@example.com',
    isOnline: true,
  );

  static final List<UserModel> contacts = [
    const UserModel(
      id: 'user_002',
      displayName: 'Aisyah Rahman',
      email: 'aisyah@example.com',
      isOnline: true,
    ),

    UserModel(
      id: 'user_003',
      displayName: 'Daniel Lee',
      email: 'daniel@example.com',
      lastSeen: DateTime.now().subtract(const Duration(minutes: 15)),
    ),

    const UserModel(
      id: 'user_004',
      displayName: 'Farah Mahmood',
      email: 'farah@example.com',
      isOnline: true,
    ),

    UserModel(
      id: 'user_005',
      displayName: 'Amir Hakim',
      email: 'amir@example.com',
      lastSeen: DateTime.now().subtract(const Duration(hours: 2)),
    ),

    UserModel(
      id: 'user_006',
      displayName: 'Sarah Lim',
      email: 'sarah@example.com',
      lastSeen: DateTime.now().subtract(const Duration(days: 1)),
    ),
  ];
}
