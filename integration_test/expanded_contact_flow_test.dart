import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:project_sentry_mobile_app/core/constants/sentry_id_constants.dart';
import 'package:project_sentry_mobile_app/models/contact.dart';
import 'package:project_sentry_mobile_app/models/contact_result.dart';

import 'support/emulator_fixture.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late EmulatorFixture f;
  setUpAll(EmulatorFixture.initialize);
  setUp(() async {
    f = EmulatorFixture();
    await f.auth.signOut();
  });
  tearDown(() async {
    await f.auth.signOut();
  });
  void scenario(String name, Future<void> Function() run) {
    testWidgets(name, (tester) async {
      await tester.runAsync(run);
    }, timeout: const Timeout(Duration(minutes: 2)));
  }

  Future<String> target() async {
    await f.account();
    return f.register();
  }

  Future<String> pair() async {
    final id = await target();
    await f.account();
    await f.register();
    return id;
  }

  Future<Contact> add(String id) async {
    final r = await f.contacts.addContact(sentryId: id);
    expect(r.isSuccess, isTrue, reason: r.message);
    return r.data!;
  }

  Future<List<Contact>> list() async {
    final r = await f.contacts.getContacts();
    expect(r.isSuccess, isTrue, reason: r.message);
    return r.data!;
  }

  scenario('ID01 valid new identity', () async {
    await f.account();
    final id = await f.register();
    expect(SentryIdConstants.isValid(id), isTrue);
  });
  scenario('ID02 atomic profile and directory', () async {
    await f.account();
    final id = await f.register();
    final p = await f.read(f.user(f.uid));
    final d = await f.read(f.directory(id));
    expect(p['sentryId'], id);
    expect(d['uid'], f.uid);
    expect(d['displayName'], p['displayName']);
  });
  scenario('ID03 duplicate profile', () async {
    await f.account();
    final id = await f.register();
    expect(
      (await f.profiles().createProfile(displayName: 'Other User')).errorCode,
      'already-exists',
    );
    expect((await f.read(f.user(f.uid)))['sentryId'], id);
  });
  scenario('ID04 collision retry', () async {
    final occupied = await target();
    await f.account();
    final fresh = await f.unusedId();
    var calls = 0;
    final r = await f
        .profiles(generator: () => calls++ == 0 ? occupied : fresh)
        .createProfile(displayName: 'Retry User');
    expect(r.isSuccess, isTrue, reason: r.message);
    expect(r.profile!.sentryId, fresh);
    expect(calls, 2);
  });
  scenario('ID05 five collisions fail', () async {
    final occupied = await target();
    await f.account();
    var calls = 0;
    final r = await f
        .profiles(
          generator: () {
            calls++;
            return occupied;
          },
        )
        .createProfile(displayName: 'Retry User');
    expect(r.errorCode, 'identity-allocation-failed');
    expect(calls, 5);
    expect(
      (await f.user(f.uid).get(const GetOptions(source: Source.server))).exists,
      isFalse,
    );
  });
  scenario('ID06 legacy migration', () async {
    await f.account();
    await f.legacy();
    final r = await f.profiles().getProfile();
    expect(r.isSuccess, isTrue, reason: r.message);
    expect(r.profile!.hasSentryId, isTrue);
    expect(r.profile!.displayName, 'Legacy User');
  });
  scenario('ID07 legacy creation preserved', () async {
    await f.account();
    await f.legacy();
    final before = await f.read(f.user(f.uid));
    final r = await f.profiles().getProfile();
    expect(r.isSuccess, isTrue);
    expect((await f.read(f.user(f.uid)))['createdAt'], before['createdAt']);
  });
  scenario('ID08 repeat migration stable', () async {
    await f.account();
    await f.legacy();
    final a = await f.profiles().getProfile();
    final b = await f.profiles().getProfile();
    expect(a.isSuccess && b.isSuccess, isTrue);
    expect(b.profile!.sentryId, a.profile!.sentryId);
  });
  scenario('ID09 registered identity retained', () async {
    await f.account();
    final id = await f.register();
    final r = await f
        .profiles(generator: () => throw StateError('Unexpected allocation'))
        .getProfile();
    expect(r.isSuccess, isTrue);
    expect(r.profile!.sentryId, id);
  });
  scenario('ID10 missing directory rejected', () async {
    await f.account();
    final id = await f.register();
    await f.admin('DELETE', 'userDirectory/$id');
    expect((await f.profiles().getProfile()).errorCode, 'identity-mismatch');
  });
  scenario('PS01 name synchronized', () async {
    await f.account();
    final id = await f.register();
    final r = await f.profiles().updateProfile(displayName: 'Updated User');
    expect(r.isSuccess, isTrue, reason: r.message);
    final after = await f.read(f.user(f.uid));
    final directory = await f.read(f.directory(id));
    expect(after['displayName'], 'Updated User');
    expect(directory['displayName'], 'Updated User');
  });
  scenario('PS02 ID unchanged', () async {
    await f.account();
    final id = await f.register();
    final r = await f.profiles().updateProfile(displayName: 'Updated User');
    expect(r.isSuccess, isTrue, reason: r.message);
    final after = await f.read(f.user(f.uid));
    expect(after['sentryId'], id);
    expect(r.profile!.sentryId, id);
  });
  scenario('PS03 profile creation unchanged', () async {
    await f.account();
    await f.register();
    final before = await f.read(f.user(f.uid));
    final r = await f.profiles().updateProfile(displayName: 'Updated User');
    expect(r.isSuccess, isTrue, reason: r.message);
    final after = await f.read(f.user(f.uid));
    expect(after['createdAt'], before['createdAt']);
  });
  scenario('PS04 directory creation unchanged', () async {
    await f.account();
    final id = await f.register();
    final oldDirectory = await f.read(f.directory(id));
    final r = await f.profiles().updateProfile(displayName: 'Updated User');
    expect(r.isSuccess, isTrue, reason: r.message);
    final directory = await f.read(f.directory(id));
    expect(directory['createdAt'], oldDirectory['createdAt']);
  });
  scenario('PS05 invalid name', () async {
    await f.account();
    await f.register();
    expect(
      (await f.profiles().updateProfile(displayName: ' ')).errorCode,
      'invalid-display-name',
    );
    expect((await f.read(f.user(f.uid)))['displayName'], 'Test User');
  });
  scenario('PS06 unauthenticated update', () async {
    expect(
      (await f.profiles().updateProfile(displayName: 'Updated User')).errorCode,
      'unauthenticated',
    );
  });
  scenario('PS07 inconsistent directory', () async {
    await f.account();
    final id = await f.register();
    final d = await f.read(f.directory(id));
    await f.admin('PATCH', 'userDirectory/$id', {
      'uid': {'stringValue': f.uid},
      'displayName': {'stringValue': 'Wrong Name'},
      'createdAt': {
        'timestampValue': (d['createdAt'] as Timestamp)
            .toDate()
            .toUtc()
            .toIso8601String(),
      },
    });
    expect(
      (await f.profiles().updateProfile(displayName: 'Updated User')).errorCode,
      'identity-mismatch',
    );
    expect((await f.read(f.user(f.uid)))['displayName'], 'Test User');
  });
  scenario('CT01 canonical discovery', () async {
    final id = await pair();
    final r = await f.contacts.discoverUser(sentryId: id);
    expect(r.isSuccess, isTrue);
    expect(r.data!.sentryId, id);
  });
  scenario('CT02 normalized discovery', () async {
    final id = await pair();
    final r = await f.contacts.discoverUser(sentryId: ' ${id.toLowerCase()} ');
    expect(r.isSuccess, isTrue);
    expect(r.data!.sentryId, id);
  });
  scenario('CT03 invalid ID', () async {
    await f.account();
    expect(
      (await f.contacts.discoverUser(sentryId: 'invalid')).errorCode,
      'invalid-sentry-id',
    );
  });
  scenario('CT04 unknown ID', () async {
    await f.account();
    final id = await f.unusedId();
    expect(
      (await f.contacts.discoverUser(sentryId: id)).errorCode,
      'user-not-found',
    );
  });
  scenario('CT05 add contact', () async {
    final id = await pair();
    final c = await add(id);
    expect(c.sentryId, id);
    expect(await list(), contains(c));
  });
  scenario('CT06 self rejected', () async {
    await f.account();
    final id = await f.register();
    expect(
      (await f.contacts.addContact(sentryId: id)).errorCode,
      'self-contact',
    );
    expect(await list(), isEmpty);
  });
  scenario('CT07 duplicate rejected', () async {
    final id = await pair();
    await add(id);
    expect(
      (await f.contacts.addContact(sentryId: id)).errorCode,
      'already-exists',
    );
    expect(await list(), hasLength(1));
  });
  scenario('CT08 unregistered owner', () async {
    final id = await target();
    await f.account();
    expect(
      (await f.contacts.addContact(sentryId: id)).errorCode,
      'identity-not-registered',
    );
  });
  scenario('CT09 empty list', () async {
    await f.account();
    await f.register();
    expect(await list(), isEmpty);
  });
  scenario('CT10 multiple contacts', () async {
    final a = await target();
    final b = await target();
    await f.account();
    await f.register();
    await add(a);
    await add(b);
    expect((await list()).map((c) => c.sentryId), unorderedEquals([a, b]));
  });
  scenario('CT11 immutable list', () async {
    final id = await pair();
    final c = await add(id);
    final items = await list();
    expect(() => items.add(c), throwsUnsupportedError);
  });
  scenario('CT12 remove contact', () async {
    final id = await pair();
    final c = await add(id);
    expect(
      (await f.contacts.removeContact(contactUid: c.contactUid)).isSuccess,
      isTrue,
    );
    expect(await list(), isEmpty);
  });
  scenario('CT13 missing remove', () async {
    await f.account();
    await f.register();
    expect(
      (await f.contacts.removeContact(contactUid: 'missing-test-uid'))
          .errorCode,
      'not-found',
    );
  });
  scenario('CT14 invalid UID', () async {
    await f.account();
    expect(
      (await f.contacts.removeContact(contactUid: 'a/b')).errorCode,
      'invalid-contact-uid',
    );
  });
  scenario('CT15 readd', () async {
    final id = await pair();
    final c = await add(id);
    expect(
      (await f.contacts.removeContact(contactUid: c.contactUid)).isSuccess,
      isTrue,
    );
    final again = await add(id);
    expect(again.contactUid, c.contactUid);
    expect(await list(), hasLength(1));
  });
  scenario('CT16 unidirectional', () async {
    final email = await f.account();
    final id = await f.register();
    await f.account();
    await f.register();
    await add(id);
    await f.login(email);
    expect(await list(), isEmpty);
  });
  scenario('SO01 unauthenticated contact operations', () async {
    expect((await f.contacts.getContacts()).errorCode, 'unauthenticated');
    expect(
      (await f.contacts.discoverUser(sentryId: 'invalid')).errorCode,
      'unauthenticated',
    );
    expect(
      (await f.contacts.addContact(sentryId: 'invalid')).errorCode,
      'unauthenticated',
    );
    expect(
      (await f.contacts.removeContact(contactUid: 'missing')).errorCode,
      'unauthenticated',
    );
    expect(
      (await f.contacts.watchContacts().first).errorCode,
      'unauthenticated',
    );
  });
  scenario('SO02 confirmed profile stream', () async {
    await f.account();
    final id = await f.register();
    final r = await f.profiles().watchProfile().first.timeout(
      const Duration(seconds: 30),
    );
    expect(r.isSuccess, isTrue, reason: r.message);
    expect(r.profile!.sentryId, id);
  });
  scenario('SO03 confirmed contact stream', () async {
    final id = await pair();
    final c = await add(id);
    final r = await f.contacts.watchContacts().first.timeout(
      const Duration(seconds: 30),
    );
    expect(r.isSuccess, isTrue);
    expect(r.data, contains(c));
  });
  scenario('SO04 observed addition', () async {
    final id = await pair();
    final events = StreamIterator(f.contacts.watchContacts());
    try {
      expect(
        await events.moveNext().timeout(const Duration(seconds: 30)),
        isTrue,
      );
      expect(events.current.isSuccess, isTrue);
      expect(events.current.data, isEmpty);
      await add(id);
      await (() async {
        while (await events.moveNext()) {
          expect(events.current.isSuccess, isTrue);
          if (events.current.data!.length == 1) return;
        }
        fail('Stream closed before mutation observed');
      })().timeout(const Duration(seconds: 30));
    } finally {
      await events.cancel();
    }
  });
  scenario('SO05 observed removal', () async {
    final id = await pair();
    final c = await add(id);
    final events = StreamIterator(f.contacts.watchContacts());
    try {
      expect(
        await events.moveNext().timeout(const Duration(seconds: 30)),
        isTrue,
      );
      expect(events.current.isSuccess, isTrue);
      expect(events.current.data, hasLength(1));
      expect(
        (await f.contacts.removeContact(contactUid: c.contactUid)).isSuccess,
        isTrue,
      );
      await (() async {
        while (await events.moveNext()) {
          expect(events.current.isSuccess, isTrue);
          if (events.current.data!.isEmpty) return;
        }
        fail('Stream closed before mutation observed');
      })().timeout(const Duration(seconds: 30));
    } finally {
      await events.cancel();
    }
  });
  scenario('SO06 account switch terminates stream', () async {
    final id = await pair();
    await add(id);
    final events = StreamIterator(f.contacts.watchContacts());
    try {
      expect(
        await events.moveNext().timeout(const Duration(seconds: 30)),
        isTrue,
      );
      expect(events.current.data, hasLength(1));
      await f.account();
      await (() async {
        while (await events.moveNext()) {
          if (events.current.errorCode == 'session-changed') {
            expect(events.current.data, isNull);
            expect(await events.moveNext(), isFalse);
            return;
          }
        }
        fail('Missing session termination');
      })().timeout(const Duration(seconds: 30));
    } finally {
      await events.cancel();
    }
  });
  scenario('SO07 cancellation stops delivery', () async {
    final id = await pair();
    final first = Completer<void>();
    var count = 0;
    final StreamSubscription<ContactResult<List<Contact>>> sub = f.contacts
        .watchContacts()
        .listen((r) {
          count++;
          if (!first.isCompleted) {
            expect(r.isSuccess, isTrue);
            first.complete();
          }
        });
    try {
      await first.future.timeout(const Duration(seconds: 30));
    } finally {
      await sub.cancel();
    }
    final before = count;
    await add(id);
    final fresh = await f.contacts.watchContacts().first.timeout(
      const Duration(seconds: 30),
    );
    expect(fresh.data, hasLength(1));
    expect(count, before);
  });
  scenario('SO08 malformed contact safe failure', () async {
    await f.account();
    await f.register();
    await f.admin('PATCH', 'users/${f.uid}/contacts/malformed-test', {
      'sentryId': {'stringValue': 'invalid'},
    });
    final r = await f.contacts.getContacts();
    expect(r.errorCode, 'invalid-contact-data');
    expect(r.data, isNull);
    final observed = await f.contacts.watchContacts().first.timeout(
      const Duration(seconds: 30),
    );
    expect(observed.errorCode, 'invalid-contact-data');
    expect(observed.data, isNull);
  });
}
