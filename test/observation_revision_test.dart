import 'package:flutter_test/flutter_test.dart';
import 'package:project_sentry_mobile_app/core/utils/observation_revision.dart';

void main() {
  test('latest observation is accepted', () {
    final revision = ObservationRevision();
    expect(revision.accepts(revision.advance()), isTrue);
  });

  test('new observation invalidates previous result', () {
    final revision = ObservationRevision();
    final old = revision.advance();
    final latest = revision.advance();
    expect(revision.accepts(old), isFalse);
    expect(revision.accepts(latest), isTrue);
  });

  test('closing rejects pending and future results', () {
    final revision = ObservationRevision();
    final pending = revision.advance();
    revision.close();
    expect(revision.accepts(pending), isFalse);
    expect(revision.accepts(revision.advance()), isFalse);
  });
}
