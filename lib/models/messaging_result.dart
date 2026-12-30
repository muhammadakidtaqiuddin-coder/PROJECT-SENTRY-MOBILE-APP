import '../core/utils/messaging_error_mapper.dart';

/// Represents the typed outcome of a messaging operation.
///
/// Successful operations must contain a non-null data payload.
/// Failed operations expose a controlled error description instead
/// of raw backend exception details.
final class MessagingResult<T extends Object> {
  const MessagingResult.success(T value, {this.message})
    : data = value,
      isSuccess = true,
      errorCode = null;

  MessagingResult.failure(String code)
    : data = null,
      isSuccess = false,
      errorCode = code,
      message = MessagingErrorMapper.getMessage(code);

  final bool isSuccess;

  final T? data;

  final String? errorCode;

  final String? message;

  bool get isFailure => !isSuccess;

  bool get hasData => data != null;
}
