part of '../editor_sync_controller.dart';

/// Settling what moved on both sides, and versions of the server's history.
extension EditorSyncChoices on EditorSyncController {
  /// A choice moves on from the last publish: its line no longer describes
  /// the workspace.
  void _forgetOutcome() {
    _outcome = null;
    _outcomeMessage = null;
    _refusal = null;
  }

  /// Keeps this tab's copy of [key]: it now starts from the server copy, so
  /// the next Publish overwrites the server.
  Future<void> keepMine(String key) async {
    final EditorSyncBinding binding = _binding;
    _forgetOutcome();
    if (editorSyncKeyKind(key) == 'image' && !_serverDocs.containsKey(key)) {
      final String path = editorSyncKeyId(key);
      final SyncImageRow? row = _serverImages[path];
      if (row == null) {
        binding.images.remove(path);
      } else {
        binding.images[path] = SyncBaseImage.fromRow(row, local: true);
      }
      binding.conflicts.remove(key);
      _touchBinding();
      _persist();
      _notify();
      return;
    }
    final SyncDocumentRow? row = _serverDocs[key];
    final WorkspaceDoc? doc = _docForKey(key);
    final SyncBaseDocument? base = binding.documents[key];
    if (row == null) {
      binding.documents.remove(key);
    } else if (doc == null) {
      // Deleted here: the deletion now starts from the server copy, so the
      // next Publish deletes it.
      if (base != null) {
        binding.documents[key] = base.copyWith(
          hash: row.hash,
          revision: row.revision,
          name: row.name,
          size: row.size,
        );
      }
    } else {
      binding.documents[key] = _baseFor(row, null, key: key, docId: doc.id);
      final int? revision = row.revision;
      if (revision != null) {
        final String json = editorSyncWithRevision(
          row.kind,
          doc.json,
          revision,
        );
        if (json != doc.json) {
          store.flushAutosave(notify: false);
          _workspace.updateDocuments(<WorkspaceDocumentUpdate>[
            WorkspaceDocumentUpdate(documentId: doc.id, json: json),
          ]);
          if (_workspace.activeId == doc.id) {
            store.openDocument(doc.id, refresh: true);
          }
        }
      }
    }
    binding.conflicts.remove(key);
    _touchBinding();
    _persist();
    _notify();
  }

  /// Takes the server copy of [key] and drops this tab's version.
  /// Null when the server's copy is in the workspace, else why not. What it
  /// replaced can be brought back with [undoServerCopy].
  Future<String?> useServer(String key) async {
    // Without the list a document looks like one the server deleted.
    if (!_catalogLoaded) return huiText('Not connected');
    final EditorSyncBinding binding = _binding;
    _forgetOutcome();
    final WorkspaceDoc? mine = _docForKey(key);
    final String path = editorSyncKeyId(key);
    final _ReplacedCopy replaced = _ReplacedCopy(
      document: mine == null
          ? null
          : WorkspaceDoc.fromJson(<String, Object?>{...mine.toJson()}),
      image: editorSyncKeyKind(key) == 'image' ? images.byPath(path) : null,
      base: binding.documents[key],
      imageBase: binding.images[path],
      conflict: binding.conflicts[key],
    );
    String? failure;
    ({List<String> missing, List<String> failed})? unread;
    try {
      if (editorSyncKeyKind(key) == 'image' && !_serverDocs.containsKey(key)) {
        final String path = editorSyncKeyId(key);
        final SyncImageRow? row = _serverImages[path];
        if (row == null) {
          images.remove(path);
          binding.images.remove(path);
        } else {
          binding.images[path] = SyncBaseImage.fromRow(row);
        }
        binding.conflicts.remove(key);
        _touchBinding();
        _persist();
        unawaited(_fetchImages());
        _replaced[key] = replaced;
        _notify();
        return null;
      }
      await _locked(() async {
        final SyncDocumentRow? row = _serverDocs[key];
        final WorkspaceDoc? doc = _docForKey(key);
        if (row == null) {
          if (doc != null) {
            await _applyWrites(const <SyncDocWrite>[], <String>{doc.id});
          }
          binding.documents.remove(key);
        } else {
          final ({
            List<SyncDocumentBody> bodies,
            List<String> missing,
            List<String> failed,
          })
          read = await _api.readDocuments(<String>[key]);
          final SyncDocumentBody? body = read.bodies.firstOrNull;
          if (body == null) {
            unread = (missing: read.missing, failed: read.failed);
            return;
          }
          final Map<String, String> landed = await _applyWrites(<SyncDocWrite>[
            SyncDocWrite(
              key: key,
              json: body.json,
              title: doc?.title ?? _titleFor(key),
              docId: doc?.id,
            ),
          ], const <String>{});
          final String? docId = landed[key];
          binding.documents[key] = _baseFor(row, body, key: key, docId: docId);
          final WorkspaceDoc? written = docId == null
              ? null
              : _workspace.byId(docId);
          if (written != null) _memo.seed(written, key, body.hash);
          replaced.landed = written?.json;
        }
        binding.conflicts.remove(key);
        _replaced[key] = replaced;
        _touchBinding();
        _persist();
      });
      if (unread case (:final missing, :final failed)) {
        failure = missing.contains(key)
            ? huiText('That is no longer on the server.')
            : huiText('The server refused the request.');
        await _unread(missing, failed);
      }
    } on EditorSyncFailure catch (error) {
      failure = error.message;
      _failed(error);
    }
    _notify();
    return failure;
  }

  /// Whether the server's copy of [key] is still as it came with [useServer].
  /// Afterwards [undoServerCopy] would take what was written since.
  bool canUndoServerCopy(String key) {
    final _ReplacedCopy? replaced = _replaced[key];
    if (replaced == null || !_workspace.canWrite) return false;
    if (editorSyncKeyKind(key) == 'image') {
      final String path = editorSyncKeyId(key);
      final StoredImage? image = images.byPath(path);
      final SyncBaseImage? base = _binding.images[path];
      return image == null ||
          base == null ||
          !base.local ||
          _memo.imageHash(image) == base.hash;
    }
    final WorkspaceDoc? now = _docForKey(key);
    return now?.json == replaced.landed &&
        !(now != null && now.id == _workspace.activeId && store.canUndo);
  }

  /// Puts back what [useServer] replaced, still waiting for its choice.
  bool undoServerCopy(String key) {
    if (!canUndoServerCopy(key)) return false;
    final _ReplacedCopy replaced = _replaced.remove(key)!;
    final EditorSyncBinding binding = _binding;
    final StoredImage? image = replaced.image;
    if (image != null) images.upsertAll(<StoredImage>[image]);
    final SyncBaseImage? imageBase = replaced.imageBase;
    if (imageBase != null) binding.images[imageBase.path] = imageBase;
    final WorkspaceDoc? before = replaced.document;
    final WorkspaceDoc? now = _docForKey(key);
    if (before != null) {
      if (_workspace.byId(before.id) == null) {
        _workspace.restoreDocument(before);
      } else {
        store.flushAutosave(notify: false);
        _workspace.updateDocuments(<WorkspaceDocumentUpdate>[
          WorkspaceDocumentUpdate(documentId: before.id, json: before.json),
        ]);
      }
      if (_workspace.activeId == before.id) {
        store.openDocument(before.id, refresh: true);
      }
    } else if (now != null && image == null) {
      store.deleteDocument(now.id);
    }
    final SyncBaseDocument? base = replaced.base;
    if (base != null) binding.documents[key] = base;
    final String? conflict = replaced.conflict;
    if (conflict != null) binding.conflicts[key] = conflict;
    _touchBinding();
    _persist();
    _changeStamp = -1;
    _notify();
    return true;
  }

  WorkspaceDoc? _docForKey(String key) {
    final String? docId = _binding.documents[key]?.docId;
    final WorkspaceDoc? bound = _workspace.byId(docId);
    if (bound != null && _memo.of(bound).key == key) return bound;
    for (final WorkspaceDoc doc in _workspace.docs) {
      if (_memo.of(doc).key == key) return doc;
    }
    return null;
  }

  /// Opens the workspace document a server finding or change names.
  bool openDocument(String kind, String id) {
    final WorkspaceDoc? doc = _docForKey(editorSyncKey(kind, id));
    if (doc == null) return false;
    store.openDocument(doc.id);
    return true;
  }

  Future<String?> historyVersion(SyncHistoryVersion version) => _api
      .history(version.kind, version.id, version.version)
      .catchError((Object error) {
        if (error is EditorSyncFailure) _failed(error);
        throw error;
      });

  /// Restores a stored version into the open document as one undoable edit.
  /// Returns why it could not, or null.
  String? restoreHistoryVersion(SyncHistoryVersion version, String json) {
    if (store.menuId != version.id) {
      return huiText(
        'Open that document before restoring one of its versions.',
      );
    }
    return store.writeAuthored(
      'restore version',
      jsonDecode(json) as Map<String, Object?>,
      step: true,
    );
  }
}
