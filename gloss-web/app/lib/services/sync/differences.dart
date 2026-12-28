part of '../editor_sync_controller.dart';

/// What is not the same here and on the server.
extension SyncDifferences on EditorSyncController {
  /// Whether this pairing may publish [key] (its kind's scope and the
  /// token's folders).
  bool _creatable(String key) {
    final ServerToken? held = token;
    if (held == null) return false;
    final String kind = editorSyncKeyKind(key);
    final String? scope = _meta?.scopeOf(kind);
    if (scope != null && !held.has(scope)) return false;
    final List<String>? folders = held.folders;
    if (folders == null) return true;
    final String id = editorSyncKeyId(key);
    final int slash = id.lastIndexOf('/');
    if (slash < 0) return false;
    final String folder = id.substring(0, slash);
    return folders.any(
      (String allowed) => folder == allowed || folder.startsWith('$allowed/'),
    );
  }

  SyncDocState? _stateFor(WorkspaceDoc doc, SyncDocIdentity identity) {
    final String? key = identity.key;
    if (key == null || _landing.contains(key)) return null;
    final String? boundKey = _baseKeyByDocId[doc.id];
    final SyncBaseDocument? base = boundKey == null
        ? null
        : _binding.documents[boundKey];
    if (base != null && boundKey == key) {
      if (!base.loaded) return null;
      final bool edited = identity.hash != base.hash;
      final bool moved = _serverMoved(key, base);
      // A key the last publish could not apply needs a choice before the
      // event that moves its row arrives.
      final bool refused = _refused(key);
      if (edited && (moved || refused)) {
        return refused ? SyncDocState.conflict : SyncDocState.changedOnServer;
      }
      if (edited) return SyncDocState.changedHere;
      return null;
    }
    if (!_creatable(key)) return null;
    if (_refused(key)) return SyncDocState.conflict;
    if (_serverDocs.containsKey(key)) return SyncDocState.changedOnServer;
    return SyncDocState.added;
  }

  /// The server state of one workspace document, for its library badge.
  /// Null when it matches the server.
  SyncDocState? stateOf(String documentId) {
    if (firstListing) return null;
    final WorkspaceDoc? doc = _workspace.byId(documentId);
    if (doc == null) return null;
    final SyncDocIdentity? identity = _memo.peek(doc);
    if (identity == null) {
      _warmLater();
      return null;
    }
    return _stateFor(doc, identity);
  }

  /// With [compute] false, documents and images not hashed yet are skipped
  /// (one [_unknown] row stands for them) and hashed in the background.
  List<SyncChange> _changes({required bool compute}) {
    // Before the server's first list nothing can be compared with it: a
    // fresh workspace's sample document is not a change to publish. A later
    // visit compares with what the server had last, also while it is away.
    if (firstListing) return const <SyncChange>[];
    final EditorSyncBinding binding = _binding;
    final List<SyncChange> result = <SyncChange>[];
    final Set<String> present = <String>{};
    bool unknown = false;
    for (final WorkspaceDoc doc in _workspace.docs) {
      final String? boundKey = _baseKeyByDocId[doc.id];
      final SyncBaseDocument? bound = boundKey == null
          ? null
          : binding.documents[boundKey];
      if (bound != null && !bound.loaded) {
        present.add(bound.key);
        continue;
      }
      final SyncDocIdentity? known = compute ? _memo.of(doc) : _memo.peek(doc);
      if (known == null) {
        unknown = true;
        if (boundKey != null) present.add(boundKey);
        continue;
      }
      final String? key = known.key;
      if (key == null) continue;
      if (boundKey == key) present.add(key);
      final SyncDocState? state = _stateFor(doc, known);
      if (state == null) continue;
      result.add(
        SyncChange(
          key: key,
          kind: editorSyncKeyKind(key),
          id: editorSyncKeyId(key),
          name: doc.title,
          state: state,
          docId: doc.id,
        ),
      );
    }
    for (final SyncBaseDocument base in binding.documents.values) {
      if (!base.editable ||
          present.contains(base.key) ||
          _landing.contains(base.key)) {
        continue;
      }
      result.add(
        SyncChange(
          key: base.key,
          kind: base.kind,
          id: base.id,
          name: base.name,
          state: _refused(base.key)
              ? SyncDocState.conflict
              : _serverMoved(base.key, base)
              ? SyncDocState.changedOnServer
              : SyncDocState.deleted,
        ),
      );
    }
    for (final SyncChange image in _imageChanges(binding, compute: compute)) {
      if (image.key.isEmpty) {
        unknown = true;
      } else {
        result.add(image);
      }
    }
    if (unknown) {
      result.add(EditorSyncController._unknown);
      _warmLater();
    }
    return result;
  }

  Iterable<SyncChange> _imageChanges(
    EditorSyncBinding binding, {
    required bool compute,
  }) sync* {
    final bool mayUpload = token?.has('publish:images') ?? false;
    for (final StoredImage image in List<StoredImage>.of(images.images)) {
      final SyncBaseImage? base = binding.images[image.path];
      if (base == null && !mayUpload) continue;
      final String? hash = compute
          ? _memo.imageHash(image)
          : _memo.peekImageHash(image);
      if (hash == null) {
        yield EditorSyncController._unknown;
        continue;
      }
      final String key = editorSyncImageKey(image.path);
      SyncDocState? state;
      if (base == null) {
        state = _serverImages.containsKey(image.path)
            ? SyncDocState.changedOnServer
            : SyncDocState.added;
      } else if (!base.local) {
        continue;
      } else if (hash != base.hash) {
        final SyncImageRow? row = _serverImages[image.path];
        state = _catalogLoaded && (row == null || row.hash != base.hash)
            ? (binding.conflicts.containsKey(key)
                  ? SyncDocState.conflict
                  : SyncDocState.changedOnServer)
            : SyncDocState.changedHere;
      }
      if (state == null) continue;
      yield SyncChange(
        key: key,
        kind: 'image',
        id: image.path,
        name: image.path,
        state: state,
        image: true,
      );
    }
    for (final SyncBaseImage base in binding.images.values) {
      if (!base.local || images.contains(base.path)) continue;
      yield SyncChange(
        key: editorSyncImageKey(base.path),
        kind: 'image',
        id: base.path,
        name: base.path,
        state: SyncDocState.deleted,
        image: true,
      );
    }
  }
}
