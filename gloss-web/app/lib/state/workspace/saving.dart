part of '../workspace.dart';

extension _WorkspaceSaving on Workspace {
  /// The whole workspace as one record, encoded now.
  FutureOr<bool> Function() _wholeWrite() {
    final int stored = ++_issuedRevision;
    final String payload = _payload(_snapshot(), stored);
    return () => _afterWrite(repository.write(key, payload), stored);
  }

  String _payload(_WorkspaceState state, int stored) =>
      jsonEncode(<String, dynamic>{...state.toJson(), 'revision': stored});

  FutureOr<bool> _afterWrite(
    FutureOr<bool> result,
    int stored, [
    void Function()? landed,
  ]) {
    void take(bool ok) {
      if (!ok) return;
      if (stored > _storedRevision) _storedRevision = stored;
      landed?.call();
    }

    if (result is bool) {
      take(result);
      return result;
    }
    return result.then((bool ok) {
      take(ok);
      return ok;
    });
  }

  /// Writes what changed since the layered store last matched this tab: the
  /// changed documents, the layout when it moved, and the header. Without a
  /// known match, or when the store refuses the changes, the whole workspace
  /// goes instead.
  Future<bool> _writeChanges(IncrementalWorkspaceRepository source) async {
    final _StoredLayout? stored = _stored;
    if (stored != null) {
      final int next = _issuedRevision + 1;
      final (WorkspaceDelta? delta, _StoredLayout now) = _StoredLayout.changes(
        stored,
        this,
        next,
      );
      if (delta == null) return true;
      _issuedRevision = next;
      final bool ok = await _afterWrite(
        source.writeDelta(key, delta),
        next,
        () => _stored = now,
      );
      if (ok || _repositoryNeedsReload) return ok;
      _stored = null;
    }
    final int next = ++_issuedRevision;
    final _StoredLayout now = _StoredLayout.of(this);
    return _afterWrite(
      repository.write(key, _payload(_snapshot(), next)),
      next,
      () => _stored = now,
    );
  }

  bool get _repositoryNeedsReload {
    final WorkspaceRepository source = repository;
    return source is ObservableWorkspaceRepository &&
        (source as ObservableWorkspaceRepository).requiresReload;
  }

  /// Storage now holds [state] at [revision]: a layered store's next save
  /// writes only what differs from it.
  void _matchStored(
    _WorkspaceState state,
    int revision, {
    bool layered = true,
  }) {
    _storedRevision = revision;
    if (revision > _issuedRevision) _issuedRevision = revision;
    _stored = layered && repository is IncrementalWorkspaceRepository
        ? _StoredLayout.ofState(state)
        : null;
  }

  _WorkspaceState _snapshot() => _WorkspaceState(
    workspaceId: _workspaceId,
    folders: _folders,
    docs: _docs,
    activeId: _activeId,
  );

  int _stamp() {
    final int now = DateTime.now().millisecondsSinceEpoch;
    _lastStamp = now > _lastStamp ? now : _lastStamp + 1;
    return _lastStamp;
  }

  String _newUniqueId(Set<String> used) {
    for (int attempt = 0; attempt < 1000; attempt++) {
      final String candidate = _idFactory();
      if (isWorkspaceUuid(candidate) && !used.contains(candidate)) {
        return candidate;
      }
    }
    throw StateError(
      huiText('The workspace id factory did not produce a unique UUID.'),
    );
  }

  bool _isDescendant(String? candidateId, String ancestorId) {
    String? cursor = candidateId;
    final Set<String> seen = <String>{};
    while (cursor != null && seen.add(cursor)) {
      if (cursor == ancestorId) return true;
      cursor = folderById(cursor)?.parentId;
    }
    return false;
  }

  void _requireReady() {
    if (!_isReady) {
      throw StateError(
        huiText('The workspace repository has not finished loading.'),
      );
    }
  }

  void _requireWritable() {
    if (_loadProtected || _requiresReload) {
      throw StateError(
        _requiresReload
            ? huiText(
                'This workspace changed in another browser tab. Export this tab before reloading.',
              )
            : huiText(
                'The saved workspace is protected from overwrite. Export or import a workspace before creating documents.',
              ),
      );
    }
  }
}
