import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/core/constants/sentry_id_constants.dart';

void main() {
  const validId = 'SNT-K7M9-X2P4-R8T6';

  group('SentryIdConstants - Structure', () {
    test('SID-C01: Defines the correct identifier prefix', () {
      expect(SentryIdConstants.prefix, 'SNT');
    });

    test('SID-C02: Defines the correct separator', () {
      expect(SentryIdConstants.separator, '-');
    });

    test('SID-C03: Defines three identifier segments', () {
      expect(SentryIdConstants.segmentCount, 3);
    });

    test('SID-C04: Defines four characters per segment', () {
      expect(SentryIdConstants.segmentLength, 4);
    });

    test('SID-C05: Defines twelve random characters', () {
      expect(SentryIdConstants.randomCharacterCount, 12);
    });

    test('SID-C06: Defines the correct total identifier length', () {
      expect(SentryIdConstants.totalLength, 18);
      expect(validId.length, SentryIdConstants.totalLength);

      final calculatedLength =
          SentryIdConstants.prefix.length +
          SentryIdConstants.randomCharacterCount +
          SentryIdConstants.segmentCount * SentryIdConstants.separator.length;

      expect(calculatedLength, SentryIdConstants.totalLength);
    });
  });

  group('SentryIdConstants - Alphabet', () {
    test('SID-C07: Contains exactly 32 allowed characters', () {
      expect(SentryIdConstants.alphabet.length, 32);
      expect(SentryIdConstants.alphabetSize, 32);
    });

    test('SID-C08: Contains no duplicate characters', () {
      final characters = SentryIdConstants.alphabet.split('').toSet();

      expect(characters.length, SentryIdConstants.alphabetSize);
    });

    test('SID-C09: Excludes visually ambiguous characters', () {
      for (final character in ['I', 'O', '0', '1']) {
        expect(SentryIdConstants.alphabet.contains(character), isFalse);
      }
    });

    test('SID-C10: Defines 60 bits of potential entropy', () {
      expect(SentryIdConstants.entropyBits, 60);

      expect(
        SentryIdConstants.randomCharacterCount * 5,
        SentryIdConstants.entropyBits,
      );
    });

    test('SID-C11: Every alphabet character passes validation', () {
      for (final character in SentryIdConstants.alphabet.split('')) {
        final segment = List.filled(4, character).join();

        final identifier = 'SNT-$segment-$segment-$segment';

        expect(
          SentryIdConstants.isValid(identifier),
          isTrue,
          reason: 'Allowed character: $character',
        );
      }
    });
  });

  group('SentryIdConstants - Strict validation', () {
    test('SID-C12: Accepts a valid canonical identifier', () {
      expect(SentryIdConstants.isValid(validId), isTrue);
    });

    test('SID-C13: Rejects an empty identifier', () {
      expect(SentryIdConstants.isValid(''), isFalse);
    });

    test('SID-C14: Rejects an incorrect prefix', () {
      expect(SentryIdConstants.isValid('ABC-K7M9-X2P4-R8T6'), isFalse);
    });

    test('SID-C15: Rejects lowercase identifiers', () {
      expect(SentryIdConstants.isValid(validId.toLowerCase()), isFalse);
    });

    test('SID-C16: Rejects identifiers that are too short', () {
      expect(SentryIdConstants.isValid('SNT-K7M-X2P4-R8T6'), isFalse);
    });

    test('SID-C17: Rejects identifiers that are too long', () {
      expect(SentryIdConstants.isValid('SNT-K7M99-X2P4-R8T6'), isFalse);
    });

    test('SID-C18: Rejects missing separators', () {
      expect(SentryIdConstants.isValid('SNTK7M9X2P4R8T6'), isFalse);
    });

    test('SID-C19: Rejects incorrect separators', () {
      expect(SentryIdConstants.isValid('SNT_K7M9_X2P4_R8T6'), isFalse);
    });

    test('SID-C20: Rejects prohibited characters', () {
      for (final character in ['I', 'O', '0', '1']) {
        expect(
          SentryIdConstants.isValid('SNT-K7M$character-X2P4-R8T6'),
          isFalse,
        );
      }
    });

    test('SID-C21: Rejects special characters', () {
      expect(SentryIdConstants.isValid('SNT-K7M@-X2P4-R8T6'), isFalse);
    });

    test('SID-C22: Rejects internal whitespace', () {
      expect(SentryIdConstants.isValid('SNT-K7M -X2P4-R8T6'), isFalse);
    });

    test('SID-C23: Rejects surrounding whitespace', () {
      expect(SentryIdConstants.isValid(' $validId '), isFalse);
    });

    test('SID-C24: Rejects a trailing newline', () {
      expect(SentryIdConstants.isValid('$validId\n'), isFalse);
    });

    test('SID-C25: Rejects non-ASCII characters', () {
      expect(SentryIdConstants.isValid('SNT-K7MÉ-X2P4-R8T6'), isFalse);
    });
  });

  group('SentryIdConstants - Input normalisation', () {
    test('SID-C26: Converts lowercase input to uppercase', () {
      expect(SentryIdConstants.normalize(validId.toLowerCase()), validId);
    });

    test('SID-C27: Removes surrounding whitespace', () {
      expect(SentryIdConstants.normalize('  $validId  '), validId);
    });

    test('SID-C28: Preserves an already canonical identifier', () {
      expect(SentryIdConstants.normalize(validId), validId);
    });

    test('SID-C29: Preserves internal whitespace', () {
      const input = 'SNT-K7M -X2P4-R8T6';

      expect(SentryIdConstants.normalize(input), input);
    });

    test('SID-C30: Accepts normalisable user input', () {
      expect(
        SentryIdConstants.isValidInput('  ${validId.toLowerCase()}  '),
        isTrue,
      );
    });

    test('SID-C31: Rejects malformed normalised input', () {
      expect(SentryIdConstants.isValidInput('  snt-k7m0-x2p4-r8t6  '), isFalse);
    });

    test('SID-C32: Rejects whitespace-only user input', () {
      expect(SentryIdConstants.isValidInput('   '), isFalse);
    });
  });
}
