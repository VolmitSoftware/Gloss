import 'dart:async';

import 'package:gloss_editor/services/tab_lock.dart';
import 'package:gloss_editor/state/workspace_repository.dart';

/// The storage that the tabs of one browser share. Like the one of the page it
/// refuses a write over what the writer has not read, and tells the others.
final class SharedStore {
  final Map<String, (int, String)> _records = <String, (int, String)>{};

  /// How many writes landed.
  int writes = 0;

  /// What is listening. A closed workspace leaves none behind.
  final Set<SharedStoreRepository> open = <SharedStoreRepository>{};

  SharedStoreRepository openWorkspaces() {
    final SharedStoreRepository made = SharedStoreRepository._(this);
    open.add(made);
    return made;
  }
}

final class SharedStoreRepository
    implements
        WorkspaceRepository,
        ObservableWorkspaceRepository,
        WorkspaceMaintenanceRepository {
  SharedStoreRepository._(this._store);

  final SharedStore _store;
  final Map<String, int> _known = <String, int>{};
  WorkspaceRepositoryNoticeListener? _listener;

  @override
  bool requiresReload = false;

  @override
  void setNoticeListener(WorkspaceRepositoryNoticeListener listener) =>
      _listener = listener;

  @override
  void close() => _store.open.remove(this);

  @override
  Future<String?> read(String key) async {
    final (int, String)? record = _store._records[key];
    _known[key] = record?.$1 ?? 0;
    return record?.$2;
  }

  @override
  Future<bool> write(String key, String value) async {
    if (requiresReload) return false;
    final int stored = _store._records[key]?.$1 ?? 0;
    if (stored != (_known[key] ?? 0)) {
      requiresReload = true;
      return false;
    }
    _store._records[key] = (stored + 1, value);
    _store.writes++;
    _known[key] = stored + 1;
    _tellOthers(
      WorkspaceRepositoryNotice(
        kind: WorkspaceRepositoryNoticeKind.changed,
        key: key,
        revision: stored + 1,
      ),
    );
    return true;
  }

  @override
  Future<bool> clear() async {
    _store._records.clear();
    _known.clear();
    requiresReload = false;
    _tellOthers(
      const WorkspaceRepositoryNotice(
        kind: WorkspaceRepositoryNoticeKind.cleared,
        key: '',
      ),
    );
    return true;
  }

  void _tellOthers(WorkspaceRepositoryNotice notice) {
    for (final SharedStoreRepository other in _store.open.toList()) {
      if (identical(other, this)) continue;
      final int? known = other._known[notice.key];
      if (notice.kind == WorkspaceRepositoryNoticeKind.changed &&
          (known == null || known >= notice.revision!)) {
        continue;
      }
      other.requiresReload = true;
      other._listener?.call(notice);
    }
  }
}

/// The locks that the tabs of one browser share. The answer comes a moment
/// later, as the one of the page does.
final class SharedLocks {
  final Map<String, _LockOfTab> _holders = <String, _LockOfTab>{};
  final Map<String, List<_LockOfTab>> _lines = <String, List<_LockOfTab>>{};

  TabLock tab() => _LockOfTab(this);
}

final class _LockOfTab implements TabLock {
  _LockOfTab(this._shared);

  final SharedLocks _shared;
  final Map<String, TabLockEvents> _events = <String, TabLockEvents>{};

  List<_LockOfTab> _line(String name) =>
      _shared._lines.putIfAbsent(name, () => <_LockOfTab>[]);

  @override
  void hold(String name, TabLockEvents events) {
    release(name);
    _events[name] = events;
    scheduleMicrotask(() {
      if (_shared._holders[name] == null) {
        _shared._holders[name] = this;
        events.onHeld();
      } else {
        _line(name).add(this);
        events.onWaiting();
      }
    });
  }

  @override
  void takeOver(String name) {
    final _LockOfTab? holder = _shared._holders[name];
    if (identical(holder, this)) return;
    _line(name).remove(this);
    _shared._holders[name] = this;
    if (holder != null) {
      _line(name).add(holder);
      unawaited(holder._events[name]?.onLost());
    }
    _events[name]?.onHeld();
  }

  @override
  void release(String name) {
    _events.remove(name);
    _line(name).remove(this);
    if (!identical(_shared._holders[name], this)) return;
    _shared._holders.remove(name);
    final _LockOfTab? next = _line(name).firstOrNull;
    if (next == null) return;
    _line(name).remove(next);
    _shared._holders[name] = next;
    next._events[name]?.onHeld();
  }
}
