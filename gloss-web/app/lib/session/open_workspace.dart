import '../code/code_drafts.dart';
import '../l10n/hui_localizations.dart';
import '../problems/problem_index.dart';
import '../property/document_editor.dart';
import '../services/editor_sync_controller.dart';
import '../services/image_library.dart';
import '../services/server/server_profiles.dart' show KeyValueStore;
import '../state/editor_store.dart';
import '../state/notifier.dart';
import '../state/workspace.dart';

/// One workspace while it is open: the one of this browser, or the copy of a
/// paired server's.
final class OpenWorkspace {
  OpenWorkspace({
    required this.workspace,
    required this.images,
    required this.store,
    required KeyValueStore ofTab,
    this.serverId,
    this.sync,
  }) : document = StoreDocument(store),
       drafts = CodeDrafts((
         store: ofTab,
         key: 'gloss.code.${workspace.key}',
       ), (String id) => workspace.byId(id) != null) {
    problems = ProblemIndex(this);
    _document = workspace.activeId;
    workspace.addListener(_followDocument);
  }

  final EditorStore store;
  final Workspace workspace;
  final ImageLibrary images;

  /// Null for the workspace of this browser.
  final String? serverId;
  final EditorSyncController? sync;
  final DocumentEditor document;
  final CodeDrafts drafts;
  late final ProblemIndex problems;

  /// Whether another tab edits it. Everything can be looked at then.
  bool waiting = false;

  /// Whether the page has not heard yet if another tab edits it. Nothing is
  /// written until then.
  bool asking = false;

  /// Whether nothing can be written: another tab edits it, or the browser
  /// refuses the storage.
  bool get readOnly => waiting || !asking && !workspace.canWrite;

  /// Whether the open document cannot be changed. That is also so while a
  /// presets document that it names cannot be read.
  bool get locked => readOnly || store.presetFailure != null;

  bool get isServer => serverId != null;

  /// The name of its lock between the tabs.
  String get lockName => workspace.key;

  /// What the toolbar calls it.
  String get name => sync?.serverName ?? huiText('This browser');

  // --- the document before ----------------------------------------------------

  String? _document;
  final List<String> _trail = <String>[];
  bool _goingBack = false;

  void _followDocument() {
    final String? next = workspace.activeId;
    if (next == _document) return;
    final String? before = _document;
    if (!_goingBack && before != null) {
      _trail
        ..remove(before)
        ..add(before);
      if (_trail.length > 32) _trail.removeAt(0);
    }
    _document = next;
  }

  /// Whether the mode of the editor lists a document. Only those can be gone
  /// back to.
  bool Function(WorkspaceDoc document) lists = _all;
  static bool _all(WorkspaceDoc document) => true;

  /// The document that was open before this one and still exists.
  WorkspaceDoc? get previous {
    for (final String id in _trail.reversed) {
      final WorkspaceDoc? document = workspace.byId(id);
      if (document != null && id != workspace.activeId && lists(document)) {
        return document;
      }
    }
    return null;
  }

  void goBack() {
    final WorkspaceDoc? target = previous;
    if (target == null) return;
    _goingBack = true;
    try {
      store.openDocument(target.id);
    } finally {
      _goingBack = false;
    }
    _trail.remove(target.id);
  }

  // --- the text of the document -------------------------------------------------

  /// Text in Code that was not applied to the open document.
  bool get hasDraft => drafts.has(workspace.activeId ?? '');

  /// Whether the document changed since that text was started.
  bool get draftIsStale {
    final String? id = workspace.activeId;
    return id != null && drafts.has(id) && drafts.isStale(id, store.codeText);
  }

  /// Puts the typed text into the document. False when it cannot be read; the
  /// reason is `store.codeError` then, and the text stays.
  bool applyDraft() {
    final String? id = workspace.activeId;
    final String? text = id == null ? null : drafts.peek(id);
    if (id == null || text == null) return true;
    if (!store.applyCode(text)) return false;
    drafts.drop(id);
    return true;
  }

  void revertDraft() {
    final String? id = workspace.activeId;
    if (id == null) return;
    drafts.drop(id);
    store.clearCodeError();
  }

  /// Everything a pane of this workspace can be drawn from.
  late final List<Listenable> all = List<Listenable>.unmodifiable(<Listenable>[
    store,
    images,
    drafts,
    ?sync,
  ]);

  void dispose() {
    workspace.removeListener(_followDocument);
    problems.dispose();
    drafts.dispose();
    sync?.dispose();
    store.dispose();
  }
}
