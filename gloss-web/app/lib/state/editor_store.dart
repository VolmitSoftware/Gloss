/// The editor's single source of truth.
///
/// Every document change goes through [EditorStore.mutate], which snapshots the
/// document, runs the mutation, revalidates, schedules the workspace autosave
/// and notifies listeners. Nothing else is allowed to write the menu, which is
/// what keeps undo, validation and persistence in lockstep.
///
/// The store is DOM-free so it can be exercised on the VM: storage arrives as
/// injected functions and user-facing messages go to [EditorStore.onError] /
/// [EditorStore.onInfo] sinks that the shell wires to the toast stack.
library;

import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;

import '../config/defaults.dart';
import '../config/gloss_templates.dart';
import '../doctype/doctype.dart';
import '../host/chat_filters.dart';
import '../logic/advanced_notice.dart' show ArrivedDocument;
import '../logic/authored_source.dart';
import '../logic/canvas_scene.dart';
import '../logic/document_presets.dart';
import '../logic/gloss_text.dart';
import '../logic/text/glyph_sheet.dart';
import '../logic/validation.dart';
import '../logic/preview_card_edit.dart' show PreviewCardView;
import '../logic/preview_sim_controls.dart';
import '../logic/viewport_math.dart' show CanvasTransform;
import '../l10n/hui_localizations.dart';
import '../l10n/words.dart';
import '../model/model.dart';
import '../model/runtime_panel_definition.dart';
import '../services/catalogs.dart';
import '../services/editor_sync.dart' show editorSyncPanelDefinitionProblem;
import '../services/image_library.dart';
import '../stage/world_controller.dart' show WorldView;
import 'document_reading.dart';
import 'notifier.dart';
import 'undo_stack.dart';
import 'workspace.dart';
import 'workspace_panel.dart';
import 'workspace_bundle.dart';

part 'editor_store_writes.dart';

part 'store/preview_settings.dart';
part 'store/open_document.dart';
part 'store/documents.dart';
part 'store/components.dart';
part 'store/imports.dart';
part 'store/code.dart';
part 'store/history_words.dart';
part 'store/selection.dart';
part 'store/names.dart';
part 'store/changes.dart';
part 'store/adoption.dart';
part 'store/outside_changes.dart';
part 'store/preferences.dart';
part 'store/readings.dart';
part 'store/shared_texts.dart';
part 'store/snapshots.dart';

/// The tabs of a document: Design, Properties, Play and Code. The names are
/// stored per kind, so they keep the words of the older editor.
enum EditorView { visual, properties, preview, code }

/// How the library groups its documents.
enum LibraryOrder { kinds, folders }

/// What stands behind the menu of the canvas.
enum HuiBackdropMode { sky, dark, checker }

typedef EditorMessageSink = void Function(String message);

/// The documents an import wrote, with the kinds they hold now, and its
/// note (null when the result is already on screen).
typedef EditorImportSink = void Function(
  List<ArrivedDocument> documents,
  String? message,
);

class EditorStore extends ChangeNotifier implements DocumentStateView {
  EditorStore({
    Workspace? workspace,
    HuiCatalogs? catalogs,
    this._images,
    this.autosaveDelay = const Duration(milliseconds: 500),
    this.seedDocument = true,
    this.filters = const NoChatFilters(),
    bool autoLoad = true,
  }) : workspace = workspace ?? Workspace(),
       _catalogs = catalogs ?? HuiCatalogs.empty() {
    _images?.addListener(_onImagesChanged);
    this.workspace.addListener(_onWorkspaceChanged);
    // The controller's own notifications are simulation state, not document
    // state: they must repaint the preview-card surface exactly like any
    // other store notification, but must never touch `previewRevision`,
    // undo, dirty tracking or autosave. Forwarding into `_notify` gives
    // every existing `store.addListener` call site that for free.
    previewSim.addListener(_notify);
    _menu = createDefaultMenu();
    _keepWorkspaceEmpty = this.workspace.read(emptyWorkspaceKey) == 'true';
    if (autoLoad) {
      _loadPreferences();
      _adoptActiveDocument();
    } else {
      _refreshIssues();
    }
  }

  /// Preview and canvas flags, persisted separately from the documents so a
  /// corrupt preference blob can never take the menus down with it.
  static const String preferencesKey = 'gloss.prefs.v1';
  static const String emptyWorkspaceKey = 'gloss.empty-workspace.v1';

  final Workspace workspace;

  /// Debounce window for the workspace autosave.
  final Duration autosaveDelay;

  /// An empty workspace starts with a menu to edit. A server's workspace
  /// holds only the server's documents, so it starts empty instead.
  final bool seedDocument;

  @override
  final ChatFilters filters;

  /// Routed to the toast stack by the shell.
  EditorMessageSink? onError;
  EditorMessageSink? onInfo;

  /// Where imports land, so Simple can say when only Advanced lists them.
  /// Unset, an import's note goes to [onInfo].
  EditorImportSink? onImported;

  late HuiMenu _menu;
  String _menuId = huiDefaultMenuId;

  /// Which model [_menu]/[_previewDoc] the active document actually holds,
  /// as the adapter that owns the kind's behavior. Every menu-editing method
  /// below (`mutate`, `replaceMenu`) requires the menu type and is a
  /// documented no-op otherwise; the container-preview document has its own
  /// write path ([mutatePreview]) with the same undo, autosave and
  /// notification mechanics. Menus are entirely unaffected: this field starts
  /// and stays at [DocumentTypes.menu] unless another document kind is
  /// explicitly opened, created or imported.
  DocumentTypeAdapter _docType = DocumentTypes.menu;

  /// The active container-preview document, or null while another kind is
  /// open. Always written through [_setPreviewDoc].
  HuiPreviewDoc? _previewDoc;

  /// The active Gloss document (hologram, animation or scoreboard model), or
  /// null while another kind is open. Always written through [_setGlossDoc].
  GlossDoc? _glossDoc;
  DocumentPresets _activePresets = DocumentPresets.empty;
  AuthoredSource? _authored;

  /// The text of a document that cannot be read. It stays as it is until
  /// somebody puts another one in its place in Code.
  String? _unreadText;

  /// What is wrong with the presets, and what with the file itself.
  String Function()? _presetFailure;
  UnreadReason? _unread;
  String? _panelCacheSource;
  DocumentPresets? _panelCachePresets;
  WorkspacePanelDecodeResult? _panelCache;

  /// Bumped on every change to [_glossDoc] — the Gloss surfaces' memo key,
  /// the exact counterpart of [_previewRevision].
  int _glossRevision = 0;

  /// Bumped on every change to [_previewDoc], whether it was swapped wholesale
  /// or edited in place.
  int _previewRevision = 0;

  /// Fit requests per document id: an import, a template or a randomize asks
  /// the pan-and-zoom stages to frame that document again.
  final Map<String, int> _canvasFitRequests = <String, int>{};

  /// Cameras the user set by hand on the menu canvas, per document id. They
  /// outlive the canvas, so a document keeps its zoom across switches; a fit
  /// request forgets them.
  final Map<String, CanvasTransform> canvasCameras =
      <String, CanvasTransform>{};

  /// The same for the container card.
  final Map<String, PreviewCardView> cardCameras = <String, PreviewCardView>{};

  /// The same for the 3D stages (moved away from their home framing).
  final Map<String, WorldView> worldCameras = <String, WorldView>{};

  /// The one [PreviewSim] the preview-card viewport and the simulation panel
  /// (task E8) share — see [PreviewSimController]'s own doc comment for why
  /// it lives here rather than inside either widget. Its notifications are
  /// simulation state, deliberately kept OFF [_previewRevision]: a pinned
  /// override or a tick must repaint the card without marking the document
  /// dirty, without an undo step, and without invalidating the viewport's
  /// revision-keyed memo of the document's own category/vars resolution.
  final PreviewSimController previewSim = PreviewSimController();

  /// Index into `previewDoc.elements` of the selected element, or null.
  ///
  /// Deliberately separate from [_selection]: a preview element has no id to
  /// address it by — the format identifies elements by position alone — so the
  /// two selection models cannot share a representation. Only one of them is
  /// ever meaningful, decided by [_docKind].
  int? _previewSelection;

  /// Insertion-ordered: the LAST id is the primary, which is what every
  /// single-select call site reads through [selectedId].
  final Set<String> _selection = <String>{};
  late final Set<String> _selectionView = UnmodifiableSetView<String>(
    _selection,
  );
  EditorView _view = EditorView.visual;

  /// The mode each kind was last left in. One remembered view per kind, not
  /// one for the whole editor: the code view a scoreboard was left in has
  /// nothing to say about the menu opened after it, and a single global
  /// preference made every document switch feel like it moved the furniture.
  final Map<WorkspaceDocKind, EditorView> _viewByKind =
      <WorkspaceDocKind, EditorView>{};

  LibraryOrder _library = LibraryOrder.kinds;

  /// The look of a menu whose components are edited, null for the menu's own.
  String? _lookId;
  double _previewUiScale = 1;
  bool _showHitboxes = false;
  bool _showAnchors = true;
  bool? _showNames;
  bool _showGrid = true;
  bool _snapToGrid = true;
  bool _trueRender = false;
  double _gridSize = 0.05;
  HuiBackdropMode _backdrop = HuiBackdropMode.sky;
  bool _animationsPlaying = true;
  final Map<String, bool> _togglePreviewState = <String, bool>{};

  bool _previewShowPlanes = false;
  bool _previewShowNormals = false;
  bool _previewShowAnchors = false;
  bool _previewShowCenter = false;
  bool _previewShowDistanceSphere = false;

  List<HuiIssue> _issues = const <HuiIssue>[];

  /// Validation resolves the same scene the canvas does, so it needs the same
  /// memos: without them every keystroke re-parses every label and re-scans
  /// every decoded image.
  final McTextCache _textCache = McTextCache();
  final ImageCharCache _charCache = ImageCharCache();
  final UndoStack _undo = UndoStack();

  /// The steps of documents that are not open, by document id.
  final Map<String, _KeptSteps> _kept = <String, _KeptSteps>{};
  HuiCatalogs _catalogs;
  final ImageLibrary? _images;

  Timer? _autosaveTimer;
  bool _documentDirty = false;
  bool _documentPersistedInWorkspace = false;
  bool _preferencesDirty = false;
  DateTime? _lastSavedAt;
  bool _dragActive = false;
  bool _dragPushed = false;
  String? _coalesceLabel;
  DateTime? _coalesceAt;
  bool _disposed = false;

  bool _keepWorkspaceEmpty = false;
  String Function()? _lastError;
  String Function()? _codeError;
  int _documentRevision = 0;

  /// One more on every change of the open document and with every other
  /// document that is opened: the key of what is kept about it.
  int get documentRevision => _documentRevision;
  int _jsonRevision = -1;
  Map<String, Object?> _json = const <String, Object?>{};
  int _authoredRevision = -1;
  Map<String, Object?> _authoredMap = const <String, Object?>{};
  int? _pendingDocumentRevision;
  int? _pendingWorkspaceRevision;

  // --- document -------------------------------------------------------------

  /// Read-only handle on the document. Write through [mutate] so the change is
  /// undoable, validated and saved. Meaningless while [isPreviewDoc] is true —
  /// still a valid, harmless [HuiMenu] (never null), just not the active
  /// document.
  @override
  HuiMenu get menu => _menu;

  /// The active menu's components, and empty for every other kind — a
  /// hologram has no components, and answering with a menu's would be a list
  /// of things the open document does not contain.
  List<HuiComponent> get components =>
      isMenuDoc ? _menu.components : const <HuiComponent>[];

  /// The adapter owning the active document kind's behavior.
  DocumentTypeAdapter get docType => _docType;

  /// Which model the active document holds.
  WorkspaceDocKind get docKind => _docType.kind;

  bool get isMenuDoc => identical(_docType, DocumentTypes.menu);

  bool get hasActiveDocument => workspace.active != null;

  bool get isPreviewDoc => identical(_docType, DocumentTypes.containerPreview);

  bool get isPanelDoc => identical(_docType, DocumentTypes.panel);

  bool get canTransferDocument => hasActiveDocument && _docType.transferable;

  @override
  WorkspacePanelData? get panelDoc => activePanel?.data;

  /// The active container-preview document, or null while [isPreviewDoc] is
  /// false.
  @override
  HuiPreviewDoc? get previewDoc => _previewDoc;

  /// The active Gloss document, or null while [isGlossDoc] is false.
  @override
  GlossDoc? get glossDoc => _glossDoc;

  /// Whether the active document is one of the Gloss kinds.
  bool get isGlossDoc => _docType is GlossDocumentTypeAdapter;

  /// The active hologram, or null while another kind is open.
  GlossNamesCatalog? _namesCache;
  GlyphSheet? _glyphCache;

  /// Monotonic counter over every change to [glossDoc] — an edit, an undo, a
  /// code commit, an import, a document switch.
  int get glossRevision => _glossRevision;

  /// The one place [_glossDoc] is assigned, so no swap can be made without
  /// the revision moving with it.
  void _setGlossDoc(GlossDoc? doc) {
    _glossDoc = doc;
    _glossRevision++;
  }

  /// Monotonic counter over every change to [previewDoc] — an edit, an undo, a
  /// code commit, an import, a document switch.
  ///
  /// The card surface rebuilds its scene on every simulation tick but derives
  /// its simulated category, its variant `vars` (which compiles a RegExp per
  /// glob) and its animation gate from the DOCUMENT, which changes far more
  /// rarely. Those three are memoized against this, so a steady frame does none
  /// of that work. A revision, not a hash: the model is mutable and edited in
  /// place, so identity proves nothing and hashing it every frame would cost
  /// more than it saved.
  int get previewRevision => _previewRevision;

  /// The active document's fit request count.
  int get canvasFitRequest => _canvasFitRequests[workspace.activeId] ?? 0;

  /// Asks the menu canvas or the container card to frame the active document
  /// again, forgetting a camera set by hand.
  void requestCanvasFit() {
    if (!isMenuDoc && !isPreviewDoc) return;
    final String? id = workspace.activeId;
    if (id == null) return;
    _canvasFitRequests[id] = canvasFitRequest + 1;
    canvasCameras.remove(id);
    cardCameras.remove(id);
    _notify();
  }

  /// The one place [_previewDoc] is assigned, so no swap can be made without
  /// the revision moving with it.
  void _setPreviewDoc(HuiPreviewDoc? doc) {
    _previewDoc = doc;
    _previewRevision++;
  }

  /// Every write path below (`mutate`, `replaceMenu`, `applyCode`) requires
  /// this to keep the guarantee that [_menu] is really the live document.
  bool get _menuWritable =>
      hasActiveDocument && isMenuDoc && _unreadText == null;

  // --- view state -----------------------------------------------------------

  EditorView get view => _view;

  /// Rejects a view the active document cannot serve, landing on its first
  /// one instead. The accepted view becomes this kind's remembered one.
  set view(EditorView value) {
    final EditorView next = supportsView(value) ? value : availableViews.first;
    _viewByKind[_docType.kind] = next;
    if (_view == next) {
      _preferencesDirty = true;
      _scheduleSave();
      return;
    }
    _view = next;
    _savePreference();
  }

  /// The views the active document kind can enter, in switcher order. First
  /// entry is that kind's default.
  List<EditorView> get availableViews => <EditorView>[
    for (final EditorView view in EditorView.values)
      if (supportsView(view)) view,
  ];

  /// A flow map has a file, and something to press, only while a world panel
  /// is linked to it.
  bool supportsView(EditorView view) =>
      _docType.supportsView(view) ||
      (view == EditorView.code || view == EditorView.preview) &&
          panelDoc?.runtimeBoard != null;

  LibraryOrder get library => _library;

  set library(LibraryOrder value) {
    if (_library == value) return;
    _library = value;
    _savePreference();
  }

  /// Called after every document adoption: the new kind gets the view it was
  /// last left in, coerced to one it can actually serve.
  void _coerceView() {
    final EditorView remembered = _viewByKind[_docType.kind] ?? _view;
    final EditorView next = supportsView(remembered)
        ? remembered
        : availableViews.first;
    _viewByKind[_docType.kind] = next;
    if (_view == next) return;
    _view = next;
    // No `_savePreference`: every caller notifies once it has finished
    // adopting, and a second notification mid-adoption would rebuild the shell
    // against a half-swapped document.
    _preferencesDirty = true;
    _scheduleSave();
  }

  // --- validation -----------------------------------------------------------

  List<HuiIssue> get issues => _issues;

  bool get hasErrors => errorCount > 0;

  int get errorCount => _countSeverity(HuiSeverity.error);

  int get warningCount => _countSeverity(HuiSeverity.warning);

  int get infoCount => _countSeverity(HuiSeverity.info);

  @override
  HuiCatalogs get catalogs => _catalogs;

  @override
  ImageLibrary? get images => _images;

  /// Swaps in the catalogs once they finish loading and re-runs validation.
  void setCatalogs(HuiCatalogs value) {
    _catalogs = value;
    // The emoji resolver folds the catalog in, so its memo dies with the old
    // catalog snapshot.
    _emojiCache = null;
    _namesCache = null;
    _glyphCache = null;
    _refreshIssues();
    _notify();
  }

  /// Recomputes [_issues] against whichever document is active. The active
  /// kind's adapter never throws, so every call site can run this
  /// unconditionally.
  void _refreshIssues() {
    _issues = switch ((_unread, _presetFailure)) {
      (final UnreadReason unread, _) => <HuiIssue>[unread.issue],
      (_, final String Function() failure) => <HuiIssue>[
        HuiIssue(
          severity: HuiSeverity.error,
          path: 'preset',
          message: failure(),
        ),
      ],
      _ => _docType.validate(this),
    };
  }

  // --- history --------------------------------------------------------------

  UndoStack get undo => _undo;

  bool get canUndo => _undo.canUndo;

  bool get canRedo => _undo.canRedo;

  /// The step that [performUndo] would take back. Every step is an object of
  /// its own.
  UndoEntry? get lastStep => _undo.last;

  /// Decoded animation documents by runtime id, rebuilt lazily after any
  /// workspace or Gloss-document change. An unreadable document maps to null
  /// so it is only decoded once per generation.
  Map<String, GlossAnimationDoc?>? _animationCache;

  late final GlossAnimationResolver _workspaceAnimations =
      _StoreAnimationResolver(this);

  /// The workspace's animation documents, resolved for `|animation.<id>|`
  /// rendering and reference validation. Before the animation kind exists in
  /// the registry this resolves nothing.
  @override
  GlossAnimationResolver get workspaceAnimations => _workspaceAnimations;

  /// Merged emoji entries, rebuilt lazily after any workspace, Gloss-document
  /// or catalog change: the shipped catalog first, workspace emoji documents
  /// layered over it by id.
  List<GlossEmojiEntry>? _emojiCache;

  late final GlossEmojiResolver _workspaceEmoji = _StoreEmojiResolver(this);

  /// The emoji available to text rendering: shipped catalog entries with the
  /// workspace's emoji documents overriding by id, sorted the way
  /// `EmojiService.rebuild` sorts.
  @override
  GlossEmojiResolver get workspaceEmoji => _workspaceEmoji;

  // --- preview element list operations ---------------------------------

  /// Canvas drags call [beginDrag] on pointer down and [endDrag] on pointer up
  /// so the whole gesture collapses into a single undo step.
  void beginDrag() {
    _dragActive = true;
    _dragPushed = false;
    _clearCoalesce();
  }

  void endDrag() {
    _dragActive = false;
    _dragPushed = false;
    _clearCoalesce();
  }

  bool performUndo() {
    if (!_docType.undoable) return false;
    _clearCoalesce();
    final String? restored = _undo.undo(_snapshot());
    if (restored == null) return false;
    return _applySnapshot(restored);
  }

  bool performRedo() {
    if (!_docType.undoable) return false;
    _clearCoalesce();
    final String? restored = _undo.redo(_snapshot());
    if (restored == null) return false;
    return _applySnapshot(restored);
  }

  // --- documents ------------------------------------------------------------

  String? get lastError => _lastError?.call();

  void clearError() {
    if (_lastError == null) return;
    _lastError = null;
    _notify();
  }

  DateTime? get lastSavedAt => _lastSavedAt;

  bool get hasUnsavedChanges =>
      _documentDirty || _preferencesDirty || workspace.hasUnsavedChanges;

  /// Whether a change that somebody made is not in storage yet. Another tab
  /// or grid is no work.
  bool get savesWork => _documentDirty || workspace.savesContent;

  Future<bool> retryAutosave() async {
    final bool documentWasPending = _documentDirty;
    flushAutosave();
    if (!workspace.hasUnsavedChanges) return !hasUnsavedChanges;
    final bool saved = await workspace.retrySave();
    if (!saved) {
      _notify();
      return false;
    }
    if (documentWasPending && _documentPersistedInWorkspace) {
      _documentDirty = false;
      _documentPersistedInWorkspace = false;
    }
    _lastSavedAt = DateTime.now();
    _notify();
    return !hasUnsavedChanges;
  }

  /// Writes pending changes immediately. Called by the debounce timer, before a
  /// document switch, and on dispose.
  ///
  void flushAutosave({bool notify = true}) {
    _autosaveTimer?.cancel();
    _autosaveTimer = null;
    bool changed = false;
    if (_documentDirty && _presetFailure == null) {
      final int editorRevision = _documentRevision;
      final bool documentSaved = workspace.updateActive(
        runtimeId: _menuId,
        json: _snapshot(),
        kind: docKind,
      );
      if (documentSaved) {
        _documentPersistedInWorkspace = true;
        _pendingDocumentRevision = editorRevision;
        _pendingWorkspaceRevision = workspace.saveRevision;
        changed = _finishPendingDocumentSave() || changed;
      }
    }
    if (changed) _lastSavedAt = DateTime.now();
    if (_preferencesDirty && _writePreferences()) {
      _preferencesDirty = false;
      changed = true;
    }
    if (notify && (changed || _documentDirty || _preferencesDirty)) _notify();
  }

  @override
  void dispose() {
    flushAutosave(notify: false);
    _autosaveTimer?.cancel();
    _autosaveTimer = null;
    _images?.removeListener(_onImagesChanged);
    workspace.removeListener(_onWorkspaceChanged);
    previewSim.removeListener(_notify);
    previewSim.dispose();
    _disposed = true;
    super.dispose();
  }

  /// The scene of the open menu that its overlap warnings are measured in.
  ///
  /// uiScale 1, always. Overlap is scale-invariant — positions and plane sizes
  /// both scale linearly — so the issue list must not move when someone drags
  /// the canvas toolbar's preview scale.
  @override
  CanvasScene resolveValidationScene() => buildCanvasScene(
    menu: _menu,
    uiScale: 1,
    trueRender: false,
    togglePreview: togglePreviewFor,
    textCache: _textCache,
    images: _images,
    catalogs: _catalogs,
    charCache: _charCache,
    animations: workspaceAnimations,
    emoji: workspaceEmoji,
  );

  /// Text fields and sliders mutate on every keystroke and every pointer move,
  /// so a burst of same-label edits collapses into one step. Without this a
  /// 110-character label would evict the entire 100-entry history and undo
  /// would walk back one character at a time.
  static const Duration _coalesceWindow = Duration(milliseconds: 700);

  void _fail(String english, [Map<String, Object?> arguments = const {}]) {
    final Map<String, Object?> captured = Map<String, Object?>.of(arguments);
    _lastError = () => huiText(english, captured);
    onError?.call(_lastError!());
    _notify();
  }

  void _failResolved(String Function() resolver) {
    _lastError = resolver;
    onError?.call(resolver());
    _notify();
  }

  void _failWorkspaceProtected() => _failResolved(
    () =>
        workspace.lastError ??
        huiText(
          'The workspace is protected from overwrite until it is recovered.',
        ),
  );

  void _inform(String english, [Map<String, Object?> arguments = const {}]) {
    onInfo?.call(huiText(english, arguments));
  }

  void _onImagesChanged() {
    // A re-uploaded path keeps its name but changes its pixels, and the plane
    // character count is memoized by path, so the memo has to go.
    _charCache.clear();
    _glyphCache = null;
    if (_menuWritable) _refreshIssues();
    _notify();
  }

  void _onWorkspaceChanged() {
    // Any workspace write may have touched an animation document another
    // surface renders through.
    _animationCache = null;
    _emojiCache = null;
    _namesCache = null;
    _glyphCache = null;
    final bool saved = _finishPendingDocumentSave();
    if (saved) {
      _lastSavedAt = DateTime.now();
      _notify();
      return;
    }
    if (workspace.lastError != null || workspace.requiresReload) _notify();
  }

  bool _finishPendingDocumentSave() {
    final int? editorRevision = _pendingDocumentRevision;
    final int? workspaceRevision = _pendingWorkspaceRevision;
    if (editorRevision == null || workspaceRevision == null) return false;
    if (workspace.persistedRevision < workspaceRevision) return false;
    _pendingDocumentRevision = null;
    _pendingWorkspaceRevision = null;
    if (editorRevision != _documentRevision) return false;
    _documentDirty = false;
    _documentPersistedInWorkspace = false;
    return true;
  }

  void _scheduleSave() {
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(autosaveDelay, flushAutosave);
  }

  void _savePreference() {
    _preferencesDirty = true;
    _scheduleSave();
    _notify();
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }
}

/// [GlossAnimationResolver] over the store's workspace: animation documents
/// by runtime id, with the open one served from its live model. A handle,
/// not a snapshot — every read goes through the store's cache, which any
/// workspace or Gloss-document change invalidates.
final class _StoreAnimationResolver implements GlossAnimationResolver {
  _StoreAnimationResolver(this._store);

  final EditorStore _store;

  @override
  List<String> get ids {
    final List<String> out = _store._animationDocs().keys.toList()..sort();
    return out;
  }

  @override
  GlossAnimationDoc? byId(String id) => _store._animationDocs()[id];
}

final class _StoreEmojiResolver implements GlossEmojiResolver {
  _StoreEmojiResolver(this._store);

  final EditorStore _store;

  @override
  List<GlossEmojiEntry> get entries => _store._emojiEntries();
}
