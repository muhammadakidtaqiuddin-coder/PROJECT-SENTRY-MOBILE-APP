import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/models/conversation.dart';

void main() {
  const aliceUid = 'test-alice';
  const bobUid = 'test-bob';

  const aliceSentryId = 'SNT-ABCD-EFGH-JKLM';
  const bobSentryId = 'SNT-NPQR-STUV-WXYZ';

  const canonicalId = '${aliceSentryId}_$bobSentryId';

  final createdAt = DateTime.utc(2026, 12, 29, 9);

  Conversation create({
    String id = canonicalId,
    List<String> uids = const [aliceUid, bobUid],
    List<String> sentryIds = const [aliceSentryId, bobSentryId],
    String creator = aliceUid,
    DateTime? creationTime,
    DateTime? activityTime,
    String? lastMessageId,
  }) {
    return Conversation(
      id: id,
      participantUids: uids,
      participantSentryIds: sentryIds,
      createdBy: creator,
      createdAt: creationTime ?? createdAt,
      updatedAt: activityTime ?? createdAt,
      lastMessageId: lastMessageId,
    );
  }

  group('Conversation - Core construction', () {
    test('CV-01: Constructs valid empty conversation', () {
      final conversation = create();

      expect(conversation.id, canonicalId);

      expect(conversation.participantUids, [aliceUid, bobUid]);

      expect(conversation.participantSentryIds, [aliceSentryId, bobSentryId]);

      expect(conversation.createdBy, aliceUid);
      expect(conversation.createdAt, createdAt);
      expect(conversation.updatedAt, createdAt);
      expect(conversation.lastMessageId, isNull);
      expect(conversation.id.length, 37);
    });

    test('CV-02: Canonical identity is independent of input order', () {
      final forward = Conversation.canonicalId(aliceSentryId, bobSentryId);

      final reverse = Conversation.canonicalId(bobSentryId, aliceSentryId);

      expect(forward, canonicalId);
      expect(reverse, canonicalId);
      expect(forward.length, 37);
    });

    test('CV-03: Canonical ordering preserves UID correspondence', () {
      final pair = Conversation.canonicalPair(
        firstUid: bobUid,
        firstSentryId: bobSentryId,
        secondUid: aliceUid,
        secondSentryId: aliceSentryId,
      );

      expect(pair.id, canonicalId);

      expect(pair.participantUids, [aliceUid, bobUid]);

      expect(pair.participantSentryIds, [aliceSentryId, bobSentryId]);
    });

    test('CV-04: Rejects noncanonical conversation records', () {
      expect(() => create(id: 'invalid-conversation'), throwsFormatException);

      expect(
        () => create(
          uids: [bobUid, aliceUid],
          sentryIds: [bobSentryId, aliceSentryId],
        ),
        throwsFormatException,
      );
    });

    test('CV-05: Rejects invalid participant membership', () {
      expect(() => create(uids: [aliceUid]), throwsFormatException);

      expect(() => create(uids: [aliceUid, aliceUid]), throwsFormatException);

      expect(() => create(creator: 'test-charlie'), throwsFormatException);
    });

    test('CV-06: Validates conversation activity metadata', () {
      final later = createdAt.add(const Duration(minutes: 1));

      final active = create(activityTime: later, lastMessageId: 'message-01');

      expect(active.lastMessageId, 'message-01');
      expect(active.updatedAt, later);

      expect(() => create(activityTime: later), throwsFormatException);

      expect(
        () => create(
          activityTime: createdAt.subtract(const Duration(seconds: 1)),
          lastMessageId: 'message-01',
        ),
        throwsFormatException,
      );

      expect(() => create(lastMessageId: 'invalid/id'), throwsFormatException);
    });

    test('CV-07: Membership collections remain immutable', () {
      final uids = [aliceUid, bobUid];

      final sentryIds = [aliceSentryId, bobSentryId];

      final conversation = create(uids: uids, sentryIds: sentryIds);

      uids[0] = 'test-charlie';
      sentryIds.clear();

      expect(conversation.participantUids, [aliceUid, bobUid]);

      expect(conversation.participantSentryIds, [aliceSentryId, bobSentryId]);

      expect(
        () => conversation.participantUids.add('test-charlie'),
        throwsUnsupportedError,
      );

      expect(
        () => conversation.participantSentryIds.clear(),
        throwsUnsupportedError,
      );
    });

    test('CV-08: Normalizes timestamps to UTC', () {
      final localTime = createdAt.toLocal();

      final conversation = create(
        creationTime: localTime,
        activityTime: localTime,
      );

      expect(conversation.createdAt.isUtc, isTrue);
      expect(conversation.updatedAt.isUtc, isTrue);
      expect(conversation.createdAt, createdAt);
      expect(conversation.updatedAt, createdAt);
    });
  });

  group('Conversation - Firestore conversion', () {
    Map<String, dynamic> validDocument() {
      return {
        'participantUids': [aliceUid, bobUid],
        'participantSentryIds': [aliceSentryId, bobSentryId],
        'createdBy': aliceUid,
        'createdAt': Timestamp.fromDate(createdAt),
        'updatedAt': Timestamp.fromDate(createdAt),
        'lastMessageId': null,
      };
    }

    Conversation deserialize(
      Map<String, dynamic> data, {
      String id = canonicalId,
    }) {
      return Conversation.fromFirestore(id: id, data: data);
    }

    test('CV-09: Deserialises a valid empty conversation', () {
      final conversation = deserialize(validDocument());

      expect(conversation.id, canonicalId);

      expect(conversation.participantUids, [aliceUid, bobUid]);

      expect(conversation.participantSentryIds, [aliceSentryId, bobSentryId]);

      expect(conversation.createdBy, aliceUid);
      expect(conversation.createdAt, createdAt);
      expect(conversation.updatedAt, createdAt);
      expect(conversation.createdAt.isUtc, isTrue);
      expect(conversation.updatedAt.isUtc, isTrue);
      expect(conversation.lastMessageId, isNull);
    });

    test('CV-10: Preserves active conversation through round trip', () {
      final preciseCreation = createdAt.add(
        const Duration(microseconds: 123456),
      );

      final preciseActivity = preciseCreation.add(
        const Duration(seconds: 10, microseconds: 789),
      );

      final original = create(
        creator: bobUid,
        creationTime: preciseCreation,
        activityTime: preciseActivity,
        lastMessageId: 'message-01',
      );

      final restored = deserialize(original.toFirestore());

      expect(restored.id, original.id);

      expect(restored.participantUids, original.participantUids);

      expect(restored.participantSentryIds, original.participantSentryIds);

      expect(restored.createdBy, bobUid);

      expect(
        restored.createdAt.microsecondsSinceEpoch,
        preciseCreation.microsecondsSinceEpoch,
      );

      expect(
        restored.updatedAt.microsecondsSinceEpoch,
        preciseActivity.microsecondsSinceEpoch,
      );

      expect(restored.lastMessageId, 'message-01');
    });

    test('CV-11: Serialises exactly six approved fields', () {
      final data = create().toFirestore();

      expect(
        data.keys,
        unorderedEquals([
          'participantUids',
          'participantSentryIds',
          'createdBy',
          'createdAt',
          'updatedAt',
          'lastMessageId',
        ]),
      );

      expect(data.length, 6);
      expect(data.containsKey('id'), isFalse);

      expect(data.containsKey('lastMessage'), isFalse);

      expect(data.containsKey('unreadCount'), isFalse);

      expect(data.containsKey('riskScore'), isFalse);

      expect(data['participantUids'], [aliceUid, bobUid]);

      expect(data['participantSentryIds'], [aliceSentryId, bobSentryId]);

      expect(data['createdBy'], aliceUid);

      expect(data['createdAt'], isA<Timestamp>());
      expect(data['updatedAt'], isA<Timestamp>());

      expect((data['createdAt'] as Timestamp).toDate().toUtc(), createdAt);

      expect(data.containsKey('lastMessageId'), isTrue);

      expect(data['lastMessageId'], isNull);
    });

    test('CV-12: Rejects every missing required field', () {
      final requiredFields = validDocument().keys.toList();

      for (final field in requiredFields) {
        final data = validDocument()..remove(field);

        expect(
          () => deserialize(data),
          throwsFormatException,
          reason: 'Missing required field: $field',
        );
      }
    });

    test('CV-13: Rejects unexpected persisted fields', () {
      for (final field in [
        'id',
        'lastMessage',
        'unreadCount',
        'riskScore',
        'unexpected',
      ]) {
        final data = validDocument()..[field] = 'unexpected value';

        expect(
          () => deserialize(data),
          throwsFormatException,
          reason: 'Unexpected field: $field',
        );
      }

      // Exact field membership matters, not just
      // the total number of fields.
      final substituted = validDocument()
        ..remove('lastMessageId')
        ..['unexpected'] = null;

      expect(substituted.length, 6);

      expect(() => deserialize(substituted), throwsFormatException);
    });

    test('CV-14: Rejects invalid participant collection types', () {
      for (final field in ['participantUids', 'participantSentryIds']) {
        for (final invalid in <Object?>[
          null,
          'not-a-list',
          123,
          true,
          {'first': 'invalid'},
        ]) {
          final data = validDocument()..[field] = invalid;

          expect(
            () => deserialize(data),
            throwsFormatException,
            reason: 'Invalid collection: $field',
          );
        }
      }
    });

    test('CV-15: Rejects non-string participant elements', () {
      final invalidUids = validDocument()
        ..['participantUids'] = [aliceUid, 123];

      final invalidSentryIds = validDocument()
        ..['participantSentryIds'] = [aliceSentryId, null];

      expect(() => deserialize(invalidUids), throwsFormatException);

      expect(() => deserialize(invalidSentryIds), throwsFormatException);
    });

    test('CV-16: Rejects malformed persisted conversation identities', () {
      expect(
        () => deserialize(validDocument(), id: 'invalid-conversation'),
        throwsFormatException,
      );

      final reversed = validDocument()
        ..['participantUids'] = [bobUid, aliceUid]
        ..['participantSentryIds'] = [bobSentryId, aliceSentryId];

      expect(() => deserialize(reversed), throwsFormatException);

      final repeatedUid = validDocument()
        ..['participantUids'] = [aliceUid, aliceUid];

      expect(() => deserialize(repeatedUid), throwsFormatException);

      final malformedSentry = validDocument()
        ..['participantSentryIds'] = [aliceSentryId, 'invalid-sentry-id'];

      expect(() => deserialize(malformedSentry), throwsFormatException);
    });

    test('CV-17: Validates persisted creator attribution', () {
      for (final invalid in <Object?>[null, 123, true, '', 'test-charlie']) {
        final data = validDocument()..['createdBy'] = invalid;

        expect(() => deserialize(data), throwsFormatException);
      }

      final validBobCreator = validDocument()..['createdBy'] = bobUid;

      expect(deserialize(validBobCreator).createdBy, bobUid);
    });

    test('CV-18: Requires valid native Firestore timestamps', () {
      for (final field in ['createdAt', 'updatedAt']) {
        for (final invalid in <Object?>[
          null,
          createdAt,
          createdAt.toIso8601String(),
          123456,
          true,
        ]) {
          final data = validDocument()..[field] = invalid;

          expect(
            () => deserialize(data),
            throwsFormatException,
            reason: 'Invalid timestamp: $field',
          );
        }
      }

      final reversedTime = validDocument()
        ..['updatedAt'] = Timestamp.fromDate(
          createdAt.subtract(const Duration(seconds: 1)),
        )
        ..['lastMessageId'] = 'message-01';

      expect(() => deserialize(reversedTime), throwsFormatException);

      final invalidEmpty = validDocument()
        ..['updatedAt'] = Timestamp.fromDate(
          createdAt.add(const Duration(seconds: 1)),
        );

      expect(() => deserialize(invalidEmpty), throwsFormatException);
    });

    test('CV-19: Validates nullable latest message references', () {
      expect(deserialize(validDocument()).lastMessageId, isNull);

      for (final invalid in <Object?>[
        123,
        true,
        '',
        ' ',
        'invalid/id',
        '__reserved__',
      ]) {
        final data = validDocument()..['lastMessageId'] = invalid;

        expect(() => deserialize(data), throwsFormatException);
      }

      final valid = validDocument()..['lastMessageId'] = 'message_01';

      expect(deserialize(valid).lastMessageId, 'message_01');
    });

    test('CV-20: Conversion does not expose mutable model state', () {
      final input = validDocument();

      final conversation = deserialize(input);

      (input['participantUids'] as List<String>).clear();

      (input['participantSentryIds'] as List<String>).clear();

      input['createdBy'] = 'test-charlie';

      expect(conversation.participantUids, [aliceUid, bobUid]);

      expect(conversation.participantSentryIds, [aliceSentryId, bobSentryId]);

      expect(conversation.createdBy, aliceUid);

      final firstOutput = conversation.toFirestore();

      (firstOutput['participantUids'] as List<String>).clear();

      (firstOutput['participantSentryIds'] as List<String>).clear();

      firstOutput['createdBy'] = 'test-charlie';

      final secondOutput = conversation.toFirestore();

      expect(secondOutput['participantUids'], [aliceUid, bobUid]);

      expect(secondOutput['participantSentryIds'], [
        aliceSentryId,
        bobSentryId,
      ]);

      expect(secondOutput['createdBy'], aliceUid);
      expect(conversation.createdBy, aliceUid);
    });

    test('CV-21: Rejects unsupported sub-microsecond timestamps', () {
      final timestamp = Timestamp.fromDate(createdAt);

      final subMicrosecond = Timestamp(timestamp.seconds, 1);

      for (final field in ['createdAt', 'updatedAt']) {
        final data = validDocument()..[field] = subMicrosecond;

        expect(() => deserialize(data), throwsFormatException);
      }

      final supported = createdAt.add(const Duration(microseconds: 1));

      final data = validDocument()
        ..['createdAt'] = Timestamp.fromDate(supported)
        ..['updatedAt'] = Timestamp.fromDate(supported);

      final conversation = deserialize(data);

      expect(
        conversation.createdAt.microsecondsSinceEpoch,
        supported.microsecondsSinceEpoch,
      );
    });

    test('CV-22: Enforces the Firestore timestamp range', () {
      for (final invalid in [DateTime.utc(0), DateTime.utc(10000)]) {
        expect(
          () => create(creationTime: invalid, activityTime: invalid),
          throwsFormatException,
        );

        expect(
          () => create(activityTime: invalid, lastMessageId: 'message-01'),
          throwsFormatException,
        );
      }

      final minimum = DateTime.utc(1, 1, 1);

      final maximum = DateTime.utc(9999, 12, 31, 23, 59, 59, 999, 999);

      for (final valid in [minimum, maximum]) {
        final original = create(creationTime: valid, activityTime: valid);

        final restored = deserialize(original.toFirestore());

        expect(restored.createdAt, valid);
        expect(restored.updatedAt, valid);
      }
    });
  });

  group('Conversation - Membership and value equality', () {
    test('CV-23: Checks exact participant membership', () {
      final conversation = create();

      expect(conversation.containsParticipant(aliceUid), isTrue);

      expect(conversation.containsParticipant(bobUid), isTrue);

      for (final invalid in [
        'test-charlie',
        '',
        ' ',
        aliceUid.toUpperCase(),
        ' $aliceUid',
        '$bobUid ',
        aliceSentryId,
      ]) {
        expect(
          conversation.containsParticipant(invalid),
          isFalse,
          reason: 'Unexpected membership: $invalid',
        );
      }
    });

    test('CV-24: Resolves the other participant in both directions', () {
      final conversation = create();

      expect(conversation.otherParticipantUid(aliceUid), bobUid);

      expect(conversation.otherParticipantUid(bobUid), aliceUid);

      final bobCreatedConversation = create(creator: bobUid);

      expect(bobCreatedConversation.otherParticipantUid(aliceUid), bobUid);

      expect(bobCreatedConversation.otherParticipantUid(bobUid), aliceUid);
    });

    test('CV-25: Rejects recipient resolution for nonparticipants', () {
      final conversation = create();

      for (final invalid in [
        'test-charlie',
        '',
        ' ',
        aliceSentryId,
        aliceUid.toUpperCase(),
      ]) {
        expect(
          () => conversation.otherParticipantUid(invalid),
          throwsArgumentError,
        );
      }
    });

    test('CV-26: Independent equivalent instances compare equally', () {
      final first = create();

      final second = create(
        uids: [aliceUid, bobUid],
        sentryIds: [aliceSentryId, bobSentryId],
      );

      expect(identical(first, second), isFalse);

      expect(first == second, isTrue);
      expect(second == first, isTrue);
      expect(first == first, isTrue);

      expect(first.hashCode, second.hashCode);

      final third = create();

      expect(second, third);
      expect(first, third);
    });

    test('CV-27: Firestore round trip preserves value equality', () {
      final original = create(
        creator: bobUid,
        activityTime: createdAt.add(
          const Duration(seconds: 5, microseconds: 123),
        ),
        lastMessageId: 'message-01',
      );

      final restored = Conversation.fromFirestore(
        id: original.id,
        data: original.toFirestore(),
      );

      expect(identical(original, restored), isFalse);

      expect(original, restored);

      expect(original.hashCode, restored.hashCode);
    });

    test('CV-28: Equality is independent of timestamp timezone', () {
      final later = createdAt.add(const Duration(minutes: 1));

      final utcConversation = create(
        creationTime: createdAt,
        activityTime: later,
        lastMessageId: 'message-01',
      );

      final localConversation = create(
        creationTime: createdAt.toLocal(),
        activityTime: later.toLocal(),
        lastMessageId: 'message-01',
      );

      expect(utcConversation, localConversation);

      expect(utcConversation.hashCode, localConversation.hashCode);
    });

    test('CV-29: Detects creator and participant differences', () {
      final original = create();

      final differentCreator = create(creator: bobUid);

      expect(original, isNot(equals(differentCreator)));

      final differentUid = create(uids: [aliceUid, 'test-charlie']);

      expect(original, isNot(equals(differentUid)));

      final differentUidOrder = create(uids: [bobUid, aliceUid]);

      expect(original, isNot(equals(differentUidOrder)));
    });

    test('CV-30: Detects timestamp and activity differences', () {
      final later = createdAt.add(const Duration(minutes: 1));

      final original = create(activityTime: later, lastMessageId: 'message-01');

      final differentCreation = create(
        creationTime: createdAt.subtract(const Duration(microseconds: 1)),
        activityTime: later,
        lastMessageId: 'message-01',
      );

      final differentActivity = create(
        activityTime: later.add(const Duration(microseconds: 1)),
        lastMessageId: 'message-01',
      );

      final differentMessage = create(
        activityTime: later,
        lastMessageId: 'message-02',
      );

      final empty = create();

      for (final different in [
        differentCreation,
        differentActivity,
        differentMessage,
        empty,
      ]) {
        expect(original.id, different.id);

        expect(original, isNot(equals(different)));
      }
    });

    test('CV-31: Distinguishes different conversation identities', () {
      const charlieSentryId = 'SNT-QRST-UVWX-YZ23';

      final original = create();

      final different = create(
        id: Conversation.canonicalId(aliceSentryId, charlieSentryId),
        uids: [aliceUid, 'test-charlie'],
        sentryIds: [aliceSentryId, charlieSentryId],
      );

      expect(original.id, isNot(equals(different.id)));

      expect(original, isNot(equals(different)));

      expect(original, isNot(equals(original.id)));

      expect(original, isNot(equals(null)));
    });

    test('CV-32: Supports hash-based collections consistently', () {
      final first = create();
      final equivalent = create();

      final active = create(
        activityTime: createdAt.add(const Duration(seconds: 1)),
        lastMessageId: 'message-01',
      );

      final conversations = <Conversation>{first, equivalent, active};

      expect(conversations.length, 2);

      expect(conversations.contains(create()), isTrue);

      final labels = <Conversation, String>{first: 'empty', active: 'active'};

      expect(labels[equivalent], 'empty');

      labels[equivalent] = 'updated label';

      expect(labels.length, 2);
      expect(labels[first], 'updated label');
      expect(labels[active], 'active');
    });
  });

  group('Conversation - Boundary validation', () {
    test('CV-33: Enforces participant UID length boundaries', () {
      final maximumUid = 'a' * 128;
      final oversizedUid = 'a' * 129;

      expect(Conversation.isValidParticipantUid('a'), isTrue);

      expect(Conversation.isValidParticipantUid(maximumUid), isTrue);

      expect(Conversation.isValidParticipantUid(oversizedUid), isFalse);

      final conversation = create(
        uids: [maximumUid, bobUid],
        creator: maximumUid,
      );

      expect(conversation.participantUids[0], maximumUid);

      expect(
        () => create(uids: [oversizedUid, bobUid], creator: oversizedUid),
        throwsFormatException,
      );
    });

    test('CV-34: Rejects invalid participant path identifiers', () {
      for (final invalid in [
        '',
        ' ',
        '\t\n',
        '.',
        '..',
        'invalid/uid',
        '/invalid',
        'invalid/',
        '__reserved__',
        '____',
      ]) {
        expect(
          Conversation.isValidParticipantUid(invalid),
          isFalse,
          reason: 'Invalid UID accepted: $invalid',
        );

        expect(
          () => create(uids: [invalid, bobUid], creator: invalid),
          throwsFormatException,
        );
      }

      for (final valid in ['test-user', 'test_user', 'User123', 'a.b']) {
        expect(Conversation.isValidParticipantUid(valid), isTrue);
      }
    });

    test('CV-35: Enforces message identifier length boundaries', () {
      final maximumId = 'm' * 128;
      final oversizedId = 'm' * 129;

      expect(Conversation.isValidMessageId('m'), isTrue);

      expect(Conversation.isValidMessageId(maximumId), isTrue);

      expect(Conversation.isValidMessageId(oversizedId), isFalse);

      expect(create(lastMessageId: maximumId).lastMessageId, maximumId);

      expect(() => create(lastMessageId: oversizedId), throwsFormatException);
    });

    test('CV-36: Enforces message identifier character restrictions', () {
      for (final valid in [
        'message-01',
        'message_01',
        'ABCxyz123',
        'A',
        '_',
        '-',
      ]) {
        expect(Conversation.isValidMessageId(valid), isTrue);
      }

      for (final invalid in [
        '',
        ' ',
        '.',
        '..',
        'message.01',
        'message/01',
        'message 01',
        'message\n',
        'message\t',
        '__reserved__',
        '____',
        '消息',
      ]) {
        expect(
          Conversation.isValidMessageId(invalid),
          isFalse,
          reason: 'Invalid message ID accepted: $invalid',
        );

        expect(() => create(lastMessageId: invalid), throwsFormatException);
      }
    });

    test('CV-37: Requires strict canonical SENTRY identifiers', () {
      for (final invalid in [
        '',
        aliceSentryId.toLowerCase(),
        ' $aliceSentryId',
        '$aliceSentryId ',
        'SNT-ABCD-EFGH-JKLI',
        'SNT-ABCD-EFGH-JKL0',
        'SNT_ABCD_EFGH_JKLM',
        'SNT-ABC-EFGH-JKLM',
        'SNT-ABCDE-EFGH-JKLM',
      ]) {
        expect(
          () => Conversation.canonicalId(invalid, bobSentryId),
          throwsFormatException,
        );

        expect(
          () => create(sentryIds: [invalid, bobSentryId]),
          throwsFormatException,
        );
      }
    });

    test('CV-38: Rejects incorrect participant cardinalities', () {
      const charlieSentryId = 'SNT-QRST-UVWX-YZ23';

      for (final invalidUids in <List<String>>[
        [],
        [aliceUid],
        [aliceUid, bobUid, 'test-charlie'],
      ]) {
        expect(() => create(uids: invalidUids), throwsFormatException);
      }

      for (final invalidSentryIds in <List<String>>[
        [],
        [aliceSentryId],
        [aliceSentryId, bobSentryId, charlieSentryId],
      ]) {
        expect(
          () => create(sentryIds: invalidSentryIds),
          throwsFormatException,
        );
      }
    });

    test('CV-39: Rejects duplicate participant identities', () {
      expect(
        () => Conversation.canonicalId(aliceSentryId, aliceSentryId),
        throwsFormatException,
      );

      expect(
        () => Conversation.canonicalPair(
          firstUid: aliceUid,
          firstSentryId: aliceSentryId,
          secondUid: aliceUid,
          secondSentryId: bobSentryId,
        ),
        throwsFormatException,
      );

      expect(
        () => Conversation.canonicalPair(
          firstUid: aliceUid,
          firstSentryId: aliceSentryId,
          secondUid: bobUid,
          secondSentryId: aliceSentryId,
        ),
        throwsFormatException,
      );

      expect(
        () => create(sentryIds: [aliceSentryId, aliceSentryId]),
        throwsFormatException,
      );
    });

    test('CV-40: Sorts digit-leading SENTRY identity pairs correctly', () {
      const digitSentryId = 'SNT-2345-6789-ABCD';

      const letterUid = 'aaa-user';
      const digitUid = 'zzz-user';

      final forward = Conversation.canonicalPair(
        firstUid: letterUid,
        firstSentryId: aliceSentryId,
        secondUid: digitUid,
        secondSentryId: digitSentryId,
      );

      final reverse = Conversation.canonicalPair(
        firstUid: digitUid,
        firstSentryId: digitSentryId,
        secondUid: letterUid,
        secondSentryId: aliceSentryId,
      );

      final expectedId = '${digitSentryId}_$aliceSentryId';

      expect(forward.id, expectedId);
      expect(reverse.id, expectedId);

      expect(forward.participantUids, [digitUid, letterUid]);

      expect(forward.participantSentryIds, [digitSentryId, aliceSentryId]);

      expect(reverse.participantUids, forward.participantUids);

      expect(reverse.participantSentryIds, forward.participantSentryIds);

      expect(() => forward.participantUids.clear(), throwsUnsupportedError);

      expect(
        () => forward.participantSentryIds.clear(),
        throwsUnsupportedError,
      );
    });

    test('CV-41: Requires exact creator identity correspondence', () {
      for (final invalid in [
        '',
        ' ',
        'test-charlie',
        aliceSentryId,
        aliceUid.toUpperCase(),
        ' $aliceUid',
        '$bobUid ',
      ]) {
        expect(() => create(creator: invalid), throwsFormatException);
      }

      expect(create(creator: aliceUid).createdBy, aliceUid);

      expect(create(creator: bobUid).createdBy, bobUid);
    });

    test('CV-42: Supports valid equal-timestamp activity states', () {
      final empty = create();

      final active = create(
        activityTime: createdAt,
        lastMessageId: 'message-01',
      );

      expect(active.updatedAt, active.createdAt);

      expect(active.lastMessageId, 'message-01');
      expect(empty.id, active.id);
      expect(empty, isNot(equals(active)));

      final restored = Conversation.fromFirestore(
        id: active.id,
        data: active.toFirestore(),
      );

      expect(restored, active);

      final nextActivity = create(
        activityTime: createdAt,
        lastMessageId: 'message-02',
      );

      expect(nextActivity, isNot(equals(active)));
    });

    test('CV-43: Accepts dynamically typed Firestore string arrays', () {
      final dynamicUids = <dynamic>[aliceUid, bobUid];

      final dynamicSentryIds = <dynamic>[aliceSentryId, bobSentryId];

      final data = create().toFirestore()
        ..['participantUids'] = dynamicUids
        ..['participantSentryIds'] = dynamicSentryIds;

      final conversation = Conversation.fromFirestore(
        id: canonicalId,
        data: data,
      );

      expect(conversation, create());

      dynamicUids[0] = 123;
      dynamicSentryIds.clear();

      expect(conversation.participantUids, [aliceUid, bobUid]);

      expect(conversation.participantSentryIds, [aliceSentryId, bobSentryId]);
    });

    test('CV-44: Preserves pre-epoch timestamp precision', () {
      final instant = DateTime.fromMicrosecondsSinceEpoch(-1, isUtc: true);

      final data = create().toFirestore()
        ..['createdAt'] = Timestamp(-1, 999999000)
        ..['updatedAt'] = Timestamp(-1, 999999000);

      final conversation = Conversation.fromFirestore(
        id: canonicalId,
        data: data,
      );

      expect(conversation.createdAt, instant);
      expect(conversation.updatedAt, instant);

      expect(conversation.createdAt.microsecondsSinceEpoch, -1);

      final serialized = conversation.toFirestore();

      final creationTimestamp = serialized['createdAt'] as Timestamp;

      expect(creationTimestamp.seconds, -1);
      expect(creationTimestamp.nanoseconds, 999999000);

      final restored = Conversation.fromFirestore(
        id: canonicalId,
        data: serialized,
      );

      expect(restored, conversation);
      expect(restored.hashCode, conversation.hashCode);
    });
  });
}
