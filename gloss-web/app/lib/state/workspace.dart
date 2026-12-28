library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../config/defaults.dart';
import '../l10n/hui_localizations.dart';
import '../services/storage_service.dart';
import 'notifier.dart';
import 'workspace_records.dart';
import 'workspace_repository.dart';

part 'workspace/documents.dart';
part 'workspace/layout.dart';
part 'workspace/loading.dart';
part 'workspace/folders.dart';
part 'workspace/batches.dart';
part 'workspace/transfer.dart';
part 'workspace/saving.dart';

typedef StorageReader = String? Function(String key);
typedef StorageWriter = bool Function(String key, String value);
typedef WorkspaceIdFactory = String Function();

String? defaultStorageRead(String key) => StorageService.read(key);

bool defaultStorageWrite(String key, String value) =>
    StorageService.write(key, value);

class Workspace extends ChangeNotifier {
  Workspace({
    this.read = defaultStorageRead,
    this.write = defaultStorageWrite,
    WorkspaceRepository? repository,
    this._idFactory = newWorkspaceUuid,
    bool autoLoad = true,
    this.key = storageKey,
  }) {
    this.repository =
        repository ??
        CallbackWorkspaceMaintenanceRepository(
          reader: read,
          writer: write,
          clearer: () {
            final bool current = StorageService.remove(storageKey);
            final bool legacy = StorageService.remove(legacyStorageKey);
            StorageService.remove(preRebrandStorageKey);
            StorageService.remove(preRebrandLegacyStorageKey);
            return current && legacy;
          },
        );
    final WorkspaceRepository source = this.repository;
    if (source is ObservableWorkspaceRepository) {
      final ObservableWorkspaceRepository observable =
          source as ObservableWorkspaceRepository;
      observable.setNoticeListener(_handleRepositoryNotice);
    }
    _resetToEmpty();
    if (autoLoad) {
      _ready = _load().then((void _) => _takeRescue());
    } else {
      _isReady = true;
      _ready = Future<void>.value();
    }
  }

  static const int schemaVersion = wholeWorkspaceSchema;

  /// The browser workspace's record.
  static const String storageKey = 'gloss.workspace.v2';
  static const String legacyStorageKey = 'gloss.workspace.v1';

  /// The record of a paired server's workspace.
  static String serverStorageKey(String serverId) =>
      'gloss.workspace.server.$serverId';

  /// Pre-rebrand key names. [StorageService] migrates the localStorage copies
  /// and the IndexedDB repository migrates its records, but explicit clears
  /// must also drop these so old data cannot re-migrate after a reset.
  static const String preRebrandStorageKey = 'holoui.workspace.v2';
  static const String preRebrandLegacyStorageKey = 'holoui.workspace.v1';

  final StorageReader read;
  final StorageWriter write;

  /// The record this workspace lives in: [storageKey] for the browser
  /// workspace, [serverStorageKey] for a paired server's.
  final String key;
  late final WorkspaceRepository repository;
  final WorkspaceIdFactory _idFactory;

  final List<WorkspaceDoc> _docs = <WorkspaceDoc>[];
  final List<WorkspaceFolder> _folders = <WorkspaceFolder>[];
  late String _workspaceId;
  String? _activeId;
  _WorkspaceMessage? _lastError;
  bool _quotaExceeded = false;
  bool _isReady = false;
  int _lastStamp = 0;
  int _saveRevision = 0;
  int _contentSaveRevision = 0;
  int _persistedRevision = 0;

  /// The revision of the workspace storage holds, read back at load; every
  /// write carries the next one.
  int _storedRevision = 0;
  int _issuedRevision = 0;

  /// What a layered store holds, as far as this tab wrote or read it; a save
  /// writes only what differs. Unset until storage is known to match.
  _StoredLayout? _stored;

  bool _loadProtected = false;
  bool _requiresReload = false;
  bool _closed = false;
  Future<void>? _writeTail;
  late Future<void> _ready;

  static Future<Workspace> open({
    required WorkspaceRepository repository,
    StorageReader read = defaultStorageRead,
    StorageWriter write = defaultStorageWrite,
    WorkspaceIdFactory idFactory = newWorkspaceUuid,
    String key = storageKey,
  }) async {
    final Workspace workspace = Workspace(
      read: read,
      write: write,
      repository: repository,
      idFactory: idFactory,
      autoLoad: false,
      key: key,
    );
    await workspace.load();
    return workspace;
  }

  String get id => _workspaceId;

  Future<void> get ready => _ready;

  List<WorkspaceDoc> get docs => List<WorkspaceDoc>.unmodifiable(_docs);

  List<WorkspaceFolder> get folders =>
      List<WorkspaceFolder>.unmodifiable(_folders);

  List<WorkspaceDoc> get recent {
    final List<WorkspaceDoc> sorted = List<WorkspaceDoc>.of(_docs);
    sorted.sort(
      (WorkspaceDoc a, WorkspaceDoc b) => b.updatedAt.compareTo(a.updatedAt),
    );
    return sorted;
  }

  String? get activeId => _activeId;

  WorkspaceDoc? get active => byId(_activeId);

  bool get isEmpty => _docs.isEmpty;

  String? get lastError => _lastError?.call();

  String Function()? get lastErrorMessage => _lastError;

  bool get quotaExceeded => _quotaExceeded;

  bool get hasPendingWrites => _writeTail != null;

  bool get hasUnsavedChanges => _persistedRevision < _saveRevision;

  /// Whether a change of documents or folders is on its way to storage. Which
  /// document is open is stored too, but nobody has to wait for that.
  bool get savesContent =>
      hasPendingWrites && _persistedRevision < _contentSaveRevision;

  Future<void> get writesSettled => _writeTail ?? Future<void>.value();

  bool get isLoadProtected => _loadProtected;

  bool get requiresReload => _requiresReload;

  bool get canWrite =>
      _isReady && !_loadProtected && !_requiresReload && !_writesPaused;

  bool _writesPaused = false;

  /// Whether something was to be saved while writes were paused.
  bool _heldBack = false;

  void pauseWrites() {
    if (_writesPaused) return;
    _writesPaused = true;
    // A change heard before this tab knew it waits was the holder's write;
    // this tab reads the workspace again when it takes over.
    if (_requiresReload) {
      _requiresReload = false;
      _quotaExceeded = false;
      _lastError = null;
    }
    notifyListeners();
  }

  /// This tab may write after all, and saves what waited for that.
  void resumeWrites() {
    if (!_writesPaused) return;
    _writesPaused = false;
    if (_heldBack) save();
    _heldBack = false;
    notifyListeners();
  }

  int get saveRevision => _saveRevision;

  int get persistedRevision => _persistedRevision;

  /// Bumped on every notification, so per-render lookups can be cached.
  int _version = 0;

  /// Changes whenever the workspace notifies: a key for caches built from it.
  int get version => _version;

  /// One more when documents, folders or their places change, not when another
  /// document is opened or a save lands: what a list of documents is kept by.
  int get contentRevision => _contentRevision;
  int _contentRevision = 0;
  int _conflictsVersion = -1;
  List<WorkspaceRuntimeIdConflict> _conflicts =
      const <WorkspaceRuntimeIdConflict>[];

  @override
  void notifyListeners() {
    _version++;
    super.notifyListeners();
  }

  /// Runtime ids shared by two documents of one kind. Cached until the
  /// workspace changes: the library asks once per row.
  List<WorkspaceRuntimeIdConflict> get runtimeIdConflicts {
    if (_conflictsVersion == _version) return _conflicts;
    _conflicts = _computeRuntimeIdConflicts();
    _conflictsVersion = _version;
    return _conflicts;
  }

  List<WorkspaceRuntimeIdConflict> _computeRuntimeIdConflicts() {
    final Map<String, List<WorkspaceDoc>> grouped =
        <String, List<WorkspaceDoc>>{};
    for (final WorkspaceDoc doc in _docs) {
      final String? runtimeId = doc.runtimeId;
      if (!doc.kind.hasRuntimeId || runtimeId == null) continue;
      final String key = '${doc.kind.name}\u0000${runtimeId.toLowerCase()}';
      grouped.putIfAbsent(key, () => <WorkspaceDoc>[]).add(doc);
    }
    final List<WorkspaceRuntimeIdConflict> conflicts =
        <WorkspaceRuntimeIdConflict>[];
    for (final List<WorkspaceDoc> documents in grouped.values) {
      if (documents.length < 2) continue;
      conflicts.add(
        WorkspaceRuntimeIdConflict(
          kind: documents.first.kind,
          runtimeId: documents.first.runtimeId!,
          documents: List<WorkspaceDoc>.unmodifiable(documents),
        ),
      );
    }
    conflicts.sort(
      (WorkspaceRuntimeIdConflict a, WorkspaceRuntimeIdConflict b) =>
          a.runtimeId.compareTo(b.runtimeId),
    );
    return List<WorkspaceRuntimeIdConflict>.unmodifiable(conflicts);
  }

  WorkspaceDoc? byId(String? id) {
    if (id == null) return null;
    for (final WorkspaceDoc doc in _docs) {
      if (doc.id == id) return doc;
    }
    return null;
  }

  WorkspaceFolder? folderById(String? id) {
    if (id == null) return null;
    for (final WorkspaceFolder folder in _folders) {
      if (folder.id == id) return folder;
    }
    return null;
  }

  Future<void> load() {
    _ready = _load().then((void _) => _takeRescue());
    return _ready;
  }

  /// Where [rescueOnExit] keeps the open document.
  String get _rescueKey => '$key.unsaved';

  /// Called as the page goes away. A browser storage write still on its way
  /// when the page unloads may never finish, so the open document is also
  /// written to localStorage at once; the next load takes it back.
  void rescueOnExit() {
    if (!hasUnsavedChanges && !hasPendingWrites) return;
    final WorkspaceDoc? doc = active;
    if (doc == null || !canWrite) return;
    write(
      _rescueKey,
      jsonEncode(<String, Object?>{
        'documentId': doc.id,
        'runtimeId': doc.runtimeId,
        'json': doc.json,
      }),
    );
  }

  /// The document whose last change came back with this start, so that the
  /// page can say so.
  String? get rescuedDocumentId => _rescuedId;
  String? _rescuedId;

  /// Puts back a document [rescueOnExit] kept when the stored copy did not
  /// get the last write.
  void _takeRescue() {
    final String? raw = read(_rescueKey);
    if (raw == null || raw.isEmpty) return;
    write(_rescueKey, '');
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final Object? documentId = decoded['documentId'];
      final Object? json = decoded['json'];
      final Object? runtimeId = decoded['runtimeId'];
      if (documentId is! String || json is! String || !_isJson(json)) return;
      final WorkspaceDoc? doc = byId(documentId);
      if (doc == null || doc.json == json || !canWrite) return;
      final bool back = updateDocuments(<WorkspaceDocumentUpdate>[
        WorkspaceDocumentUpdate(
          documentId: documentId,
          json: json,
          runtimeId: runtimeId is String && runtimeId != doc.runtimeId
              ? runtimeId
              : null,
        ),
      ]);
      if (back) _rescuedId = documentId;
    } catch (_) {
      // A damaged rescue record is dropped; the stored workspace stands.
    }
  }

  WorkspaceDoc create({
    required String title,
    required String json,
    String? runtimeId,
    WorkspaceDocKind kind = WorkspaceDocKind.menu,
    String? folderId,
    String? presetContext,
  }) {
    _requireReady();
    _requireWritable();
    final String? targetFolder = folderById(folderId)?.id;
    final String? canonicalRuntimeId = kind.hasRuntimeId
        ? sanitizeMenuId(runtimeId ?? title)
        : null;
    final WorkspaceDoc doc = WorkspaceDoc(
      id: _newUniqueId(<String>{for (final WorkspaceDoc doc in _docs) doc.id}),
      title: normalizeWorkspaceTitle(
        title,
        fallback: canonicalRuntimeId ?? huiText('Untitled panel'),
      ),
      runtimeId: canonicalRuntimeId,
      json: json,
      updatedAt: _stamp(),
      kind: kind,
      folderId: targetFolder,
      presetContext: presetContext,
    );
    _docs.add(doc);
    _activeId = doc.id;
    save();
    notifyListeners();
    return doc;
  }

  bool renameDocumentTitle(String id, String title) {
    if (!canWrite) return false;
    final WorkspaceDoc? doc = byId(id);
    if (doc == null) return false;
    final String normalized = normalizeWorkspaceTitle(
      title,
      fallback: doc.runtimeId ?? huiText('Untitled panel'),
    );
    if (doc.title == normalized) return true;
    doc.title = normalized;
    doc.updatedAt = _stamp();
    save();
    notifyListeners();
    return true;
  }

  bool renameDocumentRuntimeId(String id, String runtimeId) {
    if (!canWrite) return false;
    final WorkspaceDoc? doc = byId(id);
    if (doc == null || !doc.kind.hasRuntimeId) return false;
    final String canonical = sanitizeMenuId(runtimeId);
    if (doc.runtimeId == canonical) return true;
    doc.runtimeId = canonical;
    doc.updatedAt = _stamp();
    save();
    notifyListeners();
    return true;
  }

  bool delete(String id) {
    if (!canWrite) return false;
    final WorkspaceDoc? doc = byId(id);
    if (doc == null) return false;
    _docs.remove(doc);
    if (_activeId == id) {
      _activeId = _docs.isEmpty ? null : recent.first.id;
    }
    save();
    notifyListeners();
    return true;
  }

  /// Leaves no document open.
  bool close() {
    if (_activeId == null) return false;
    _activeId = null;
    save(content: false);
    notifyListeners();
    return true;
  }

  bool switchTo(String id) {
    if (byId(id) == null) return false;
    if (_activeId == id) return true;
    _activeId = id;
    save(content: false);
    notifyListeners();
    return true;
  }

  /// Puts back a document [delete] took, with the id, name, place and text it
  /// had, so what a server knows of it fits again.
  bool restoreDocument(WorkspaceDoc document, {int? at}) {
    if (!canWrite || byId(document.id) != null) return false;
    if (folderById(document.folderId) == null) document.folderId = null;
    _docs.insert((at ?? _docs.length).clamp(0, _docs.length), document);
    save();
    notifyListeners();
    return true;
  }

  bool moveDocument(String id, String? folderId) {
    if (!canWrite) return false;
    final WorkspaceDoc? doc = byId(id);
    if (doc == null || (folderId != null && folderById(folderId) == null)) {
      return false;
    }
    if (doc.folderId == folderId) return true;
    doc.folderId = folderId;
    doc.updatedAt = _stamp();
    save();
    notifyListeners();
    return true;
  }

  bool updateActive({
    String? title,
    String? runtimeId,
    String? json,
    WorkspaceDocKind? kind,
    String? folderId,
  }) {
    if (!canWrite) return false;
    final WorkspaceDoc? doc = active;
    if (doc == null) return false;
    bool changed = false;
    if (title != null) {
      final String normalized = normalizeWorkspaceTitle(
        title,
        fallback: doc.runtimeId ?? huiText('Untitled panel'),
      );
      if (normalized != doc.title) {
        doc.title = normalized;
        changed = true;
      }
    }
    if (kind != null && kind != doc.kind) {
      doc.kind = kind;
      doc.runtimeId = kind.hasRuntimeId
          ? sanitizeMenuId(runtimeId ?? doc.runtimeId ?? doc.title)
          : null;
      changed = true;
    } else if (runtimeId != null && doc.kind.hasRuntimeId) {
      final String canonical = sanitizeMenuId(runtimeId);
      if (canonical != doc.runtimeId) {
        doc.runtimeId = canonical;
        changed = true;
      }
    }
    if (json != null && json != doc.json) {
      doc.json = json;
      changed = true;
    }
    if (folderId != null &&
        folderById(folderId) != null &&
        folderId != doc.folderId) {
      doc.folderId = folderId;
      changed = true;
    }
    if (!changed) return true;
    doc.updatedAt = _stamp();
    final bool stored = save();
    notifyListeners();
    return stored;
  }

  bool save({bool content = true}) {
    if (content) _contentRevision++;
    if (!_isReady || _loadProtected || _requiresReload || _writesPaused) {
      _heldBack = _writesPaused;
      return false;
    }
    final int revision = ++_saveRevision;
    if (content) _contentSaveRevision = revision;
    final WorkspaceRepository source = repository;
    // A layered store works out what changed when the write runs, so a
    // queued save writes against what the earlier ones stored.
    final FutureOr<bool> Function() write =
        source is IncrementalWorkspaceRepository
        ? () => _writeChanges(source as IncrementalWorkspaceRepository)
        : _wholeWrite();
    final Future<void>? tail = _writeTail;
    if (tail != null) {
      final Future<void> queued = tail.then((_) async {
        try {
          final bool stored = await write();
          _finishWrite(revision, stored);
        } catch (_) {
          _finishWrite(revision, false);
        }
      });
      _trackWrite(queued);
      return true;
    }

    final FutureOr<bool> result;
    try {
      result = write();
    } catch (_) {
      _finishWrite(revision, false);
      return false;
    }
    if (result is bool) {
      _finishWrite(revision, result);
      return result;
    }
    final Future<void> pending = _finishAsyncWrite(result, revision);
    _trackWrite(pending);
    return true;
  }

  /// The revision of the workspace in storage, as this tab last wrote or
  /// read it.
  int get storedRevision => _storedRevision;

  Future<bool> retrySave() async {
    if (!canWrite) return false;
    save();
    await writesSettled;
    return !hasUnsavedChanges;
  }

  int estimateBytes() {
    final String payload = jsonEncode(_snapshot().toJson());
    return (key.length + payload.length) * 2;
  }

  Future<bool> reset() async {
    final Future<void>? pending = _writeTail;
    if (pending != null) await pending;
    final WorkspaceRepository source = repository;
    if (source is! WorkspaceMaintenanceRepository) {
      _lastError = _workspaceText(
        'This workspace repository cannot clear saved data.',
      );
      notifyListeners();
      return false;
    }
    final bool cleared;
    try {
      final WorkspaceMaintenanceRepository maintenance =
          source as WorkspaceMaintenanceRepository;
      cleared = await maintenance.clear();
    } catch (_) {
      _lastError = _workspaceText(
        'Browser storage refused to clear the workspace.',
      );
      notifyListeners();
      return false;
    }
    if (!cleared) {
      final RecoverableWorkspaceRepository? recoverable =
          source is RecoverableWorkspaceRepository
          ? source as RecoverableWorkspaceRepository
          : null;
      _lastError = recoverable?.lastFailure == null
          ? _workspaceText('Browser storage refused to clear the workspace.')
          : () =>
                recoverable?.lastFailure ??
                huiText('Browser storage refused to clear the workspace.');
      notifyListeners();
      return false;
    }
    _saveRevision = 0;
    _contentSaveRevision = 0;
    _persistedRevision = 0;
    _requiresReload = false;
    _stored = null;
    _storedRevision = 0;
    _resetToEmpty();
    _lastError = null;
    _isReady = true;
    notifyListeners();
    return true;
  }

  void _completeEmpty(
    _WorkspaceMessage? error, {
    bool protectStoredData = false,
  }) {
    _resetToEmpty();
    _lastError = error;
    _loadProtected = protectStoredData;
    _isReady = true;
    notifyListeners();
  }

  void _resetToEmpty() {
    _contentRevision++;
    final Set<String> used = <String>{};
    _workspaceId = _newUniqueId(used);
    used.add(_workspaceId);
    _folders.clear();
    _docs.clear();
    _activeId = null;
    _lastStamp = 0;
    _quotaExceeded = false;
    _loadProtected = false;
    _requiresReload = false;
  }

  void _trackWrite(Future<void> pending) {
    _writeTail = pending;
    // Told once the write is out of the way, or whoever looks then still sees
    // one that is pending.
    pending.whenComplete(() {
      if (!identical(_writeTail, pending)) return;
      _writeTail = null;
      if (!_closed) notifyListeners();
    });
  }

  Future<void> _finishAsyncWrite(Future<bool> result, int revision) async {
    try {
      _finishWrite(revision, await result);
    } catch (_) {
      _finishWrite(revision, false);
    }
  }

  void _finishWrite(int revision, bool stored) {
    if (revision != _saveRevision) return;
    if (stored) {
      _persistedRevision = revision;
      _quotaExceeded = false;
      _lastError = null;
    } else {
      _syncRepositoryConflict();
      _quotaExceeded = !_requiresReload;
      final WorkspaceRepository source = repository;
      final RecoverableWorkspaceRepository? recoverable =
          source is RecoverableWorkspaceRepository
          ? source as RecoverableWorkspaceRepository
          : null;
      _lastError = () =>
          recoverable?.lastFailure ??
          huiText(
            'Browser storage is full, so this change was not saved. Export the document to keep it.',
          );
    }
  }

  _WorkspaceMessage? _repositoryFailure() {
    final WorkspaceRepository source = repository;
    if (source is! RecoverableWorkspaceRepository) return null;
    final RecoverableWorkspaceRepository recoverable =
        source as RecoverableWorkspaceRepository;
    if (recoverable.lastFailure == null) return null;
    return () =>
        recoverable.lastFailure ?? huiText('Workspace repository failed.');
  }

  void _syncRepositoryConflict() {
    final WorkspaceRepository source = repository;
    if (source is ObservableWorkspaceRepository &&
        (source as ObservableWorkspaceRepository).requiresReload) {
      _requiresReload = true;
    }
  }

  void _handleRepositoryNotice(WorkspaceRepositoryNotice notice) {
    if (notice.kind == WorkspaceRepositoryNoticeKind.changed &&
        notice.key != key) {
      return;
    }
    // The tab holding this workspace writes it while this one waits.
    if (_writesPaused) return;
    _requiresReload = true;
    _quotaExceeded = false;
    _lastError = notice.kind == WorkspaceRepositoryNoticeKind.cleared
        ? _workspaceText(
            'Local workspace data was reset in another browser tab. Export this '
            'tab before reloading if it contains work you need.',
          )
        : _workspaceText(
            'This workspace changed in another browser tab. Export this tab '
            'before reloading to choose which version to keep.',
          );
    notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    final WorkspaceRepository source = repository;
    if (source is ObservableWorkspaceRepository) {
      final ObservableWorkspaceRepository observable =
          source as ObservableWorkspaceRepository;
      observable.close();
    }
    super.dispose();
  }

  _WorkspaceMessage? _mergeWarnings(
    _WorkspaceMessage? first,
    _WorkspaceMessage? second,
  ) {
    if (first == null) return second;
    if (second == null) return first;
    return () {
      final String firstMessage = first();
      final String secondMessage = second();
      if (firstMessage.isEmpty) return secondMessage;
      if (secondMessage.isEmpty) return firstMessage;
      return '$firstMessage $secondMessage';
    };
  }

  int _repairFolderTree(List<WorkspaceFolder> folders) {
    int repaired = 0;
    final Map<String, WorkspaceFolder> byId = <String, WorkspaceFolder>{
      for (final WorkspaceFolder folder in folders) folder.id: folder,
    };
    for (final WorkspaceFolder folder in folders) {
      final String? parentId = folder.parentId;
      if (parentId != null && !byId.containsKey(parentId)) {
        folder.parentId = null;
        repaired++;
      }
    }
    for (final WorkspaceFolder folder in folders) {
      final Set<String> seen = <String>{folder.id};
      String? cursor = folder.parentId;
      while (cursor != null) {
        if (!seen.add(cursor)) {
          folder.parentId = null;
          repaired++;
          break;
        }
        cursor = byId[cursor]?.parentId;
      }
    }
    return repaired;
  }

  static WorkspaceDoc _newest(List<WorkspaceDoc> docs) {
    WorkspaceDoc newest = docs.first;
    for (int index = 1; index < docs.length; index++) {
      if (docs[index].updatedAt > newest.updatedAt) newest = docs[index];
    }
    return newest;
  }
}
