import 'dart:async';

import 'package:arcane_ui/workbench.dart' show WorkAction, WorkTone;

import '../code/code_actions.dart';
import '../dialogs/dialogs.dart' show SettingsPage;
import '../frame/empty_editor.dart';
import '../frame/places.dart';
import '../l10n/hui_localizations.dart';
import '../services/editor_sync.dart';
import '../services/editor_sync_controller.dart';
import '../services/server/error_copy.dart';
import '../services/storage_service.dart';
import '../session/editor_session.dart';
import '../session/editor_ui.dart';
import '../session/open_workspace.dart';
import '../state/editor_store.dart';
import '../state/notifier.dart';
import '../state/workspace.dart';
import '../state/workspace_route.dart';
import 'connection_words.dart';
import 'matter.dart';
import 'problem_count.dart';
import 'saved_state.dart';

export 'matter.dart';
export 'problem_count.dart';

/// Everything that needs attention, in one place. The notice strip, the
/// footer, the toolbar and the marks on rows read it, so a fact is written
/// once.
///
/// It looks again after every change of what it hears, once per turn of the
/// event loop, and only tells its listeners when something they could show is
/// different.
class Attention extends ChangeNotifier {
  Attention(this._session) {
    _session
      ..addListener(_sessionChanged)
      ..ui.addListener(_changed);
    _sessionChanged();
  }

  final EditorSession _session;

  /// Ranked, one per id.
  List<Matter> get matters => _read().matters;
  SavedState get saved => _read().saved;
  ProblemCount get problems => _read().problems;

  /// Whether [problems] still grows, because some documents were not checked
  /// yet.
  bool get checking => _read().checking;

  /// The connection in one word; null in the workspace of this browser.
  (String, WorkTone)? get connection => _read().connection;

  /// Null in the workspace of this browser.
  PublishOffer? get publish => _read().publish;

  /// Goes up when the marks of some row may be different.
  int get marksRevision => _read().marks;

  /// What the row of [documentId] says beside its problems.
  Set<DocMark> marksOf(String documentId) {
    final OpenWorkspace? open = _session.open;
    if (open == null) return const <DocMark>{};
    final SyncDocState? state = open.sync?.stateOf(documentId);
    return <DocMark>{
      if (_duplicates(open).contains(documentId)) DocMark.duplicate,
      if (state != null && state.needsChoice) DocMark.choice,
      if (state == SyncDocState.changedHere) DocMark.changed,
      if (state == SyncDocState.added) DocMark.added,
      if (open.drafts.has(documentId)) DocMark.draft,
    };
  }

  Set<String> _duplicateIds = const <String>{};
  int _duplicatesOf = -1;

  Set<String> _duplicates(OpenWorkspace open) {
    if (_duplicatesOf != open.workspace.contentRevision) {
      _duplicatesOf = open.workspace.contentRevision;
      _duplicateIds = <String>{
        for (final WorkspaceRuntimeIdConflict conflict
            in open.workspace.runtimeIdConflicts)
          for (final WorkspaceDoc document in conflict.documents) document.id,
      };
    }
    return _duplicateIds;
  }

  // --- hearing ------------------------------------------------------------------

  OpenWorkspace? _heard;
  List<Listenable> _sources = const <Listenable>[];
  bool _dirty = true;
  bool _planned = false;
  bool _gone = false;

  void _sessionChanged() {
    final OpenWorkspace? open = _session.open;
    if (!identical(open, _heard)) {
      for (final Listenable source in _sources) {
        source.removeListener(_changed);
      }
      _heard = open;
      _duplicatesOf = -1;
      _closed.clear();
      _countLost(false);
      _sources = open == null
          ? const <Listenable>[]
          : <Listenable>[
              open.store,
              open.workspace,
              open.images,
              open.drafts,
              open.problems,
              if (open.sync
                  case final EditorSyncController sync) ...<Listenable>[
                sync,
                sync.progressChanges,
              ],
            ];
      for (final Listenable source in _sources) {
        source.addListener(_changed);
      }
    }
    _changed();
  }

  void _changed() {
    _dirty = true;
    if (_planned || _gone) return;
    _planned = true;
    scheduleMicrotask(() {
      _planned = false;
      if (_gone || _read() == _told) return;
      _told = _seen;
      notifyListeners();
    });
  }

  _Seen _seen = const _Seen();

  /// What the listeners know. They hear of a change in the microtask and not
  /// from a reader, which may be a widget that is being built.
  _Seen _told = const _Seen();
  bool _reading = false;

  _Seen _read() {
    if (!_dirty || _reading) return _seen;
    _reading = true;
    _dirty = false;
    try {
      return _seen = _look(_seen);
    } finally {
      _reading = false;
    }
  }

  // --- looking --------------------------------------------------------------------

  /// Notices that somebody closed; they stay away while their cause lasts.
  final Set<String> _closed = <String>{};

  /// Pairings whose end was put aside for the day.
  final Map<String, DateTime> _expiryClosed = <String, DateTime>{};

  /// Counts from the moment the connection was gone, and has rung once that
  /// is too long.
  Timer? _lostTimer;

  /// How long a connection may be gone before a notice says so. Shorter breaks
  /// only change the word in the footer.
  static const Duration patience = Duration(seconds: 5);

  _Seen _look(_Seen before) {
    final OpenWorkspace? open = _session.open;
    final List<Matter> matters = <Matter>[
      ..._pageMatters(),
      if (open != null) ...<Matter>[
        ..._storageMatters(open),
        ..._documentMatters(open),
        if (open.sync case final EditorSyncController sync)
          ..._serverMatters(open, sync),
      ],
    ]..sort((Matter a, Matter b) => a.rank.index.compareTo(b.rank.index));
    if (open == null) return _Seen(matters: matters);
    final EditorSyncController? sync = open.sync;
    final EditorSyncStatus? status = sync == null ? null : _statusOf(sync);
    return _Seen(
      matters: List<Matter>.unmodifiable(matters),
      saved: SavedState.of(
        failed: _storageFailed(open),
        readOnly: open.waiting,
        saving: open.store.savesWork,
        notApplied: open.hasDraft,
        savedAt: open.store.lastSavedAt,
      ),
      problems: open.problems.total,
      checking: open.problems.checking,
      connection: status == null
          ? null
          : connectionWord(status, progress: sync?.progress),
      publish: sync == null
          ? null
          : PublishOffer.of(
              status: sync.status,
              changes: sync.pendingChangeCount,
              choices: sync.choiceCount,
              progress: sync.publishProgress,
            ),
      marks: Object.hash(
        open.workspace.contentRevision,
        open.drafts.revision,
        sync?.pendingChangeCount,
        sync?.choiceCount,
        status,
        open.problems.total,
      ),
    );
  }

  /// The server answered and does not want this page. One that refuses the
  /// address is asked again and again, so its status alone does not tell.
  static bool _refused(EditorSyncController sync) =>
      sync.status == EditorSyncStatus.refused ||
      sync.connectionStatus.problem?.code == 'origin-not-allowed';

  /// The state of the server as the frame says it. A server that did not
  /// answer is out of reach while it is asked again; its own status changes
  /// with every try.
  static EditorSyncStatus _statusOf(EditorSyncController sync) =>
      switch (sync.status) {
        _ when _refused(sync) => EditorSyncStatus.refused,
        EditorSyncStatus.connecting when sync.connectionStatus.attempt > 0 =>
          EditorSyncStatus.reconnecting,
        final EditorSyncStatus status => status,
      };

  WorkAction _exportAll() =>
      WorkAction(huiText('Export'), () => _session.dialogs.export(whole: true));

  bool get _pointsToAdvanced => switch (_session.open) {
    final OpenWorkspace open => EmptyEditor.pointsToAdvanced(_session, open),
    null => false,
  };

  // What is true on every place.
  List<Matter> _pageMatters() => <Matter>[
    if (_session.linkProblem case final String text)
      Matter(
        id: 'link',
        rank: MatterRank.note,
        text: text,
        dismiss: _session.dismissLinkProblem,
      ),
    // The empty middle says it when nothing else can be open.
    if (_session.arrival case final arrival? when !_pointsToAdvanced)
      Matter(
        id: 'arrival',
        rank: MatterRank.note,
        text: arrival.message,
        actions: <WorkAction>[
          WorkAction(
            huiText('Switch to Advanced'),
            () => _session.showInAdvanced(arrival.landing),
          ),
        ],
        dismiss: _session.dismissArrival,
      ),
  ];

  bool _storageFailed(OpenWorkspace open) =>
      !open.waiting &&
      (open.workspace.requiresReload ||
          open.workspace.isLoadProtected ||
          open.workspace.lastError != null &&
              open.workspace.hasUnsavedChanges ||
          open.workspace.quotaExceeded);

  List<Matter> _storageMatters(OpenWorkspace open) {
    if (open.waiting) {
      return <Matter>[
        Matter(
          id: 'other-tab',
          rank: MatterRank.choice,
          text: huiText('Open in another tab. Here it can only be read.'),
          actions: <WorkAction>[
            WorkAction(huiText('Edit here'), _session.editHere),
          ],
        ),
      ];
    }
    final Workspace workspace = open.workspace;
    if (workspace.requiresReload) {
      return <Matter>[
        Matter(
          id: 'moved-on',
          rank: MatterRank.stopped,
          text: huiText(
            'This workspace changed in another tab. Nothing is saved here any more.',
          ),
          actions: <WorkAction>[
            _exportAll(),
            WorkAction(huiText('Reload'), () => unawaited(_session.reload())),
          ],
        ),
      ];
    }
    if (workspace.isLoadProtected) {
      return <Matter>[
        Matter(
          id: 'damaged',
          rank: MatterRank.stopped,
          text:
              workspace.lastError ??
              huiText('The saved workspace could not be read.'),
          actions: <WorkAction>[
            _exportAll(),
            WorkAction(huiText('Import'), _session.dialogs.import),
          ],
        ),
      ];
    }
    if (_storageFailed(open)) {
      return <Matter>[
        Matter(
          id: 'not-saved',
          rank: MatterRank.stopped,
          text: workspace.quotaExceeded || workspace.lastError == null
              ? huiText(
                  'Browser storage is full, so this change was not saved.',
                )
              : workspace.lastError!,
          actions: <WorkAction>[
            WorkAction(
              huiText('Try again'),
              () => unawaited(open.store.retryAutosave()),
            ),
            _exportAll(),
          ],
        ),
      ];
    }
    final int percent = _storagePercent(open);
    if (percent < 80) _closed.remove('storage');
    return <Matter>[
      if (percent >= 80 && !_closed.contains('storage'))
        Matter(
          id: 'storage',
          rank: MatterRank.soon,
          text: huiText(
            'Browser storage is {percent} percent full.',
            <String, Object?>{'percent': percent},
          ),
          actions: <WorkAction>[
            WorkAction(huiText('Show images'), _session.dialogs.images),
          ],
          dismiss: () => _close('storage'),
        ),
      if (workspace.lastError case final String repaired
          when !_closed.contains('repaired'))
        Matter(
          id: 'repaired',
          rank: MatterRank.note,
          text: repaired,
          dismiss: () => _close('repaired'),
        ),
    ];
  }

  int _percent = 0;
  int _measuredAt = -1;
  DateTime _measured = DateTime.fromMillisecondsSinceEpoch(0);

  /// Reads all of localStorage, so it only looks after something was written
  /// and at most every ten seconds.
  int _storagePercent(OpenWorkspace open) {
    final int written = Object.hash(
      open.workspace.persistedRevision,
      open.images.images.length,
    );
    final DateTime now = DateTime.now();
    if (written == _measuredAt ||
        now.difference(_measured) < const Duration(seconds: 10)) {
      return _percent;
    }
    _measuredAt = written;
    _measured = now;
    return _percent =
        (StorageService.estimateUsageBytes() *
                100 /
                StorageService.approximateQuotaBytes)
            .floor();
  }

  List<Matter> _documentMatters(OpenWorkspace open) {
    final String? id = open.workspace.activeId;
    final String? rescued = open.workspace.rescuedDocumentId;
    final WorkspaceDoc? brought = open.workspace.byId(rescued);
    return <Matter>[
      if (id != null && open.draftIsStale)
        Matter(
          id: 'draft:$id',
          rank: MatterRank.choice,
          text: huiText(
            '{name} changed while its text was not applied.',
            <String, Object?>{'name': open.workspace.active!.title},
          ),
          actions: <WorkAction>[
            WorkAction(
              huiText('Keep mine'),
              () => open.drafts.rebase(id, open.store.codeText),
            ),
            WorkAction(huiText('Load it'), () => revertCode(_session)),
          ],
        ),
      if (brought != null && !_closed.contains('rescued'))
        Matter(
          id: 'rescued',
          rank: MatterRank.note,
          text: huiText(
            'The last change to {name} was brought back.',
            <String, Object?>{'name': brought.title},
          ),
          dismiss: () => _close('rescued'),
        ),
    ];
  }

  List<Matter> _serverMatters(OpenWorkspace open, EditorSyncController sync) {
    final Map<String, Object?> server = <String, Object?>{
      'server': sync.serverName,
    };
    final EditorSyncStatus status = _statusOf(sync);
    final ErrorCopy? problem = sync.connectionStatus.problem;
    final bool taken = problem?.code == 'replaced';
    final bool refused = !taken && status == EditorSyncStatus.refused;
    final bool lost =
        !taken &&
        !refused &&
        (status == EditorSyncStatus.reconnecting ||
            status == EditorSyncStatus.offline);
    _countLost(lost);
    final int choices = sync.choiceCount;
    // Whoever pairs it again knows, and its page says the rest.
    final bool pairsAgain =
        _session.place == Place.pair && _session.pairServerId == sync.serverId;
    return <Matter>[
      if (status == EditorSyncStatus.ended && !pairsAgain)
        Matter(
          id: 'pairing',
          rank: MatterRank.refused,
          text: huiText('The pairing with {server} ended.', server),
          actions: <WorkAction>[_pairAgain(sync.serverId)],
        ),
      if (refused && !pairsAgain)
        Matter(
          id: 'refused',
          rank: MatterRank.refused,
          text: problem?.text ?? sync.statusDetail,
          actions: <WorkAction>[
            if (problem?.code == 'origin-not-allowed')
              WorkAction(
                huiText('Copy the address to allow'),
                () => unawaited(_session.copy(_session.host.page.origin)),
              )
            else
              _pairAgain(sync.serverId),
          ],
        ),
      if (sync.refusal case final SyncRefusal refusal)
        Matter(
          id: 'rejected',
          rank: MatterRank.refused,
          text: huiPlural(
            'attention.refused',
            refusal.total,
            oneEnglish: 'The server refused {refused} of {count} change.',
            otherEnglish: 'The server refused {refused} of {count} changes.',
            arguments: <String, Object?>{'refused': refusal.refused},
          ),
          actions: <WorkAction>[
            if (!_changesShown) _toChanges(huiText('Show changes')),
          ],
        ),
      if (choices > 0 && !_changesShown) _choiceMatter(open, sync, choices),
      if (taken)
        Matter(
          id: 'connection-taken',
          rank: MatterRank.waiting,
          text: huiText('Another tab uses the connection to {server}.', server),
          actions: <WorkAction>[
            WorkAction(huiText('Connect here'), sync.reconnect),
          ],
        ),
      if (lost && _lostLongEnough)
        Matter(
          id: 'unreachable',
          rank: MatterRank.waiting,
          text: huiText('{server} does not answer. Changes stay here.', server),
          actions: <WorkAction>[WorkAction(huiText('Try now'), sync.reconnect)],
        ),
      if (!sync.keepsState && sync.pendingChangeCount > 0)
        Matter(
          id: 'state-not-kept',
          rank: MatterRank.waiting,
          text: huiText(
            'This browser does not keep the state of {server}. Publish before you reload.',
            server,
          ),
          actions: <WorkAction>[
            WorkAction(huiText('Publish'), () => unawaited(sync.publish())),
          ],
        ),
      if (sync.daysLeft case final int days
          when status != EditorSyncStatus.ended &&
              !pairsAgain &&
              _expiryIsOpen(sync.serverId))
        Matter(
          id: 'expiry',
          rank: MatterRank.soon,
          text: huiPlural(
            'attention.pairing_ends',
            days,
            oneEnglish: 'The pairing with {server} ends in {count} day unless it is used.',
            otherEnglish: 'The pairing with {server} ends in {count} days unless it is used.',
            arguments: server,
          ),
          actions: <WorkAction>[_pairAgain(sync.serverId)],
          dismiss: () {
            _expiryClosed[sync.serverId] = DateTime.now();
            _changed();
          },
        ),
    ];
  }

  WorkAction _pairAgain(String serverId) => WorkAction(
    huiText('Pair again'),
    () => _session.go(pairAgainHash(serverId)),
  );

  /// Changes asks by itself while it is on the screen.
  bool get _changesShown =>
      _session.ui.sideShown && _session.ui.side == SideTab.changes;

  WorkAction _toChanges(String label) => WorkAction(label, () {
    _session.ui.showTab(SideTab.changes);
    _session.catchFocus(Places.side, inside: true);
  });

  /// One document asks by itself when it is open; several are a count.
  Matter _choiceMatter(
    OpenWorkspace open,
    EditorSyncController sync,
    int choices,
  ) {
    final WorkspaceDoc? active = open.workspace.active;
    final bool ofActive =
        active != null && (sync.stateOf(active.id)?.needsChoice ?? false);
    return Matter(
      id: ofActive ? 'choice:${active.id}' : 'choice',
      rank: MatterRank.choice,
      text: ofActive
          ? huiText('{name} changed on the server too.', <String, Object?>{
              'name': active.title,
            })
          : huiPlural(
              'attention.choices',
              choices,
              oneEnglish: '{count} document needs a choice.',
              otherEnglish: '{count} documents need a choice.',
            ),
      actions: <WorkAction>[_toChanges(huiText('Choose'))],
    );
  }

  /// Takes the server's copy of [change], with Undo.
  Future<void> useServerCopy(SyncChange change) async {
    final EditorSyncController? sync = _session.open?.sync;
    if (sync == null) return;
    final String? failure = await sync.useServer(change.key);
    if (_gone) return;
    if (failure != null) {
      _session.messages.problem(failure, slot: 'server-copy');
      return;
    }
    _session.messages.undoWhile(
      huiText('{name} is the server copy now', <String, Object?>{
        'name': change.name,
      }),
      () => sync.undoServerCopy(change.key),
      on: Together(<Listenable>[sync.store, sync.images]),
      holds: () => sync.canUndoServerCopy(change.key),
      slot: 'server-copy',
    );
  }

  bool get _lostLongEnough => _lostTimer?.isActive == false;

  void _countLost(bool lost) {
    if (lost) {
      _lostTimer ??= Timer(patience, _changed);
    } else {
      _lostTimer?.cancel();
      _lostTimer = null;
    }
  }

  bool _expiryIsOpen(String serverId) {
    final DateTime? closed = _expiryClosed[serverId];
    if (closed == null) return true;
    final DateTime now = DateTime.now();
    return closed.year != now.year ||
        closed.month != now.month ||
        closed.day != now.day;
  }

  void _close(String id) {
    _closed.add(id);
    _changed();
  }

  /// The page that the connection word in the footer opens.
  void showServer() => _session.dialogs.settings(SettingsPage.servers);

  @override
  void dispose() {
    _gone = true;
    _lostTimer?.cancel();
    for (final Listenable source in _sources) {
      source.removeListener(_changed);
    }
    _session
      ..removeListener(_sessionChanged)
      ..ui.removeListener(_changed);
    super.dispose();
  }
}

/// What was found, compared as a whole to know whether to tell anybody.
final class _Seen {
  const _Seen({
    this.matters = const <Matter>[],
    this.saved = const SavedState(SavedKind.saved),
    this.problems = ProblemCount.none,
    this.checking = false,
    this.connection,
    this.publish,
    this.marks = 0,
  });

  final List<Matter> matters;
  final SavedState saved;
  final ProblemCount problems;
  final bool checking;
  final (String, WorkTone)? connection;
  final PublishOffer? publish;
  final int marks;

  @override
  bool operator ==(Object other) {
    if (other is! _Seen ||
        other.saved != saved ||
        other.problems != problems ||
        other.checking != checking ||
        other.connection != connection ||
        other.publish != publish ||
        other.marks != marks ||
        other.matters.length != matters.length) {
      return false;
    }
    for (int index = 0; index < matters.length; index++) {
      if (other.matters[index] != matters[index]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    saved,
    problems,
    checking,
    connection,
    publish,
    marks,
    matters.length,
  );
}
