/// The editor's half of a paired server's workspace: the catalog, filling
/// documents, server events, publishing and conflicts, as one state machine
/// the shell reads.
///
/// Once the connection is online the catalog is read in pages and every
/// document is listed at once: documents the workspace does not hold yet
/// are listed by name with a blank body and filled in the background (the
/// one opened first). Catalog events keep it current: untouched documents
/// take the server copy, edited ones read "Changed on server". Publish sends
/// only what changed here, each entry with the hash it started from; what
/// the server could not apply stays here as a conflict next to the server
/// copy until the owner picks one.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import '../doctype/doctype.dart';
import '../l10n/hui_localizations.dart';
import '../logic/advanced_notice.dart' show ArrivedDocument;
import '../logic/sync_history.dart';
import '../logic/sync_problems.dart';
import '../state/editor_store.dart';
import '../state/notifier.dart';
import '../state/workspace.dart';
import 'editor_api.dart';
import 'editor_sync.dart';
import 'editor_sync_workspace.dart';
import 'image_library.dart';
import 'server/error_copy.dart';
import 'server/server_connection.dart';
import 'server/server_hub.dart';
import 'server/server_profiles.dart';
import 'server/transport.dart';

part 'editor_sync_loading.dart';
part 'editor_sync_publishing.dart';

part 'sync/changes.dart';
part 'sync/choices.dart';
part 'sync/status_words.dart';
part 'sync/differences.dart';

/// Changes the server refused: [refused] of the [total] it was sent.
typedef SyncRefusal = ({int refused, int total});

/// The server's image library by the catalog: count and raw bytes.
typedef SyncImageWeight = ({int count, int bytes});

typedef SyncConfirm = Future<bool> Function({
  required String title,
  required String confirmLabel,
  String? message,
  bool destructive,
});

/// [review] says that the answer leaves something to look at in Changes.
typedef SyncToast = void Function(String message, {bool error, bool review});

/// New documents the server wrote into the workspace: its listing after
/// pairing, or a document made on the server.
typedef SyncArrivals = void Function(List<ArrivedDocument> documents);

Future<bool> _refuse({
  required String title,
  required String confirmLabel,
  String? message,
  bool destructive = false,
}) async => false;

void _silent(String message, {bool error = false, bool review = false}) {}

void _unheard(List<ArrivedDocument> documents) {}

/// Tells listeners that the background fill's count moved.
final class SyncProgressNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}

/// "Pairing ends in n days unless used." shows this close to the end.
const Duration expiryWarning = Duration(days: 3);

class EditorSyncController extends ChangeNotifier {
  EditorSyncController({
    required this.store,
    required this.images,
    required this.hub,
    required this.serverId,
    required this.bindings,
    this.confirm = _refuse,
    this.toast = _silent,
    this.onArrived = _unheard,
    this.origin,
    this.landEvery = const Duration(milliseconds: 250),
    DateTime Function()? clock,
    math.Random? random,
  }) : _clock = clock ?? DateTime.now,
       _random = random ?? math.Random.secure() {
    _binding = bindings.load(serverId, store.workspace);
    // An image the binding holds but the library lost (cleared storage) is
    // read again, never published as a deletion.
    for (final SyncBaseImage base in List<SyncBaseImage>.of(
      _binding.images.values,
    )) {
      if (base.local && !images.contains(base.path)) {
        _binding.images[base.path] = base.copyWith(local: false);
      }
    }
    _lastActive = _workspace.activeId;
    store.workspace.addListener(_onLocalChange);
    images.addListener(_onLocalChange);
  }

  final EditorStore store;
  final ImageLibrary images;
  final ServerHub hub;

  /// The paired server ([ServerProfile.id]) this workspace belongs to.
  final String serverId;
  final EditorSyncBindingStore bindings;
  final SyncConfirm confirm;
  final SyncToast toast;
  final SyncArrivals onArrived;

  /// This page's origin, for the `origin-not-allowed` sentence.
  final String? origin;

  /// How often filled bodies are written into the workspace while the
  /// background fill runs.
  final Duration landEvery;
  final DateTime Function() _clock;
  final math.Random _random;

  Workspace get _workspace => store.workspace;

  final SyncHashMemo _memo = SyncHashMemo();
  late EditorSyncBinding _binding;
  SyncMeta? _meta;
  SyncNotes _notes = SyncNotes.empty;
  final Map<String, SyncDocumentRow> _serverDocs = <String, SyncDocumentRow>{};
  final Map<String, SyncImageRow> _serverImages = <String, SyncImageRow>{};
  bool _catalogLoaded = false;
  bool _everOnline = false;
  bool _started = false;
  bool _owned = true;
  bool _disposed = false;
  bool _publishing = false;
  bool _readingCatalog = false;

  /// A resync was asked for while one ran; it runs again when that ends.
  bool _resyncAgain = false;

  /// A catalog read began with the documents already listed (a reconnect):
  /// it runs behind them and does not say Loading.
  bool _listedOnce = false;
  bool _fetchingImages = false;
  bool _fetchImagesAgain = false;
  bool _filling = false;
  bool _fillAgain = false;

  /// Listed documents the server refused to send, skipped by the fill until
  /// the next catalog read.
  final Set<String> _unreadable = <String>{};

  /// The last publish's outcome: `applied`, `conflict` or `rejected`.
  String? _outcome;
  String? _outcomeMessage;
  SyncRefusal? _refusal;
  ({int done, int total})? _publishProgress;

  /// What [useServer] replaced, by key, so that it can be put back.
  final Map<String, _ReplacedCopy> _replaced = <String, _ReplacedCopy>{};
  String Function()? _problem;

  /// The question a publish waits on, while it is open.
  String Function()? _question;
  ({int loaded, int total})? _progress;
  Future<void> _serial = Future<void>.value();
  int _session = 0;
  String? _lastActive;
  final List<StreamSubscription<Object?>> _listening =
      <StreamSubscription<Object?>>[];

  // --- read side ------------------------------------------------------------

  EditorSyncBinding get binding => _binding;

  ServerProfile? get profile => hub.server(serverId);

  /// The server's name, as it reports it, also once another tab forgot it.
  String get serverName => _serverName = profile?.name ?? _serverName;
  late String _serverName = serverId;

  ServerConnection get _connection => hub.connection(serverId);

  ConnectionStatus get connectionStatus => hub.status(serverId);

  ServerToken? get token => hub.token(serverId);

  bool get publishing => _publishing;

  /// Whether this tab runs live editing for the server.
  bool get owned => _owned;

  /// How many entries of the running publish the server has answered.
  ({int done, int total})? get publishProgress => _publishProgress;

  /// What the last publish left here: null after one that landed whole, and
  /// as soon as a choice is made or the next one starts.
  SyncRefusal? get refusal => _outcome == 'rejected' ? _refusal : null;

  /// False once the browser refused to keep what was last seen on the server.
  bool get keepsState => !_stateRefused;

  SyncMeta? get meta => _meta;

  /// How the background fill stands, while it runs.
  ({int loaded, int total})? get progress => _progress;

  /// Says the fill's count moved; the save bar listens, the rest of the
  /// editor does not (the controller itself notifies when the fill starts
  /// and ends).
  final SyncProgressNotifier progressChanges = SyncProgressNotifier();

  /// What the server found wrong in the copies it has. The same object until
  /// the server's notes are read again.
  SyncProblems get problems {
    if (!identical(_problemsFrom, _notes)) {
      _problemsFrom = _notes;
      _problems = SyncProblems.of(_notes.warnings);
    }
    return _problems;
  }

  SyncNotes? _problemsFrom;
  SyncProblems _problems = SyncProblems.empty;

  SyncHistory get history => SyncHistory.of(_notes.history);

  /// The server's document count, by the catalog.
  int get documentCount =>
      _catalogLoaded ? _serverDocs.length : (profile?.documents ?? 0);

  int get imageCount =>
      _catalogLoaded ? _serverImages.length : (profile?.images ?? 0);

  /// Documents of kinds this build cannot edit, by kind. They stay on the
  /// server untouched.
  Map<String, int> get readOnlyKinds {
    final Map<String, int> counts = <String, int>{};
    for (final SyncDocumentRow row in _serverDocs.values) {
      if (DocumentTypeRegistry.byWireKind(row.kind) != null) continue;
      counts[row.kind] = (counts[row.kind] ?? 0) + 1;
    }
    return counts;
  }

  /// The image library's real weight from the catalog, for the Images dialog.
  SyncImageWeight? get serverImageWeight {
    if (_serverImages.isEmpty) return null;
    int bytes = 0;
    for (final SyncImageRow row in _serverImages.values) {
      bytes += row.size;
    }
    return (count: _serverImages.length, bytes: bytes);
  }

  /// When the pairing ends unless used, while that is [expiryWarning] or
  /// closer; else null.
  int? get daysLeft {
    final ServerToken? held = token;
    if (held == null) return null;
    final Duration left = held.expiresAt.difference(_clock().toUtc());
    if (left > expiryWarning) return null;
    return math.max(0, (left.inHours / 24).ceil());
  }

  /// How many changes ask for a choice: edited on both sides, or refused by
  /// the last publish.
  int get choiceCount {
    _recount();
    return _choiceCount;
  }

  /// How many documents and images Publish would send now.
  int get pendingChangeCount {
    _recount();
    return _changeCount;
  }

  int _changeStamp = -1;
  int _changeCount = 0;
  int _choiceCount = 0;
  int _bindingVersion = 0;
  Map<String, String>? _baseByDocId;

  void _recount() {
    final int stamp = Object.hash(
      _workspace.saveRevision,
      _workspace.docs.length,
      images.images.length,
      _bindingVersion,
      _catalogLoaded,
    );
    if (stamp == _changeStamp) return;
    int count = 0;
    int choices = 0;
    bool complete = true;
    for (final SyncChange change in _changes(compute: false)) {
      if (change.key.isEmpty) {
        complete = false;
      } else if (change.state.needsChoice) {
        choices++;
      } else {
        count++;
      }
    }
    if (complete) _changeStamp = stamp;
    if (count == _changeCount && choices == _choiceCount) return;
    _changeCount = count;
    _choiceCount = choices;
    _countMovedLater();
  }

  bool _countNoticeScheduled = false;

  /// A count that moved under one reader (the open sheet's Review hashes
  /// what the bar skipped) reaches every reader: the bar and the sheet say
  /// the same number.
  void _countMovedLater() {
    if (_countNoticeScheduled) return;
    _countNoticeScheduled = true;
    unawaited(
      Future<void>(() {
        _countNoticeScheduled = false;
        _notify();
      }),
    );
  }

  void _touchBinding() {
    _bindingVersion++;
    _baseByDocId = null;
  }

  Map<String, String> get _baseKeyByDocId {
    final Map<String, String>? cached = _baseByDocId;
    if (cached != null) return cached;
    final Map<String, String> built = <String, String>{
      for (final SyncBaseDocument row in _binding.documents.values)
        if (row.docId != null) row.docId!: row.key,
    };
    _baseByDocId = built;
    return built;
  }

  /// Whether the last publish could not apply [key]. It can be answered once
  /// the server's list is there again.
  bool _refused(String key) =>
      _catalogLoaded && _binding.conflicts.containsKey(key);

  bool _serverMoved(String key, SyncBaseDocument? base) {
    if (!_catalogLoaded) return false;
    final SyncDocumentRow? row = _serverDocs[key];
    if (base == null) return row != null;
    return row == null || row.hash != base.hash;
  }

  /// Whether [documentId] is listed from the catalog and its body is still
  /// on its way.
  bool isLoading(String documentId) {
    final String? key = _baseKeyByDocId[documentId];
    final SyncBaseDocument? base = key == null ? null : _binding.documents[key];
    return base != null && !base.loaded;
  }

  /// Whether the server's copy of a document can be asked for.
  bool get reads => _catalogLoaded && connectionStatus.online;

  /// Nothing of this server was ever listed in this browser and its first
  /// list is on its way.
  bool get firstListing => !_catalogLoaded && _binding.documents.isEmpty;

  /// What the centre says is loading: the server while its first list is on
  /// its way, else the open document's name while its body is; else null.
  String? get activeLoading {
    if (firstListing) return serverName;
    final String? active = _workspace.activeId;
    if (active == null || !isLoading(active)) return null;
    return _workspace.byId(active)?.title;
  }

  bool _warmScheduled = false;

  void _warmLater() {
    if (_warmScheduled) return;
    _warmScheduled = true;
    unawaited(Future<void>(_warm));
  }

  /// Hashes the documents and images the memo lacks, a few at a time
  /// between frames. Iterates copies: images keep arriving while it runs.
  Future<void> _warm() async {
    int done = 0;
    try {
      final List<WorkspaceDoc> docs = List<WorkspaceDoc>.of(_workspace.docs);
      for (final WorkspaceDoc doc in docs) {
        if (_disposed) return;
        if (_memo.peek(doc) != null) continue;
        _memo.of(doc);
        if (++done % 80 == 0) await Future<void>.delayed(Duration.zero);
      }
      final List<StoredImage> stored = List<StoredImage>.of(images.images);
      for (final StoredImage image in stored) {
        if (_disposed) return;
        if (_memo.peekImageHash(image) != null) continue;
        _memo.imageHash(image);
        if (++done % 20 == 0) await Future<void>.delayed(Duration.zero);
      }
    } finally {
      _warmScheduled = false;
      // A count taken while documents were unhashed left them out: count
      // again (a moved count is announced) and redraw the badges hashed here.
      _changeStamp = -1;
      _recount();
      if (done > 0) _notify();
    }
  }

  /// Everything that differs from the server, documents first.
  List<SyncChange> get changes => _changes(compute: true);

  static const SyncChange _unknown = SyncChange(
    key: '',
    kind: '',
    id: '',
    name: '',
    state: SyncDocState.changedHere,
  );

  // --- lifecycle ------------------------------------------------------------

  /// Starts live editing in this tab: connects and reads the server.
  void start() {
    if (_started || _disposed) return;
    _started = true;
    final ServerConnection connection = _connection;
    _listening.add(connection.statuses.listen(_onStatus));
    _listening.add(connection.events.listen(_onEvent));
    _listening.add(
      connection.tokenChanges.listen((ServerToken _) => _notify()),
    );
    if (connection.status.online) {
      _onStatus(connection.status);
    } else {
      unawaited(hub.connect(serverId));
    }
    _notify();
  }

  /// Another tab holds this server's workspace ([owned] false), or this tab
  /// took it back.
  set owned(bool value) {
    if (value == _owned) return;
    _owned = value;
    if (!value) {
      unawaited(hub.disconnect(serverId));
    } else if (_started) {
      unawaited(hub.connect(serverId));
    }
    _notify();
  }

  /// Connects again after Disconnect, or skips the wait while reconnecting.
  void reconnect() {
    final ConnectionStatus current = connectionStatus;
    if (current.phase == ConnectionPhase.reconnecting) {
      _connection.retryNow();
    } else {
      unawaited(hub.connect(serverId));
    }
  }

  /// Stops talking to the server; the documents and changes stay here.
  Future<void> disconnect() async {
    await hub.disconnect(serverId);
    _notify();
  }

  /// Reads the server's list again (Sync).
  Future<void> sync() async {
    if (!connectionStatus.online) {
      reconnect();
      return;
    }
    await _resync(_session);
  }

  void _onStatus(ConnectionStatus next) {
    if (_disposed) return;
    // A loss while online, then the first round of attempts (the other path
    // first): attempt 0, no retry scheduled yet.
    final bool firstRound =
        next.attempt == 0 &&
        next.retryAt == null &&
        (next.phase == ConnectionPhase.reconnecting ||
            next.phase == ConnectionPhase.connecting);
    if (firstRound && _everOnline && _sessionPhase == ConnectionPhase.online) {
      _failover?.cancel();
      _failover = Timer(ServerHub.settle, () {
        _failover = null;
        _notify();
      });
    } else if (!firstRound) {
      _failover?.cancel();
      _failover = null;
    }
    if (next.online) {
      // A move to the other path reads the catalog again: frames in transit
      // on the old path may not have arrived.
      final bool fresh =
          !_everOnline ||
          _sessionPhase != ConnectionPhase.online ||
          next.path != _sessionPath;
      _everOnline = true;
      _sessionPhase = next.phase;
      _sessionPath = next.path;
      if (fresh) {
        _session++;
        unawaited(_resync(_session));
      }
    } else {
      _sessionPhase = next.phase;
    }
    _notify();
  }

  ConnectionPhase? _sessionPhase;
  ConnectionPath? _sessionPath;

  /// Runs from a loss while online until the next path answers or
  /// [ServerHub.settle] passes: the bar keeps its word while the other path
  /// is tried, as the start page does.
  Timer? _failover;

  bool get _failingOver => _failover != null;

  EditorApi get _api => EditorApi(_connection, origin: origin);

  /// A save or an image change may change what Publish would send, and
  /// opening a document listed from the catalog reads its body now.
  void _onLocalChange() {
    if (_disposed) return;
    final String? active = _workspace.activeId;
    if (active != _lastActive) {
      _lastActive = active;
      if (active != null && isLoading(active)) {
        final String? key = _baseKeyByDocId[active];
        if (key != null) unawaited(_readNow(<String>[key]));
        _notify();
      }
    }
    if (_recountScheduled) return;
    _recountScheduled = true;
    unawaited(
      Future<void>(() {
        _recountScheduled = false;
        if (_disposed) return;
        final int before = _changeCount;
        final int choicesBefore = _choiceCount;
        _changeStamp = -1;
        if (pendingChangeCount != before || _choiceCount != choicesBefore) {
          _notify();
        }
      }),
    );
  }

  bool _recountScheduled = false;

  /// The keys whose server copy is in the workspace and not in the binding
  /// yet, which waits for storage. They are no changes meanwhile.
  Set<String> _landing = const <String>{};

  Future<void> _locked(Future<void> Function() body) {
    final Future<void> previous = _serial;
    final Completer<void> done = Completer<void>();
    _serial = done.future;
    return previous.then((_) => body()).whenComplete(() {
      if (_landing.isNotEmpty) {
        _landing = const <String>{};
        _touchBinding();
      }
      done.complete();
    });
  }

  /// Stores the binding. The header (a pending publish, the conflicts) goes
  /// at once, before any request it names is sent; the rows wait until the
  /// workspace write they describe has landed, so storage never holds rows
  /// ahead of the documents.
  void _persist() {
    bool kept = bindings.saveHeader(_binding);
    _rowsWanted = _workspace.saveRevision;
    if (_rowsLanded) {
      kept = _saveRows() && kept;
    } else if (!_rowsWaiting) {
      _rowsWaiting = true;
      unawaited(_saveRowsLater());
    }
    _noteState(kept: kept);
  }

  /// The workspace revision the binding's rows describe.
  int _rowsWanted = 0;
  bool _rowsWaiting = false;

  bool get _rowsLanded =>
      _workspace.persistedRevision >= _rowsWanted &&
      !_workspace.hasPendingWrites;

  bool _saveRows() {
    _binding.workspaceRevision = _workspace.storedRevision;
    return bindings.save(_binding);
  }

  /// Waits for the workspace writes; a write that failed leaves the rows
  /// for the next [_persist] after one lands.
  Future<void> _saveRowsLater() async {
    try {
      while (!_disposed) {
        await _workspace.writesSettled;
        if (_disposed) return;
        if (_rowsLanded) {
          _noteState(kept: _saveRows());
          return;
        }
        if (!_workspace.hasPendingWrites) return;
      }
    } finally {
      _rowsWaiting = false;
    }
  }

  void _noteState({required bool kept}) {
    if (_stateRefused != kept) return;
    _stateRefused = !kept;
    _notify();
  }

  bool _stateRefused = false;

  void _failed(EditorSyncFailure error) {
    if (error.ended) return;
    _problem = () => error.message;
    _notify();
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _failover?.cancel();
    store.workspace.removeListener(_onLocalChange);
    images.removeListener(_onLocalChange);
    for (final StreamSubscription<Object?> subscription in _listening) {
      unawaited(subscription.cancel());
    }
    _listening.clear();
    super.dispose();
  }
}
