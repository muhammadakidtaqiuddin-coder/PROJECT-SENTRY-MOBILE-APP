/// Represents the outcome of a PROJECT SENTRY
/// contact management operation.
///
/// The generic type allows different contact operations
/// to return different data payloads.
class ContactResult<T> {
  // ==========================================
  // SUCCESS RESULT
  // ==========================================

  const ContactResult.success({this.data, this.message})
    : isSuccess = true,
      errorCode = null;

  // ==========================================
  // FAILURE RESULT
  // ==========================================

  const ContactResult.failure({
    required String code,
    required String description,
  }) : isSuccess = false,
       data = null,
       errorCode = code,
       message = description;

  // ==========================================
  // RESULT PROPERTIES
  // ==========================================

  final bool isSuccess;

  final T? data;

  final String? errorCode;

  final String? message;

  // ==========================================
  // RESULT STATUS
  // ==========================================

  bool get isFailure => !isSuccess;

  bool get hasData => data != null;
}
