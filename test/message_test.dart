import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/message.dart';

void main() {
  const messageId = 'message-01';

  const aliceUid = 'test-alice';
  const bobUid = 'test-bob';

  const aliceSentryId = 'SNT-ABCD-EFGH-JKLM';
  const bobSentryId = 'SNT-NPQR-STUV-WXYZ';

  const canonicalConversationId = '${aliceSentryId}_$bobSentryId';

  final createdAt = DateTime.utc(2026, 12, 30, 5);

  Message create({
    String id = messageId,
    String conversationId = canonicalConversationId,
    String senderUid = aliceUid,
    String text = 'Hello, are you available?',
    String type = Message.textType,
    DateTime? creationTime,
  }) {
    return Message(
      id: id,
      conversationId: conversationId,
      senderUid: senderUid,
      text: text,
      type: type,
      createdAt: creationTime ?? createdAt,
    );
  }

  group('Message - Core construction', () {
    test('MSG-01: Constructs a valid immutable message', () {
      final message = create();

      expect(message.id, messageId);

      expect(message.conversationId, canonicalConversationId);

      expect(message.senderUid, aliceUid);

      expect(message.text, 'Hello, are you available?');

      expect(message.type, 'text');

      expect(message.createdAt, createdAt);

      expect(message.createdAt.isUtc, isTrue);
    });

    test('MSG-02: Rejects invalid message document identifiers', () {
      for (final invalid in [
        '',
        ' ',
        '.',
        '..',
        'message/01',
        'message 01',
        'message.01',
        '__reserved__',
        'm' * 129,
      ]) {
        expect(
          () => create(id: invalid),
          throwsFormatException,
          reason: 'Invalid message ID accepted: $invalid',
        );
      }

      expect(create(id: 'message_02').id, 'message_02');

      final maximumId = 'm' * 128;

      expect(create(id: maximumId).id, maximumId);
    });

    test('MSG-03: Requires canonical parent conversation identity', () {
      for (final invalid in [
        '',
        'conversation-01',
        'conv_test-alice_test-bob',
        '${bobSentryId}_$aliceSentryId',
        '${aliceSentryId}_$aliceSentryId',
        canonicalConversationId.toLowerCase(),
        ' $canonicalConversationId',
        '$canonicalConversationId ',
        '$canonicalConversationId/extra',
        '$aliceSentryId-$bobSentryId',
      ]) {
        expect(
          () => create(conversationId: invalid),
          throwsFormatException,
          reason: 'Invalid parent identity accepted: $invalid',
        );
      }

      expect(create().conversationId, canonicalConversationId);
    });

    test('MSG-04: Requires a structurally valid sender UID', () {
      for (final invalid in [
        '',
        ' ',
        '\t\n',
        '.',
        '..',
        'invalid/uid',
        '__reserved__',
        'u' * 129,
      ]) {
        expect(() => create(senderUid: invalid), throwsFormatException);
      }

      expect(create(senderUid: bobUid).senderUid, bobUid);

      final maximumUid = 'u' * 128;

      expect(create(senderUid: maximumUid).senderUid, maximumUid);
    });

    test('MSG-05: Rejects empty and whitespace-only text', () {
      for (final invalid in ['', ' ', '    ', '\n', '\t', '\r\n', ' \n\t ']) {
        expect(() => create(text: invalid), throwsFormatException);
      }

      expect(create(text: 'a').text, 'a');
    });

    test('MSG-06: Enforces message text length boundaries', () {
      final maximumText = 'a' * 2000;
      final oversizedText = 'a' * 2001;

      expect(Message.maxTextLength, 2000);

      expect(create(text: maximumText).text.length, 2000);

      expect(() => create(text: oversizedText), throwsFormatException);

      expect(() => create(text: ' ' * 2000), throwsFormatException);
    });

    test('MSG-07: Preserves original message text exactly', () {
      const original = '  Hello,\nare you available?\t  ';

      final message = create(text: original);

      expect(message.text, original);

      expect(message.text.length, original.length);

      expect(message.text, isNot(equals(original.trim())));
    });

    test('MSG-08: Supports only the approved text message type', () {
      expect(create(type: 'text').type, Message.textType);

      for (final invalid in [
        '',
        'TEXT',
        'Text',
        ' text',
        'text ',
        'image',
        'video',
        'audio',
        'file',
        'system',
      ]) {
        expect(() => create(type: invalid), throwsFormatException);
      }
    });

    test('MSG-09: Normalizes creation timestamps to UTC', () {
      final localTime = createdAt.toLocal();

      final message = create(creationTime: localTime);

      expect(message.createdAt.isUtc, isTrue);

      expect(message.createdAt.isAtSameMomentAs(localTime), isTrue);

      expect(message.createdAt, createdAt);
    });

    test('MSG-10: Enforces the supported timestamp date range', () {
      final minimum = DateTime.utc(1);

      final maximum = DateTime.utc(9999, 12, 31, 23, 59, 59, 999, 999);

      expect(create(creationTime: minimum).createdAt, minimum);

      expect(create(creationTime: maximum).createdAt, maximum);

      expect(
        () => create(creationTime: DateTime.utc(0)),
        throwsFormatException,
      );

      expect(
        () => create(creationTime: DateTime.utc(10000)),
        throwsFormatException,
      );
    });

    test('MSG-11: Exposes consistent structural validators', () {
      expect(Message.isValidConversationId(canonicalConversationId), isTrue);

      expect(
        Message.isValidConversationId('${bobSentryId}_$aliceSentryId'),
        isFalse,
      );

      expect(Message.isValidText('Hello'), isTrue);

      expect(Message.isValidText(' '), isFalse);

      expect(Message.isValidText('a' * 2001), isFalse);

      expect(Message.isValidType('text'), isTrue);

      expect(Message.isValidType('image'), isFalse);
    });

    test('MSG-12: Retains message identity within its parent scope', () {
      const charlieSentryId = 'SNT-QRST-UVWX-YZ23';

      const differentConversationId = '${aliceSentryId}_$charlieSentryId';

      final first = create();

      final second = create(conversationId: differentConversationId);

      expect(first.id, second.id);

      expect(first.conversationId, isNot(equals(second.conversationId)));

      expect(second.conversationId, differentConversationId);
    });
  });

  group('Message - Firestore conversion', () {
    Map<String, dynamic> validDocument() {
      return {
        'senderUid': aliceUid,
        'text': 'Hello, are you available?',
        'type': 'text',
        'createdAt': Timestamp.fromDate(createdAt),
      };
    }

    Message deserialize(
      Map<String, dynamic> data, {
      String id = messageId,
      String conversationId = canonicalConversationId,
    }) {
      return Message.fromFirestore(
        id: id,
        conversationId: conversationId,
        data: data,
      );
    }

    test('MSG-13: Deserialises a valid Firestore message', () {
      final message = deserialize(validDocument());

      expect(message.id, messageId);
      expect(message.conversationId, canonicalConversationId);
      expect(message.senderUid, aliceUid);
      expect(message.text, 'Hello, are you available?');
      expect(message.type, Message.textType);
      expect(message.createdAt, createdAt);
      expect(message.createdAt.isUtc, isTrue);
    });

    test('MSG-14: Serialises exactly four approved fields', () {
      final message = create();

      final data = message.toFirestore();

      expect(data.length, 4);

      expect(
        data.keys,
        unorderedEquals(['senderUid', 'text', 'type', 'createdAt']),
      );

      expect(data['senderUid'], aliceUid);
      expect(data['text'], message.text);
      expect(data['type'], 'text');

      expect(data['createdAt'], isA<Timestamp>());

      expect(data['createdAt'], Timestamp.fromDate(createdAt));

      for (final excluded in [
        'id',
        'messageId',
        'conversationId',
        'recipientId',
        'status',
        'readAt',
        'riskScore',
      ]) {
        expect(data.containsKey(excluded), isFalse);
      }
    });

    test('MSG-15: Preserves message content through round trip', () {
      const originalText = '  Hello,\nare you available?\t  ';

      final original = create(
        id: 'message_roundtrip',
        senderUid: bobUid,
        text: originalText,
        creationTime: createdAt.add(
          const Duration(seconds: 5, microseconds: 123456),
        ),
      );

      final serialized = original.toFirestore();

      final restored = Message.fromFirestore(
        id: original.id,
        conversationId: original.conversationId,
        data: serialized,
      );

      expect(restored.id, original.id);

      expect(restored.conversationId, original.conversationId);

      expect(restored.senderUid, original.senderUid);
      expect(restored.text, originalText);
      expect(restored.type, original.type);
      expect(restored.createdAt, original.createdAt);
      expect(restored.createdAt.isUtc, isTrue);

      expect(
        restored.createdAt.microsecondsSinceEpoch,
        original.createdAt.microsecondsSinceEpoch,
      );

      expect(restored.toFirestore(), equals(serialized));

      serialized['text'] = 'Changed externally';
      serialized['senderUid'] = aliceUid;

      expect(original.text, originalText);
      expect(restored.text, originalText);
      expect(restored.senderUid, bobUid);
    });

    test('MSG-16: Rejects every missing required field', () {
      for (final field in validDocument().keys.toList()) {
        final data = validDocument()..remove(field);

        expect(
          () => deserialize(data),
          throwsFormatException,
          reason: 'Missing field accepted: $field',
        );
      }

      expect(() => deserialize(<String, dynamic>{}), throwsFormatException);
    });

    test('MSG-17: Rejects unexpected persisted fields', () {
      for (final field in [
        'id',
        'messageId',
        'conversationId',
        'recipientUid',
        'status',
        'deliveryState',
        'readAt',
        'riskScore',
        'unexpected',
      ]) {
        final data = validDocument()..[field] = 'unexpected value';

        expect(
          () => deserialize(data),
          throwsFormatException,
          reason: 'Unexpected field accepted: $field',
        );
      }

      final replacedField = validDocument()
        ..remove('text')
        ..['content'] = 'Hello';

      expect(replacedField.length, 4);

      expect(() => deserialize(replacedField), throwsFormatException);
    });

    test('MSG-18: Validates persisted sender attribution', () {
      for (final invalid in <Object?>[
        null,
        123,
        true,
        <String>[],
        '',
        ' ',
        '.',
        '..',
        'invalid/uid',
        '__reserved__',
        'u' * 129,
      ]) {
        final data = validDocument()..['senderUid'] = invalid;

        expect(() => deserialize(data), throwsFormatException);
      }

      final data = validDocument()..['senderUid'] = bobUid;

      expect(deserialize(data).senderUid, bobUid);
    });

    test('MSG-19: Validates persisted message text', () {
      for (final invalid in <Object?>[
        null,
        123,
        true,
        <String>[],
        <String, dynamic>{},
        '',
        ' ',
        '\t\n',
        'a' * 2001,
      ]) {
        final data = validDocument()..['text'] = invalid;

        expect(() => deserialize(data), throwsFormatException);
      }

      final maximumText = 'a' * 2000;

      final data = validDocument()..['text'] = maximumText;

      expect(deserialize(data).text, maximumText);
    });

    test('MSG-20: Rejects unsupported persisted message types', () {
      for (final invalid in <Object?>[
        null,
        123,
        true,
        '',
        'TEXT',
        'Text',
        ' text',
        'text ',
        'image',
        'audio',
        'video',
        'file',
      ]) {
        final data = validDocument()..['type'] = invalid;

        expect(() => deserialize(data), throwsFormatException);
      }

      expect(deserialize(validDocument()).type, Message.textType);
    });

    test('MSG-21: Requires native Firestore timestamps', () {
      for (final invalid in <Object?>[
        null,
        createdAt,
        createdAt.toIso8601String(),
        123456789,
        true,
        <String, dynamic>{'seconds': 123, 'nanoseconds': 0},
      ]) {
        final data = validDocument()..['createdAt'] = invalid;

        expect(() => deserialize(data), throwsFormatException);
      }

      final validTimestamp = Timestamp.fromDate(createdAt);

      final data = validDocument()..['createdAt'] = validTimestamp;

      expect(deserialize(data).createdAt, createdAt);
    });

    test('MSG-22: Validates message and parent path identifiers', () {
      for (final invalid in [
        '',
        ' ',
        'invalid/id',
        '__reserved__',
        'm' * 129,
      ]) {
        expect(
          () => deserialize(validDocument(), id: invalid),
          throwsFormatException,
        );
      }

      for (final invalid in [
        '',
        'conversation-01',
        '${bobSentryId}_$aliceSentryId',
        '${aliceSentryId}_$aliceSentryId',
        canonicalConversationId.toLowerCase(),
        '$canonicalConversationId/extra',
      ]) {
        expect(
          () => deserialize(validDocument(), conversationId: invalid),
          throwsFormatException,
        );
      }

      final message = deserialize(validDocument(), id: 'another_message');

      expect(message.id, 'another_message');
    });

    test('MSG-23: Rejects unsupported sub-microsecond timestamps', () {
      final seconds = Timestamp.fromDate(createdAt).seconds;

      for (final invalidNanoseconds in [1, 999, 1001, 999999999]) {
        final data = validDocument()
          ..['createdAt'] = Timestamp(seconds, invalidNanoseconds);

        expect(() => deserialize(data), throwsFormatException);
      }

      final data = validDocument()..['createdAt'] = Timestamp(seconds, 1000);

      final message = deserialize(data);

      expect(message.createdAt, createdAt.add(const Duration(microseconds: 1)));

      final restoredTimestamp = message.toFirestore()['createdAt'] as Timestamp;

      expect(restoredTimestamp.seconds, seconds);
      expect(restoredTimestamp.nanoseconds, 1000);
    });

    test('MSG-24: Preserves timestamp range and pre-epoch precision', () {
      final minimum = DateTime.utc(1);

      final maximum = DateTime.utc(9999, 12, 31, 23, 59, 59, 999, 999);

      final preEpoch = DateTime.fromMicrosecondsSinceEpoch(-1, isUtc: true);

      for (final instant in [minimum, maximum, preEpoch]) {
        final original = create(creationTime: instant);

        final data = original.toFirestore();

        final restored = deserialize(data);

        expect(restored.createdAt, instant);
        expect(restored.createdAt.isUtc, isTrue);

        expect(
          restored.createdAt.microsecondsSinceEpoch,
          instant.microsecondsSinceEpoch,
        );

        expect(
          restored.toFirestore()['createdAt'],
          Timestamp.fromDate(instant),
        );
      }

      final data = validDocument()..['createdAt'] = Timestamp(-1, 999999000);

      final message = deserialize(data);

      expect(message.createdAt.microsecondsSinceEpoch, -1);

      final timestamp = message.toFirestore()['createdAt'] as Timestamp;

      expect(timestamp.seconds, -1);
      expect(timestamp.nanoseconds, 999999000);
    });
  });

  group('Message - Sender utilities and value equality', () {
    test('MSG-25: Identifies outgoing messages correctly', () {
      final aliceMessage = create(senderUid: aliceUid);

      final bobMessage = create(senderUid: bobUid);

      expect(aliceMessage.isOutgoing(aliceUid), isTrue);

      expect(aliceMessage.isOutgoing(bobUid), isFalse);

      expect(bobMessage.isOutgoing(bobUid), isTrue);

      expect(bobMessage.isOutgoing(aliceUid), isFalse);
    });

    test('MSG-26: Performs exact sender UID comparisons', () {
      final message = create();

      for (final differentUid in [
        '',
        ' ',
        'test-charlie',
        aliceUid.toUpperCase(),
        ' $aliceUid',
        '$aliceUid ',
        aliceSentryId,
        bobUid,
      ]) {
        expect(message.isOutgoing(differentUid), isFalse);
      }

      expect(message.isOutgoing(aliceUid), isTrue);
    });

    test('MSG-27: Independent equivalent messages compare equally', () {
      final first = create();
      final second = create();
      final third = create();

      expect(identical(first, second), isFalse);

      expect(first == first, isTrue);
      expect(first == second, isTrue);
      expect(second == first, isTrue);

      expect(second, third);
      expect(first, third);

      expect(first.hashCode, second.hashCode);

      expect(second.hashCode, third.hashCode);
    });

    test('MSG-28: Firestore round trip preserves value equality', () {
      final original = create(
        id: 'roundtrip_message',
        senderUid: bobUid,
        text: '  Hello,\nare you available?  ',
        creationTime: createdAt.add(
          const Duration(seconds: 5, microseconds: 123456),
        ),
      );

      final restored = Message.fromFirestore(
        id: original.id,
        conversationId: original.conversationId,
        data: original.toFirestore(),
      );

      expect(identical(original, restored), isFalse);

      expect(original, restored);

      expect(original.hashCode, restored.hashCode);
    });

    test('MSG-29: Equality is independent of timestamp timezone', () {
      final utcMessage = create(creationTime: createdAt);

      final localMessage = create(creationTime: createdAt.toLocal());

      expect(utcMessage.createdAt.isUtc, isTrue);

      expect(localMessage.createdAt.isUtc, isTrue);

      expect(utcMessage, localMessage);

      expect(utcMessage.hashCode, localMessage.hashCode);
    });

    test('MSG-30: Distinguishes different message identifiers', () {
      final first = create(id: 'message-01');

      final second = create(id: 'message-02');

      expect(first.conversationId, second.conversationId);

      expect(first.text, second.text);

      expect(first, isNot(equals(second)));

      expect(first, isNot(equals(first.id)));

      expect(first, isNot(equals(null)));
    });

    test('MSG-31: Includes parent conversation in value equality', () {
      const charlieSentryId = 'SNT-QRST-UVWX-YZ23';

      const differentConversationId = '${aliceSentryId}_$charlieSentryId';

      final first = create();

      final second = create(conversationId: differentConversationId);

      expect(first.id, second.id);

      expect(first.conversationId, isNot(equals(second.conversationId)));

      expect(first, isNot(equals(second)));

      final messages = <Message>{first, second};

      expect(messages.length, 2);
    });

    test('MSG-32: Detects sender and exact content differences', () {
      final original = create(text: 'Hello');

      final differentSender = create(senderUid: bobUid, text: 'Hello');

      final differentText = create(text: 'Goodbye');

      final differentWhitespace = create(text: ' Hello ');

      final differentCase = create(text: 'hello');

      for (final different in [
        differentSender,
        differentText,
        differentWhitespace,
        differentCase,
      ]) {
        expect(original.id, different.id);

        expect(original.conversationId, different.conversationId);

        expect(original, isNot(equals(different)));
      }
    });

    test('MSG-33: Detects microsecond timestamp differences', () {
      final original = create();

      final earlier = create(
        creationTime: createdAt.subtract(const Duration(microseconds: 1)),
      );

      final later = create(
        creationTime: createdAt.add(const Duration(microseconds: 1)),
      );

      expect(original.id, earlier.id);
      expect(original.id, later.id);

      expect(original, isNot(equals(earlier)));

      expect(original, isNot(equals(later)));

      expect(earlier, isNot(equals(later)));
    });

    test('MSG-34: Supports hash-based collections consistently', () {
      final first = create();
      final equivalent = create();

      final different = create(id: 'message-02');

      final messages = <Message>{first, equivalent, different};

      expect(messages.length, 2);

      expect(messages.contains(create()), isTrue);

      final labels = <Message, String>{
        first: 'first message',
        different: 'second message',
      };

      expect(labels[equivalent], 'first message');

      labels[equivalent] = 'updated label';

      expect(labels.length, 2);

      expect(labels[first], 'updated label');

      expect(labels[different], 'second message');

      expect(messages.remove(equivalent), isTrue);

      expect(messages.length, 1);
      expect(messages.contains(first), isFalse);
      expect(messages.contains(different), isTrue);
    });
  });

  group('Message - Boundary validation', () {
    test('MSG-35: Enforces multilingual BMP text boundaries', () {
      final maximumText = '你' * 2000;
      final oversizedText = '你' * 2001;

      expect(maximumText.length, 2000);
      expect(oversizedText.length, 2001);

      expect(Message.isValidText(maximumText), isTrue);

      expect(Message.isValidText(oversizedText), isFalse);

      expect(create(text: maximumText).text, maximumText);

      expect(() => create(text: oversizedText), throwsFormatException);

      final message = create(text: maximumText);

      final restored = Message.fromFirestore(
        id: message.id,
        conversationId: message.conversationId,
        data: message.toFirestore(),
      );

      expect(restored, message);
    });

    test('MSG-36: Counts supplementary Unicode code units correctly', () {
      const emoji = '\u{1F642}';

      expect(emoji.length, 2);

      final maximumText = emoji * 1000;
      final oversizedText = emoji * 1001;

      expect(maximumText.length, 2000);
      expect(oversizedText.length, 2002);

      expect(Message.isValidText(maximumText), isTrue);

      expect(Message.isValidText(oversizedText), isFalse);

      final message = create(text: maximumText);

      expect(message.text, maximumText);

      expect(() => create(text: oversizedText), throwsFormatException);

      final restored = Message.fromFirestore(
        id: message.id,
        conversationId: message.conversationId,
        data: message.toFirestore(),
      );

      expect(restored, message);
      expect(restored.hashCode, message.hashCode);
    });

    test('MSG-37: Counts mixed text and whitespace in length limits', () {
      const emoji = '\u{1F642}';

      final baseText = '${'a' * 1997}$emoji';

      final maximumText = '$baseText ';
      final oversizedText = '$baseText  ';

      expect(baseText.length, 1999);
      expect(maximumText.length, 2000);
      expect(oversizedText.length, 2001);

      expect(create(text: baseText).text, baseText);

      expect(create(text: maximumText).text, maximumText);

      expect(() => create(text: oversizedText), throwsFormatException);

      expect(Message.isValidText(oversizedText.trim()), isTrue);

      expect(Message.isValidText(oversizedText), isFalse);
    });

    test('MSG-38: Rejects supported Unicode whitespace-only text', () {
      for (final invalid in [
        '\u00A0',
        '\u3000',
        '\u2003',
        '\u00A0\u3000\u2003',
        ' \t\n\u00A0\u3000 ',
      ]) {
        expect(invalid.trim(), isEmpty);

        expect(Message.isValidText(invalid), isFalse);

        expect(() => create(text: invalid), throwsFormatException);
      }

      const valid = '\u00A0Hello\u3000';

      expect(create(text: valid).text, valid);
    });

    test('MSG-39: Preserves distinct Unicode representations', () {
      const composed = '\u00E9';
      const decomposed = 'e\u0301';

      expect(composed.length, 1);
      expect(decomposed.length, 2);

      final first = create(text: composed);
      final second = create(text: decomposed);

      expect(first.text, composed);
      expect(second.text, decomposed);

      expect(first, isNot(equals(second)));

      for (final original in [first, second]) {
        final restored = Message.fromFirestore(
          id: original.id,
          conversationId: original.conversationId,
          data: original.toFirestore(),
        );

        expect(restored.text, original.text);

        expect(restored.text.codeUnits, orderedEquals(original.text.codeUnits));

        expect(restored, original);
      }
    });

    test('MSG-40: Accepts digit-leading canonical conversation identities', () {
      const digitSentryId = 'SNT-2345-6789-ABCD';

      const canonicalId = '${digitSentryId}_$aliceSentryId';

      const reversedId = '${aliceSentryId}_$digitSentryId';

      expect(canonicalId.length, 37);

      expect(Message.isValidConversationId(canonicalId), isTrue);

      expect(Message.isValidConversationId(reversedId), isFalse);

      final message = create(conversationId: canonicalId);

      expect(message.conversationId, canonicalId);

      expect(() => create(conversationId: reversedId), throwsFormatException);

      final restored = Message.fromFirestore(
        id: message.id,
        conversationId: canonicalId,
        data: message.toFirestore(),
      );

      expect(restored, message);
    });

    test('MSG-41: Rejects malformed parent SENTRY identifiers', () {
      for (final invalidSentryId in [
        'SNT-ABCD-EFGH-JKLI',
        'SNT-ABCD-EFGH-JKLO',
        'SNT-ABCD-EFGH-JKL0',
        'SNT-ABCD-EFGH-JKL1',
        'SNT-ABC-EFGH-JKLM',
        'SNT-ABCDE-EFGH-JKLM',
        'SNT_ABCD_EFGH_JKLM',
        aliceSentryId.toLowerCase(),
      ]) {
        final invalidParent = '${invalidSentryId}_$bobSentryId';

        expect(Message.isValidConversationId(invalidParent), isFalse);

        expect(
          () => create(conversationId: invalidParent),
          throwsFormatException,
        );
      }
    });

    test('MSG-42: Enforces exact message identifier characters', () {
      for (final valid in [
        'A',
        '_',
        '-',
        'ABCxyz123',
        'message-01',
        'message_01',
        'm' * 128,
      ]) {
        expect(create(id: valid).id, valid);
      }

      for (final invalid in [
        'message\n',
        'message\r',
        'message\t',
        'message\u0000',
        ' message',
        'message ',
        'message/01',
        'message.01',
        '__reserved__',
        '____',
        '消息',
        'm' * 129,
      ]) {
        expect(() => create(id: invalid), throwsFormatException);
      }
    });

    test('MSG-43: Preserves exact sender UID representation', () {
      const mixedCaseUid = 'Test-User';

      final message = create(senderUid: mixedCaseUid);

      expect(message.senderUid, mixedCaseUid);

      expect(message.isOutgoing(mixedCaseUid), isTrue);

      expect(message.isOutgoing(mixedCaseUid.toLowerCase()), isFalse);

      expect(message.isOutgoing(' $mixedCaseUid'), isFalse);

      final restored = Message.fromFirestore(
        id: message.id,
        conversationId: message.conversationId,
        data: message.toFirestore(),
      );

      expect(restored.senderUid, mixedCaseUid);
      expect(restored, message);

      final differentSender = create(senderUid: mixedCaseUid.toLowerCase());

      expect(message, isNot(equals(differentSender)));
    });

    test('MSG-44: Isolates model state from mutable Firestore maps', () {
      final original = create(text: 'Original message');

      final input = original.toFirestore();

      final restored = Message.fromFirestore(
        id: original.id,
        conversationId: original.conversationId,
        data: input,
      );

      final originalHash = restored.hashCode;

      input['senderUid'] = bobUid;
      input['text'] = 'Modified input';
      input['type'] = 'image';

      input['createdAt'] = Timestamp.fromDate(
        createdAt.add(const Duration(seconds: 10)),
      );

      expect(restored, original);
      expect(restored.hashCode, originalHash);

      final firstOutput = restored.toFirestore();
      final secondOutput = restored.toFirestore();

      expect(identical(firstOutput, secondOutput), isFalse);

      firstOutput.clear();

      expect(firstOutput, isEmpty);
      expect(secondOutput.length, 4);

      expect(secondOutput['text'], 'Original message');

      expect(secondOutput['senderUid'], aliceUid);

      expect(restored, original);
      expect(restored.hashCode, originalHash);

      expect(restored.toFirestore(), equals(original.toFirestore()));
    });
  });
}
