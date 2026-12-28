part of '../workspace.dart';

/// Reads what the browser kept, from this format and the ones before.
extension _WorkspaceLoading on Workspace {
  Future<void> _load() {
    _isReady = false;
    _lastError = null;
    _stored = null;
    _storedRevision = 0;
    final FutureOr<String?> result;
    try {
      result = repository.read(key);
    } on WorkspaceRepositoryCorruption {
      return _loadBackup(
        fallbackError: 'The saved IndexedDB workspace record was malformed and no valid recovery copy was found.',
      );
    } catch (_) {
      return _loadBackup(
        fallbackError: 'The saved workspace could not be read and no valid recovery copy was found.',
      );
    }
    if (result is String?) {
      return _loadV2(result);
    }
    return result.then(_loadV2).catchError((Object error) {
      if (error is WorkspaceRepositoryCorruption) {
        return _loadBackup(
          fallbackError: 'The saved IndexedDB workspace record was malformed and no valid recovery copy was found.',
        );
      }
      return _loadBackup(
        fallbackError: 'The saved workspace could not be read and no valid recovery copy was found.',
      );
    });
  }

  Future<void> _loadV2(String? raw) {
    if (raw != null && raw.isNotEmpty) {
      try {
        final _DecodedWorkspace decoded = _decodeV2(raw);
        _syncRepositoryConflict();
        final _WorkspaceMessage? warning = _mergeWarnings(
          decoded.warning,
          _repositoryFailure(),
        );
        // A repaired read left entries in storage that the workspace
        // dropped; the next save writes it whole.
        _matchStored(
          decoded.state,
          decoded.state.revision,
          layered: warning == null,
        );
        _applyState(decoded.state, warning: warning);
        return Future<void>.value();
      } on _FutureWorkspaceVersion catch (error) {
        _completeEmpty(_workspaceText(error.message), protectStoredData: true);
        return Future<void>.value();
      } catch (_) {
        return _loadBackup(
          fallbackError: 'The saved v2 workspace was unreadable and no valid backup was found.',
        );
      }
    }
    return _loadLegacy();
  }

  Future<void> _loadBackup({required String fallbackError}) async {
    final WorkspaceRepository source = repository;
    if (source is! RecoverableWorkspaceRepository) {
      await _loadLegacy(fallbackError: fallbackError);
      return;
    }
    final RecoverableWorkspaceRepository recoverable =
        source as RecoverableWorkspaceRepository;
    String? backup;
    try {
      backup = await recoverable.readBackup(key);
    } catch (_) {
      backup = null;
    }
    if (await _tryRecoveryCandidate(backup, recoverable)) return;

    final String? retained;
    try {
      retained = await recoverable.readRetainedCopy(key);
    } catch (_) {
      await _loadLegacy(fallbackError: fallbackError);
      return;
    }
    if (await _tryRecoveryCandidate(retained, recoverable)) return;
    await _loadLegacy(fallbackError: fallbackError);
  }

  Future<bool> _tryRecoveryCandidate(
    String? raw,
    RecoverableWorkspaceRepository recoverable,
  ) async {
    if (raw == null || raw.isEmpty) return false;
    final _DecodedWorkspace recovered;
    try {
      recovered = _decodeV2(raw);
    } on _FutureWorkspaceVersion catch (error) {
      _completeEmpty(_workspaceText(error.message), protectStoredData: true);
      return true;
    } catch (_) {
      return false;
    }
    final bool stored;
    try {
      stored = await recoverable.restore(key, raw);
    } catch (_) {
      _applyRecoveredBackup(recovered, false);
      return true;
    }
    _applyRecoveredBackup(recovered, stored);
    return true;
  }

  void _applyRecoveredBackup(_DecodedWorkspace recovered, bool stored) {
    if (!stored) _syncRepositoryConflict();
    if (stored) {
      _matchStored(recovered.state, recovered.state.revision, layered: false);
    }
    _applyState(
      recovered.state,
      warning: stored
          ? _workspaceText(
              'The latest workspace snapshot was unreadable, so the previous '
              'transaction was restored.',
            )
          : _workspaceText(
              'The previous workspace transaction was recovered in memory, but '
              'could not be restored to browser storage. Export it before '
              'closing this tab.',
            ),
      quotaExceeded: !stored,
      loadProtected: !stored,
    );
  }

  Future<void> _loadLegacy({String? fallbackError}) {
    // Only the browser workspace has a pre-v2 record to migrate.
    if (key != Workspace.storageKey) {
      _completeEmpty(
        fallbackError == null ? null : _workspaceText(fallbackError),
        protectStoredData: fallbackError != null,
      );
      return Future<void>.value();
    }
    final FutureOr<String?> result;
    try {
      result = repository.read(Workspace.legacyStorageKey);
    } catch (_) {
      _completeEmpty(
        _workspaceText(
          fallbackError ?? 'The saved workspace could not be read.',
        ),
        protectStoredData: true,
      );
      return Future<void>.value();
    }
    if (result is String?) {
      return _finishLegacy(result, fallbackError: fallbackError);
    }
    return result
        .then((String? raw) => _finishLegacy(raw, fallbackError: fallbackError))
        .catchError((Object _) {
          _completeEmpty(
            _workspaceText(
              fallbackError ?? 'The saved workspace could not be read.',
            ),
            protectStoredData: true,
          );
        });
  }

  Future<void> _finishLegacy(String? raw, {String? fallbackError}) {
    if (raw == null || raw.isEmpty) {
      if (fallbackError == null) {
        _completeEmpty(null);
      } else {
        _completeEmpty(_workspaceText(fallbackError), protectStoredData: true);
      }
      return Future<void>.value();
    }

    final _DecodedWorkspace migrated;
    try {
      migrated = _decodeLegacy(raw);
    } catch (_) {
      _completeEmpty(
        _workspaceText(
          fallbackError ?? 'The saved workspace was unreadable and was reset.',
        ),
        protectStoredData: true,
      );
      return Future<void>.value();
    }

    final String payload = jsonEncode(migrated.state.toJson());
    final FutureOr<bool> result;
    try {
      final WorkspaceRepository source = repository;
      result = fallbackError != null && source is RecoverableWorkspaceRepository
          ? (source as RecoverableWorkspaceRepository).restore(key, payload)
          : source.write(key, payload);
    } catch (_) {
      _applyState(
        migrated.state,
        warning: _workspaceText(
          'The legacy workspace was recovered in memory, but its v2 migration could not be saved.',
        ),
        quotaExceeded: true,
        loadProtected: true,
      );
      return Future<void>.value();
    }
    if (result is bool) {
      _finishMigration(migrated, result);
      return Future<void>.value();
    }
    return result
        .then((bool stored) => _finishMigration(migrated, stored))
        .catchError((Object _) => _finishMigration(migrated, false));
  }

  void _finishMigration(_DecodedWorkspace migrated, bool stored) {
    final _WorkspaceMessage? warning = stored
        ? migrated.warning
        : _workspaceText(
            'The legacy workspace was recovered in memory, but its v2 migration could not be saved.',
          );
    if (!stored) _syncRepositoryConflict();
    _applyState(
      migrated.state,
      warning: warning,
      quotaExceeded: !stored,
      loadProtected: !stored,
    );
  }

  _DecodedWorkspace _decodeV2(String raw) {
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map) throw const FormatException('Workspace is not a map');
    final Object? rawVersion = decoded['schemaVersion'];
    if (rawVersion is num && rawVersion.toInt() > Workspace.schemaVersion) {
      throw const _FutureWorkspaceVersion(
        'This workspace was written by a newer editor and was left untouched.',
      );
    }
    if (rawVersion is! num || rawVersion.toInt() != Workspace.schemaVersion) {
      throw const FormatException('Unknown workspace schema');
    }

    int repaired = 0;
    final Set<String> folderIds = <String>{};
    final List<WorkspaceFolder> folders = <WorkspaceFolder>[];
    final Object? rawFolders = decoded['folders'];
    if (rawFolders is List) {
      for (final Object? entry in rawFolders) {
        final WorkspaceFolder? folder = WorkspaceFolder.fromJson(entry);
        if (folder == null || !folderIds.add(folder.id)) {
          repaired++;
          continue;
        }
        folders.add(folder);
      }
    }

    final String? legacyUnfiledId = decoded['unfiledFolderId'] is String
        ? decoded['unfiledFolderId'] as String
        : null;
    if (legacyUnfiledId != null && folderIds.remove(legacyUnfiledId)) {
      folders.removeWhere(
        (WorkspaceFolder folder) => folder.id == legacyUnfiledId,
      );
      for (final WorkspaceFolder folder in folders) {
        if (folder.parentId == legacyUnfiledId) folder.parentId = null;
      }
    }
    repaired += _repairFolderTree(folders);

    final Set<String> documentIds = <String>{};
    final List<WorkspaceDoc> docs = <WorkspaceDoc>[];
    final Object? rawDocuments = decoded['documents'];
    if (rawDocuments is! List) {
      throw const FormatException('Workspace documents are missing.');
    }
    for (final Object? entry in rawDocuments) {
      final WorkspaceDoc? doc = WorkspaceDoc.fromJson(entry);
      if (doc == null || !documentIds.add(doc.id)) {
        repaired++;
        continue;
      }
      if (doc.folderId == legacyUnfiledId) {
        doc.folderId = null;
      } else if (doc.folderId != null && !folderIds.contains(doc.folderId)) {
        doc.folderId = null;
        repaired++;
      }
      docs.add(doc);
    }
    if (rawDocuments.isNotEmpty && docs.isEmpty) {
      throw const FormatException(
        'Every stored workspace document was rejected.',
      );
    }

    String workspaceId = decoded['workspaceId'] is String
        ? decoded['workspaceId'] as String
        : '';
    if (!isWorkspaceUuid(workspaceId)) {
      workspaceId = _newUniqueId(<String>{...folderIds, ...documentIds});
      repaired++;
    }
    final Object? rawActive = decoded['activeDocumentId'];
    String? activeId = rawActive is String && documentIds.contains(rawActive)
        ? rawActive
        : null;
    if (activeId == null && docs.isNotEmpty) {
      activeId = Workspace._newest(docs).id;
      if (rawActive != null) repaired++;
    }
    final Object? rawRevision = decoded['revision'];
    final _WorkspaceState state = _WorkspaceState(
      workspaceId: workspaceId,
      folders: folders,
      docs: docs,
      activeId: activeId,
      revision: rawRevision is num && rawRevision >= 0
          ? rawRevision.toInt()
          : 0,
    );
    return _DecodedWorkspace(
      state,
      repaired == 0
          ? null
          : _workspacePlural(
              'workspace.repaired_entries.count',
              repaired,
              oneEnglish:
                  '{count} damaged workspace entry was repaired or skipped.',
              otherEnglish:
                  '{count} damaged workspace entries were repaired or skipped.',
            ),
    );
  }

  _DecodedWorkspace _decodeLegacy(String raw) {
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map) throw const FormatException('Workspace is not a map');

    final Set<String> used = <String>{};
    final String workspaceId = _newUniqueId(used);
    used.add(workspaceId);
    final Map<String, String> migratedIds = <String, String>{};
    final List<WorkspaceDoc> docs = <WorkspaceDoc>[];
    int skipped = 0;
    final Object? rawDocs = decoded['docs'];
    if (rawDocs is List) {
      for (final Object? entry in rawDocs) {
        if (entry is! Map) {
          skipped++;
          continue;
        }
        final Object? legacyId = entry['id'];
        final Object? rawJson = entry['json'];
        if (legacyId is! String ||
            legacyId.isEmpty ||
            migratedIds.containsKey(legacyId) ||
            rawJson is! String ||
            rawJson.isEmpty ||
            !_isJson(rawJson)) {
          skipped++;
          continue;
        }
        final WorkspaceDocKind? kind = entry['kind'] == null
            ? WorkspaceDocKind.menu
            : WorkspaceDocKind.fromName(entry['kind']);
        if (kind == null || kind == WorkspaceDocKind.panel) {
          skipped++;
          continue;
        }
        final String id = isWorkspaceUuid(legacyId) && used.add(legacyId)
            ? legacyId
            : _newUniqueId(used);
        used.add(id);
        migratedIds[legacyId] = id;
        final String rawName = entry['name'] is String
            ? entry['name'] as String
            : huiDefaultMenuId;
        final String runtimeId = sanitizeMenuId(rawName);
        final Object? rawUpdatedAt = entry['updatedAt'];
        docs.add(
          WorkspaceDoc(
            id: id,
            title: normalizeWorkspaceTitle(rawName, fallback: runtimeId),
            runtimeId: runtimeId,
            json: rawJson,
            updatedAt: rawUpdatedAt is num ? rawUpdatedAt.toInt() : 0,
            folderId: null,
            kind: kind,
          ),
        );
      }
    }
    final Object? legacyActive = decoded['activeId'];
    String? activeId = legacyActive is String
        ? migratedIds[legacyActive]
        : null;
    if (activeId == null && docs.isNotEmpty) {
      activeId = Workspace._newest(docs).id;
    }

    return _DecodedWorkspace(
      _WorkspaceState(
        workspaceId: workspaceId,
        folders: const <WorkspaceFolder>[],
        docs: docs,
        activeId: activeId,
      ),
      skipped == 0
          ? null
          : _workspacePlural(
              'workspace.legacy_damaged.count',
              skipped,
              oneEnglish: '{count} legacy document was damaged and skipped.',
              otherEnglish:
                  '{count} legacy documents were damaged and skipped.',
            ),
    );
  }

  void _applyState(
    _WorkspaceState state, {
    _WorkspaceMessage? warning,
    bool quotaExceeded = false,
    bool loadProtected = false,
  }) {
    _contentRevision++;
    _workspaceId = state.workspaceId;
    _folders
      ..clear()
      ..addAll(state.folders);
    _docs
      ..clear()
      ..addAll(state.docs);
    _activeId = state.activeId;
    _lastStamp = 0;
    for (final WorkspaceFolder folder in _folders) {
      if (folder.updatedAt > _lastStamp) _lastStamp = folder.updatedAt;
    }
    for (final WorkspaceDoc doc in _docs) {
      if (doc.updatedAt > _lastStamp) _lastStamp = doc.updatedAt;
    }
    _lastError = warning;
    _quotaExceeded = quotaExceeded;
    _loadProtected = loadProtected;
    _isReady = true;
    notifyListeners();
  }
}
