import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_sentry_mobile_app/services/contact_service.dart';
import 'package:project_sentry_mobile_app/services/user_profile_service.dart';
import 'package:project_sentry_mobile_app/core/utils/sentry_id_generator.dart';

/// Shared Firebase emulator integration test fixture.
///
/// Uses explicit loopback endpoints compatible with
/// physical Android devices connected through ADB reverse.
class EmulatorFixture {
  final auth = FirebaseAuth.instance;

  final db = FirebaseFirestore.instance;

  static const password = 'DemoTestOnly123!';

  static int _sequence = 0;

  // ==========================================
  // FIREBASE EMULATOR INITIALIZATION
  // ==========================================

  static Future<void> initialize() async {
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

    // Preserve the loopback address for ADB reverse.
    // Do not remap the host to the Android emulator alias.
    await FirebaseAuth.instance.useAuthEmulator(
      '127.0.0.1',
      9099,
      automaticHostMapping: false,
    );

    FirebaseFirestore.instance.useFirestoreEmulator(
      '127.0.0.1',
      8080,
      automaticHostMapping: false,
    );

    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: false,
    );
  }

  // ==========================================
  // SERVICE ACCESS
  // ==========================================

  FirebaseUserProfileService profiles({String Function()? generator}) =>
      FirebaseUserProfileService(
        auth: auth,
        firestore: db,
        idGenerator: generator,
      );

  FirebaseContactService get contacts =>
      FirebaseContactService(auth: auth, firestore: db);

  String get uid => auth.currentUser!.uid;

  // ==========================================
  // FIRESTORE REFERENCES
  // ==========================================

  DocumentReference<Map<String, dynamic>> user(String uid) =>
      db.collection('users').doc(uid);

  DocumentReference<Map<String, dynamic>> directory(String id) =>
      db.collection('userDirectory').doc(id);

  Future<Map<String, dynamic>> read(
    DocumentReference<Map<String, dynamic>> ref,
  ) async => (await ref.get(const GetOptions(source: Source.server))).data()!;

  // ==========================================
  // SYNTHETIC ACCOUNT MANAGEMENT
  // ==========================================

  Future<String> account() async {
    await auth.signOut();

    final email =
        'expanded${DateTime.now().microsecondsSinceEpoch}${_sequence++}@example.test';

    await auth.createUserWithEmailAndPassword(email: email, password: password);

    return email;
  }

  Future<void> login(String email) async {
    await auth.signOut();

    await auth.signInWithEmailAndPassword(email: email, password: password);
  }

  Future<String> register({String name = 'Test User'}) async {
    final result = await profiles().createProfile(displayName: name);

    expect(result.isSuccess, isTrue, reason: result.message);

    return result.profile!.sentryId!;
  }

  // ==========================================
  // LEGACY PROFILE FIXTURE
  // ==========================================

  Future<void> legacy() => user(uid).set({
    'displayName': 'Legacy User',
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  // ==========================================
  // IDENTITY ALLOCATION FIXTURE
  // ==========================================

  Future<String> unusedId() async {
    for (var i = 0; i < 10; i++) {
      final id = SentryIdGenerator.generate();

      final snapshot = await directory(id)
          .get(const GetOptions(source: Source.server));

      if (!snapshot.exists) {
        return id;
      }
    }

    throw StateError('Unable to allocate test candidate');
  }

  // ==========================================
  // EMULATOR-ONLY ADMINISTRATIVE FIXTURE
  // ==========================================

  // Emulator-only privileged corruption fixture.
  // Never changes security rules.
  Future<void> admin(
    String method,
    String path, [
    Map<String, dynamic>? fields,
  ]) async {
    final client = HttpClient();

    try {
      final uri = Uri.parse(
        'http://127.0.0.1:8080/v1/projects/demo-project-sentry/databases/(default)/documents/$path',
      );

      final request = await client.openUrl(method, uri);

      request.headers.set('Authorization', 'Bearer owner');

      if (fields != null) {
        request.headers.contentType = ContentType.json;

        request.write(jsonEncode({'fields': fields}));
      }

      final response = await request.close();

      final body = await response.transform(utf8.decoder).join();

      expect(response.statusCode, inInclusiveRange(200, 299), reason: body);
    } finally {
      client.close(force: true);
    }
  }
}
