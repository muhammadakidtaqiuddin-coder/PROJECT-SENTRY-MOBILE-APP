import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:project_sentry_mobile_app/services/user_profile_service.dart';
import 'package:project_sentry_mobile_app/services/contact_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Demo emulator identity and contact lifecycle', (tester) async {
    // Initialise the DEFAULT Firebase application.
    final app = await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'demo-key',
        appId: '1:123456789:android:abcdef123456',
        messagingSenderId: '123456789',
        projectId: 'demo-project-sentry',
      ),
    );

    // Prevent accidental execution against a live project.
    expect(app.name, '[DEFAULT]');
    expect(app.options.projectId, 'demo-project-sentry');

    final auth = FirebaseAuth.instance;
    final db = FirebaseFirestore.instance;

    // Preserve loopback addressing for physical Android
    // devices connected through ADB reverse forwarding.
    await auth.useAuthEmulator('127.0.0.1', 9099, automaticHostMapping: false);

    db.useFirestoreEmulator('127.0.0.1', 8080, automaticHostMapping: false);

    db.settings = const Settings(persistenceEnabled: false);

    final profiles = FirebaseUserProfileService(auth: auth, firestore: db);

    final contacts = FirebaseContactService(auth: auth, firestore: db);

    final stamp = DateTime.now().microsecondsSinceEpoch;

    const password = 'DemoTestOnly123!';

    final a = 'a$stamp@example.test';
    final b = 'b$stamp@example.test';

    try {
      await auth.signOut();

      // 01: Create first authenticated account.
      await auth.createUserWithEmailAndPassword(email: a, password: password);

      // 02: Allocate SENTRY identity.
      final first = await profiles.createProfile(displayName: 'Test Alpha');

      expect(first.isSuccess, isTrue, reason: first.message);

      expect(first.profile!.hasSentryId, isTrue);

      final id = first.profile!.sentryId!;

      // 03: Update profile and directory.
      final updated = await profiles.updateProfile(
        displayName: 'Alpha Updated',
      );

      expect(updated.isSuccess, isTrue, reason: updated.message);

      expect(updated.profile!.sentryId, id);

      await auth.signOut();

      // 04: Create second authenticated account.
      await auth.createUserWithEmailAndPassword(email: b, password: password);

      final uid = auth.currentUser!.uid;

      // 05: Seed a legacy profile.
      await db.collection('users').doc(uid).set({
        'displayName': 'Test Beta',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // 06: Verify automatic identity migration.
      final migrated = await profiles.getProfile();

      expect(migrated.isSuccess, isTrue, reason: migrated.message);

      expect(migrated.profile!.hasSentryId, isTrue);

      // 07: Verify identity remains stable.
      expect(
        (await profiles.getProfile()).profile!.sentryId,
        migrated.profile!.sentryId,
      );

      // 08: Discover contact using normalised ID.
      final discovered = await contacts.discoverUser(
        sentryId: id.toLowerCase(),
      );

      expect(discovered.isSuccess, isTrue, reason: discovered.message);

      expect(discovered.data?.displayName, 'Alpha Updated');

      // 09: Add contact.
      final added = await contacts.addContact(sentryId: id);

      expect(added.isSuccess, isTrue, reason: added.message);

      // 10: Reject duplicate contact.
      expect(
        (await contacts.addContact(sentryId: id)).errorCode,
        'already-exists',
      );

      // 11: Retrieve contact list.
      final listed = await contacts.getContacts();

      expect(listed.isSuccess, isTrue, reason: listed.message);

      expect(listed.data, hasLength(1));

      // 12: Remove contact.
      final removed = await contacts.removeContact(
        contactUid: added.data!.contactUid,
      );

      expect(removed.isSuccess, isTrue, reason: removed.message);

      // 13: Verify empty contact list.
      final remaining = await contacts.getContacts();

      expect(remaining.isSuccess, isTrue);
      expect(remaining.data, isEmpty);

      // 14: Reject unauthenticated access.
      await auth.signOut();

      expect((await contacts.getContacts()).errorCode, 'unauthenticated');
    } finally {
      await auth.signOut();
    }
  });
}
