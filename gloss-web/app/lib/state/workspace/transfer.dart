part of '../workspace.dart';

/// The whole workspace as one JSON value, for a bundle and its import.
extension WorkspaceTransfer on Workspace {
  Map<String, dynamic> exportPortableState() => _snapshot().toJson();

  WorkspacePortableStateCheck inspectPortableState(Object? raw) {
    try {
      final _DecodedWorkspace decoded = _decodeV2(jsonEncode(raw));
      return WorkspacePortableStateCheck._messages(
        isValid: true,
        documentCount: decoded.state.docs.length,
        folderCount: decoded.state.folders.length,
        warning: decoded.warning,
      );
    } on _FutureWorkspaceVersion catch (error) {
      return WorkspacePortableStateCheck(
        isValid: false,
        documentCount: 0,
        folderCount: 0,
        error: error.message,
      );
    } catch (_) {
      return WorkspacePortableStateCheck(
        isValid: false,
        documentCount: 0,
        folderCount: 0,
        error: 'The workspace state is unreadable.',
      );
    }
  }

  /// The folders and documents of [raw], a state that was exported. Null when
  /// it cannot be read.
  ({List<WorkspaceFolder> folders, List<WorkspaceDoc> documents})?
  portableContent(Object? raw) {
    try {
      final _DecodedWorkspace decoded = _decodeV2(jsonEncode(raw));
      return (folders: decoded.state.folders, documents: decoded.state.docs);
    } catch (_) {
      return null;
    }
  }

  Future<bool> replacePortableState(Object? raw) async {
    if (_requiresReload) {
      _lastError = _workspaceText(
        'This workspace changed in another browser tab. Export this tab '
        'before reloading to choose which version to keep.',
      );
      notifyListeners();
      return false;
    }
    final _DecodedWorkspace decoded;
    try {
      decoded = _decodeV2(jsonEncode(raw));
    } catch (_) {
      _lastError = _workspaceText('The workspace state is unreadable.');
      notifyListeners();
      return false;
    }
    final Future<void>? pending = _writeTail;
    if (pending != null) await pending;
    final int storedRevision = ++_issuedRevision;
    final String payload = _payload(decoded.state, storedRevision);
    final int revision = _saveRevision + 1;
    final bool stored;
    try {
      final WorkspaceRepository source = repository;
      stored = _loadProtected && source is RecoverableWorkspaceRepository
          ? await (source as RecoverableWorkspaceRepository).restore(
              key,
              payload,
            )
          : await source.write(key, payload);
    } catch (_) {
      _syncRepositoryConflict();
      _lastError = _repositoryFailure();
      _lastError ??= _workspaceText(
        'The imported workspace could not be saved.',
      );
      _quotaExceeded = !_requiresReload;
      notifyListeners();
      return false;
    }
    if (!stored) {
      _syncRepositoryConflict();
      _lastError = _repositoryFailure();
      _lastError ??= _workspaceText(
        'The imported workspace could not be saved.',
      );
      _quotaExceeded = !_requiresReload;
      notifyListeners();
      return false;
    }
    _saveRevision = revision;
    _persistedRevision = revision;
    _loadProtected = false;
    _requiresReload = false;
    _matchStored(decoded.state, storedRevision);
    _applyState(decoded.state, warning: decoded.warning);
    return true;
  }
}
