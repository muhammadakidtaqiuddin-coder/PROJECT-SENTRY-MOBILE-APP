import 'user_profile.dart';

/// Represents the outcome of a user profile operation.
class ProfileResult {
  const ProfileResult.success({this.profile, this.message})
    : isSuccess = true,
      errorCode = null;

  const ProfileResult.failure({
    required String code,
    required String description,
  }) : isSuccess = false,
       profile = null,
       errorCode = code,
       message = description;

  final bool isSuccess;

  final UserProfile? profile;

  final String? errorCode;

  final String? message;

  bool get isFailure => !isSuccess;

  bool get hasProfile => isSuccess && profile != null;
}
