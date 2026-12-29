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
}
