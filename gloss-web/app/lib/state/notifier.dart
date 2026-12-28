/// Something that tells when it changed.
abstract interface class Listenable {
  void addListener(void Function() listener);
  void removeListener(void Function() listener);
}

/// Tells its listeners in the order they came. One that leaves during a round
/// is not told any more; one that comes during a round waits for the next.
mixin class ChangeNotifier implements Listenable {
  final List<_Entry> _entries = <_Entry>[];
  bool _disposed = false;

  @override
  void addListener(void Function() listener) {
    assert(!_disposed, '$runtimeType was disposed');
    _entries.add(_Entry(listener));
  }

  @override
  void removeListener(void Function() listener) {
    final int at = _entries.indexWhere(
      (_Entry entry) => entry.listener == listener,
    );
    if (at >= 0) _entries.removeAt(at).gone = true;
  }

  void notifyListeners() {
    assert(!_disposed, '$runtimeType was disposed');
    for (final _Entry entry in _entries.toList(growable: false)) {
      if (!entry.gone) entry.listener();
    }
  }

  void dispose() {
    _disposed = true;
    for (final _Entry entry in _entries) {
      entry.gone = true;
    }
    _entries.clear();
  }
}

final class _Entry {
  final void Function() listener;
  bool gone = false;

  _Entry(this.listener);
}

/// Several as one, for what is drawn from all of them.
final class Together implements Listenable {
  const Together(this.sources);

  final List<Listenable> sources;

  @override
  void addListener(void Function() listener) {
    for (final Listenable source in sources) {
      source.addListener(listener);
    }
  }

  @override
  void removeListener(void Function() listener) {
    for (final Listenable source in sources) {
      source.removeListener(listener);
    }
  }
}
