/// Defines the canonical PROJECT SENTRY identifier format.
///
/// These constraints must remain consistent with the
/// Cloud Firestore security rules.
///
/// SENTRY identifiers are public discovery identifiers,
/// not authentication credentials.
class SentryIdConstants {
  SentryIdConstants._();

  // ==========================================
  // IDENTIFIER STRUCTURE
  // ==========================================

  static const String prefix = 'SNT';

  static const String separator = '-';

  static const int segmentCount = 3;

  static const int segmentLength = 4;

  static const int randomCharacterCount = segmentCount * segmentLength;

  static const int totalLength = 18;

  // ==========================================
  // ALLOWED CHARACTER ALPHABET
  // ==========================================

  /// Excludes visually ambiguous characters:
  /// I, O, 0 and 1.
  static const String alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static const int alphabetSize = 32;

  static const int entropyBits = 60;

  // ==========================================
  // IDENTIFIER VALIDATION PATTERN
  // ==========================================

  /// Matches the identifier format enforced by
  /// Cloud Firestore security rules.
  static const String validationPattern =
      r'^SNT-[A-HJ-NP-Z2-9]{4}-[A-HJ-NP-Z2-9]{4}-[A-HJ-NP-Z2-9]{4}$';

  static final RegExp _validationRegex = RegExp(validationPattern);

  // ==========================================
  // INPUT NORMALISATION
  // ==========================================

  /// Removes surrounding whitespace and converts
  /// user-entered identifiers to uppercase.
  ///
  /// Internal whitespace and malformed separators
  /// are deliberately preserved for validation.
  static String normalize(String value) {
    return value.trim().toUpperCase();
  }

  // ==========================================
  // STRICT IDENTIFIER VALIDATION
  // ==========================================

  /// Validates a canonical SENTRY identifier.
  ///
  /// This method does not automatically normalise
  /// the supplied value.
  static bool isValid(String value) {
    return value.length == totalLength && _validationRegex.hasMatch(value);
  }

  // ==========================================
  // USER INPUT VALIDATION
  // ==========================================

  /// Normalises user input before validating it.
  static bool isValidInput(String value) {
    return isValid(normalize(value));
  }
}
