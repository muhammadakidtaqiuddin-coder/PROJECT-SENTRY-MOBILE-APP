import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/core/constants/sentry_id_constants.dart';
import 'package:project_sentry_mobile_app/core/utils/sentry_id_generator.dart';

void main() {
  group('SentryIdGenerator - Identifier structure', () {
    test('SID-G01: Generates a non-empty identifier', () {
      final identifier = SentryIdGenerator.generate();

      expect(identifier, isNotEmpty);
    });

    test('SID-G02: Generates the correct identifier length', () {
      final identifier = SentryIdGenerator.generate();

      expect(identifier.length, SentryIdConstants.totalLength);
    });

    test('SID-G03: Generates the correct identifier prefix', () {
      final identifier = SentryIdGenerator.generate();

      expect(
        identifier.startsWith(
          '${SentryIdConstants.prefix}'
          '${SentryIdConstants.separator}',
        ),
        isTrue,
      );
    });

    test('SID-G04: Generates the correct segment count', () {
      final identifier = SentryIdGenerator.generate();

      final components = identifier.split(SentryIdConstants.separator);

      expect(components.length, SentryIdConstants.segmentCount + 1);

      expect(components.first, SentryIdConstants.prefix);
    });

    test('SID-G05: Generates the correct segment lengths', () {
      final identifier = SentryIdGenerator.generate();

      final segments = identifier.split(SentryIdConstants.separator).skip(1);

      for (final segment in segments) {
        expect(segment.length, SentryIdConstants.segmentLength);
      }
    });

    test('SID-G06: Generates the correct separator count', () {
      final identifier = SentryIdGenerator.generate();

      final separatorCount = identifier
          .split('')
          .where((character) => character == SentryIdConstants.separator)
          .length;

      expect(separatorCount, SentryIdConstants.segmentCount);
    });

    test('SID-G07: Generates twelve random characters', () {
      final identifier = SentryIdGenerator.generate();

      final randomCharacters = identifier
          .split(SentryIdConstants.separator)
          .skip(1)
          .join();

      expect(randomCharacters.length, SentryIdConstants.randomCharacterCount);
    });
  });

  group('SentryIdGenerator - Character constraints', () {
    test('SID-G08: Uses only approved alphabet characters', () {
      for (var index = 0; index < 100; index++) {
        final identifier = SentryIdGenerator.generate();

        final randomCharacters = identifier
            .split(SentryIdConstants.separator)
            .skip(1)
            .join();

        for (final character in randomCharacters.split('')) {
          expect(SentryIdConstants.alphabet.contains(character), isTrue);
        }
      }
    });

    test('SID-G09: Excludes visually ambiguous characters', () {
      for (var index = 0; index < 100; index++) {
        final identifier = SentryIdGenerator.generate();

        for (final character in ['I', 'O', '0', '1']) {
          expect(identifier.contains(character), isFalse);
        }
      }
    });

    test('SID-G10: Generates uppercase identifiers', () {
      final identifier = SentryIdGenerator.generate();

      expect(identifier, identifier.toUpperCase());
    });

    test('SID-G11: Generates identifiers without whitespace', () {
      for (var index = 0; index < 100; index++) {
        final identifier = SentryIdGenerator.generate();

        expect(RegExp(r'\s').hasMatch(identifier), isFalse);
      }
    });
  });

  group('SentryIdGenerator - Validation compatibility', () {
    test('SID-G12: Passes strict SENTRY ID validation', () {
      final identifier = SentryIdGenerator.generate();

      expect(SentryIdConstants.isValid(identifier), isTrue);
    });

    test('SID-G13: Passes normalised input validation', () {
      final identifier = SentryIdGenerator.generate();

      expect(SentryIdConstants.isValidInput(identifier), isTrue);
    });

    test('SID-G14: Generated identifier is already normalised', () {
      final identifier = SentryIdGenerator.generate();

      expect(SentryIdConstants.normalize(identifier), identifier);
    });

    test('SID-G15: Validates 1000 generated identifiers', () {
      for (var index = 0; index < 1000; index++) {
        final identifier = SentryIdGenerator.generate();

        expect(
          SentryIdConstants.isValid(identifier),
          isTrue,
          reason: 'Generated identifier at index $index',
        );
      }
    });
  });

  group('SentryIdGenerator - Random generation smoke tests', () {
    test('SID-G16: Consecutive identifiers exhibit variation', () {
      final identifiers = List.generate(
        20,
        (_) => SentryIdGenerator.generate(),
      );

      expect(identifiers.toSet().length, greaterThan(1));
    });

    test('SID-G17: No collisions observed in 1000 identifiers', () {
      final identifiers = <String>{};

      for (var index = 0; index < 1000; index++) {
        identifiers.add(SentryIdGenerator.generate());
      }

      expect(identifiers.length, 1000);
    });

    test('SID-G18: Random characters exhibit alphabet diversity', () {
      final observedCharacters = <String>{};

      for (var index = 0; index < 100; index++) {
        final identifier = SentryIdGenerator.generate();

        final randomCharacters = identifier
            .split(SentryIdConstants.separator)
            .skip(1)
            .join();

        observedCharacters.addAll(randomCharacters.split(''));
      }

      expect(observedCharacters.length, greaterThanOrEqualTo(16));
    });
  });
}
