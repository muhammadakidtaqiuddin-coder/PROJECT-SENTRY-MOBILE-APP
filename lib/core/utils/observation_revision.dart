/// Rejects superseded asynchronous observation results.
class ObservationRevision {
  int _revision = 0;
  bool _closed = false;

  int advance() => ++_revision;

  bool accepts(int revision) => !_closed && revision == _revision;

  void close() {
    _closed = true;
  }
}
