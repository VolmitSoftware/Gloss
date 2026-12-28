import 'dart:async';
import 'dart:typed_data';

import 'package:arcane_ui/arcane_ui.dart';

import '../attention/attention.dart';
import '../commands/commands.dart';
import '../config/kind_groups.dart';
import '../frame/places.dart';
import '../host/editor_host.dart';
import '../l10n/hui_locale_loader.dart';
import '../l10n/hui_locale_preferences.dart';
import '../l10n/hui_localizations.dart';
import '../logic/advanced_notice.dart';
import '../logic/preview_sim.dart' show PreviewLangCatalog;
import '../mcp/gloss_mcp.dart';
import '../property/part_tree.dart';
import '../property/specs.dart' show PartRef;
import '../services/catalogs.dart';
import '../services/editor_sync_binding.dart';
import '../services/editor_sync_controller.dart';
import '../services/image_library.dart';
import '../services/local_data_reset.dart';
import '../services/server/server_hub.dart';
import '../services/server/server_profiles.dart';
import '../services/storage_service.dart';
import '../services/tab_lock.dart';
import '../stage/playback.dart';
import '../stage/sample.dart';
import '../stage/stage_reading.dart';
import '../state/editor_store.dart';
import '../state/notifier.dart';
import '../state/workspace.dart';
import '../state/workspace_repository.dart';
import '../state/workspace_route.dart';
import 'document_actions.dart';
import 'document_view.dart';
import 'editor_dialogs.dart';
import 'editor_mode.dart';
import 'editor_ui.dart';
import 'messages.dart';
import 'open_workspace.dart';
import 'theme.dart';

export 'document_view.dart';

part 'page_routes.dart';
part 'session_workspaces.dart';

/// What the page shows.
enum Place { waiting, failed, start, pair, opening, editor }

/// Everything that lives as long as the page: which place it shows, the open
/// workspace, language, colours, mode, and the shared parts of the screens.
///
/// It tells its listeners when one of those changed. A change inside the open
/// document is told by its store, so nobody who listens here builds the whole
/// page for a key press.
final class EditorSession extends ChangeNotifier {
  /// [clock] gives the milliseconds of the day, the one of the wall for null.
  EditorSession(this.host, {int Function()? clock}) {
    servers = ServerHub(
      profiles: ServerProfileStore(local: host.local, session: host.session),
      open: host.connect,
      onForget: (String serverId) =>
          _written = _written.then((void _) => _eraseWorkspace(serverId)),
      pageOrigin: () => host.page.origin,
    );
    messages = Messages(toasts);
    playback = Playback(stands: host.page.reducesMotion, clock: clock);
    dialogs = EditorDialogs(this);
    documents = DocumentActions(this);
    commands = EditorCommands(this);
    attention = Attention(this);
  }

  final EditorHost host;
  final EditorUi ui = EditorUi();
  final ToastManager toasts = ToastManager();
  final Sample sample = Sample();

  /// Zoom and pointer of the stage in front, for the footer.
  final StageReading reading = StageReading();

  late final ServerHub servers;
  late final Messages messages;
  late final Playback playback;
  late final EditorDialogs dialogs;
  late final DocumentActions documents;
  late final EditorCommands commands;
  late final Attention attention;
  late final GlossMcp mcp = GlossMcp(this);

  // --- the place --------------------------------------------------------------

  Place get place => _place;
  Place _place = Place.waiting;

  /// The open workspace, on the place [Place.editor] only.
  OpenWorkspace? get open => _open;
  OpenWorkspace? _open;

  /// The code of a pairing link; empty once nobody needs it.
  String get pairCode => _pairCode;
  String _pairCode = '';

  /// The server that is paired again, on [Place.pair].
  String? get pairServerId => _pairServerId;
  String? _pairServerId;

  /// What is being opened, for [Place.opening].
  String get openingName => _openingName;
  String _openingName = '';

  /// Why the editor could not start.
  String? get failure => _failure;
  String? _failure;

  /// Why the last address could not be opened, until somebody closes it.
  String? get linkProblem => _linkProblem;
  String? _linkProblem;

  void dismissLinkProblem() {
    if (_linkProblem == null) return;
    _linkProblem = null;
    notifyListeners();
  }

  /// Documents that arrived and that Simple does not list.
  AdvancedNotice? get arrival => _arrival;
  AdvancedNotice? _arrival;

  void dismissArrival() {
    if (_arrival == null) return;
    _arrival = null;
    notifyListeners();
  }

  /// The document that came back with this start, for its notice.
  String? get rescuedDocumentId => _open?.workspace.rescuedDocumentId;

  // What the parts of this library share.
  String _applied = '';
  bool _opening = false;
  int _openTicket = 0;

  /// Done once everything that closed workspaces had to write is written.
  Future<void> _written = Future<void>.value();
  WorkspaceMenuImportEnvelope? _handover;

  /// The window of the page, once the page is drawn.
  PageWindow? window;

  /// The clipboard and the files of the person's computer, once the page is
  /// drawn. A browser opens its window for files only in answer to a press.
  PlatformServices? services;
  Files? get files => services == null ? null : Files(services!);

  /// Gives the person a file to keep. False, and a message, when that failed.
  Future<bool> saveFile(
    String name,
    List<int> bytes, {
    String type = 'application/json',
  }) async {
    final Result<void>? result = await files?.save(
      name,
      Uint8List.fromList(bytes),
      type: type,
    );
    if (result?.ok ?? false) return true;
    if (result?.status != ServiceStatus.cancelled) {
      messages.problem(
        huiText('Could not save {fileName}', <String, Object?>{
          'fileName': name,
        }),
        slot: 'file',
      );
    }
    return false;
  }

  /// The pane that had the focus last, for the keys that go to the next one.
  String? focusedPane;

  /// Gives the box [id] the focus once what was changed just now is drawn.
  void focus(String id) {
    final PageWindow? page = window;
    page?.afterBuild(() => page.focus(id));
  }

  /// Gives it to [id], or to the first control in there, if the control that
  /// was pressed leaves the page now and takes the focus with it. A control
  /// that was [gone] before has nothing to say. A finger needs no focus, and
  /// would get a keyboard.
  void catchFocus(String id, {bool gone = false, bool inside = false}) {
    final PageWindow? page = window;
    if (page == null || !page.hovers || !gone && !page.hasFocus) return;
    page.afterBuild(() {
      if (page.hasFocus) return;
      inside ? page.moveFocus(<String>[id], 1) : page.focus(id);
    });
  }

  /// Whether somebody came here from a page of their own, such as Start.
  bool _arrives = false;

  void _show(Place place) {
    _place = place;
    _namePage();
    if (place == Place.start || place == Place.pair) _arrives = true;
    if (place == Place.editor && _arrives) {
      _arrives = false;
      catchFocus(Places.middle, gone: true);
    }
    notifyListeners();
  }

  // --- the start ----------------------------------------------------------------

  /// The workspace of this browser as it was last read; Start counts it.
  Workspace? get local => _local;
  Workspace? _local;

  /// Its images.
  ImageLibrary? get localImages => _localImages;
  ImageLibrary? _localImages;
  bool _localIsFresh = false;

  final List<void Function()> _ends = <void Function()>[];
  bool _disposed = false;
  bool _listening = false;

  /// Shows the frame of the place that the address leads to while the
  /// workspace is read, so that no other one stands there first.
  void _announceFirst() {
    final String? name = switch (parseWorkspaceRoute(_address).route) {
      WorkspaceLocalRoute() ||
      WorkspaceDocumentRoute() ||
      WorkspaceWorldRoute() ||
      WorkspaceMenuImportRoute() => huiText('This browser'),
      WorkspaceServerRoute(:final String serverId) ||
      ServerWorldRoute(
        :final String serverId,
      ) => servers.server(serverId)?.name,
      _ => null,
    };
    _openingName = name ?? '';
    _show(name == null ? Place.waiting : Place.opening);
  }

  Future<void> start() async {
    _failure = null;
    _announceFirst();
    try {
      await _startLanguage();
      _announceFirst();
      _keepLocal(await _readWorkspace(Workspace.storageKey));
      _localIsFresh = true;
    } catch (error) {
      if (_disposed) return;
      _failure = '$error';
      _show(Place.failed);
      return;
    }
    if (_disposed) return;
    final String? storedMode = StorageService.read(modeStorageKey);
    _mode = initialMode(stored: storedMode, hasWorkspace: !_local!.isEmpty);
    if (storedMode == null) StorageService.write(modeStorageKey, _mode.name);
    if (!_listening) _listen();
    _openAddress(_address);
    unawaited(_loadCatalogs());
  }

  void _listen() {
    _listening = true;
    _ends
      ..add(host.page.onExit(_leavePage))
      ..add(host.page.onClose(messages.leave))
      ..add(host.page.onWake(servers.wake))
      ..add(host.page.onPreference(_preferenceChanged));
    final StreamSubscription<Uri> addresses = host.routes.changes.listen(
      (Uri _) => _addressChanged(),
    );
    ui.addListener(_partMoved);
    servers
      ..addListener(_serversChanged)
      ..endForgotten();
    _ends
      ..add(() => unawaited(addresses.cancel()))
      ..add(() => ui.removeListener(_partMoved))
      ..add(() => servers.removeListener(_serversChanged))
      ..add(mcp.dispose);
  }

  (String?, PartRef) _shownPart = (null, PartRef.document);

  /// Tells the kind which part is open, for a store with a selection of its
  /// own.
  void _partMoved() {
    _followPart();
    final OpenWorkspace? workspace = _open;
    final (String?, PartRef) now = (workspace?.workspace.activeId, ui.part);
    if (now == _shownPart) return;
    _shownPart = now;
    if (workspace != null) spec?.onOpen(workspace, now.$2);
  }

  (String?, PartRef, List<String>) _siblings = (
    null,
    PartRef.document,
    const <String>[],
  );

  /// A part is known by its name. One that got another name stays open under
  /// it, whether that was typed in Properties, in Code, or came with Undo.
  void _followPart() {
    final PartTree? tree = parts;
    final String? document = _open?.workspace.activeId;
    if (tree == null) return;
    final PartRef open = ui.part;
    final List<String> now = tree.namesBeside(open);
    final (String? before, PartRef part, List<String> then) = _siblings;
    PartRef next = open;
    if (before == document &&
        part == open &&
        now.length == then.length &&
        !now.contains(open.key)) {
      final List<String> fresh = <String>[
        for (final String name in now)
          if (!then.contains(name)) name,
      ];
      final int at = then.indexOf(open.key);
      final String? name = fresh.length == 1
          ? fresh.single
          : at < 0
          ? null
          : now[at];
      if (name != null) next = PartRef(open.group, name, within: open.within);
    }
    _siblings = (document, next, now);
    if (next != open) ui.renamePart(next);
  }

  /// Opens the part of what was selected in the store. While a document is
  /// being opened its selection says nothing about the part.
  void _selectionMoved() {
    final OpenWorkspace? workspace = _open;
    if (workspace == null ||
        !workspace.store.hasActiveDocument ||
        _shownPart.$1 != workspace.workspace.activeId) {
      return;
    }
    _followPart();
    final PartRef? part = spec?.selected(workspace, ui.part);
    if (part != null) ui.openPart(part);
  }

  /// The stored workspace as text, read without the editor, for the page that
  /// says that the start failed.
  Future<String?> storedWorkspace() async {
    final WorkspaceRepository source = host.openWorkspaces();
    final String? record = await source.read(Workspace.storageKey);
    if (record != null && record.isNotEmpty) return record;
    if (source is! RecoverableWorkspaceRepository) return null;
    final RecoverableWorkspaceRepository backups =
        source as RecoverableWorkspaceRepository;
    return await backups.readRetainedCopy(Workspace.storageKey) ??
        await backups.readBackup(Workspace.storageKey);
  }

  /// The last chance to write before the page is gone.
  void _leavePage() {
    final OpenWorkspace? workspace = _open;
    if (workspace == null) return;
    workspace.drafts.flush();
    if (workspace.waiting) return;
    workspace.store.flushAutosave(notify: false);
    workspace.workspace.rescueOnExit();
  }

  // --- catalogs -------------------------------------------------------------------

  /// Items, sounds, entities and glyphs. Empty until they are read.
  HuiCatalogs get catalogs => _catalogs;
  HuiCatalogs _catalogs = HuiCatalogs.empty();

  Future<void> _loadCatalogs() async {
    final HuiCustomItemCatalog before = _catalogs.customItems;
    final HuiCatalogs loaded = await HuiCatalogs.load(host.files);
    if (_disposed) return;
    // Somebody may have imported other custom items meanwhile.
    final HuiCustomItemCatalog now = _catalogs.customItems;
    _useCatalogs(identical(now, before) ? loaded : loaded.withCustomItems(now));
    notifyListeners();
  }

  /// Takes [catalogs], such as one with the items of a server.
  void setCatalogs(HuiCatalogs catalogs) {
    _useCatalogs(catalogs);
    notifyListeners();
  }

  void _useCatalogs(HuiCatalogs catalogs) {
    final Map<String, String> messages =
        huiLocalizations.snapshot.previewMessages;
    _catalogs = messages.isEmpty
        ? catalogs
        : catalogs.withPreviewLang(PreviewLangCatalog(messages));
    _open?.store.setCatalogs(_catalogs);
  }

  // --- language ---------------------------------------------------------------------

  late final HuiLocaleController _locales = HuiLocaleController.shipped(
    host.files,
  );
  int _localeRequest = 0;

  String get locale => _locales.activeLocale;
  bool get isRightToLeft => huiLocale(locale).rightToLeft;

  /// The language that is being read, or null.
  String? get localeLoading => _localeLoading;
  String? _localeLoading;

  Future<void> _startLanguage() async {
    final String wanted = loadInitialHuiLocale(host.page.languages);
    final HuiLocaleInstallResult result = await _locales.activate(wanted);
    if (result.applied) {
      persistHuiLocale(locale);
    } else if (wanted != huiEnglishLocale) {
      // English for this visit. The choice stays for the next one.
      await _locales.activate(huiEnglishLocale);
    }
    _stampPage();
  }

  /// Keeps the old language when the new one cannot be read.
  Future<void> setLocale(String code) async {
    if (code == locale && _localeLoading == null) return;
    final int request = ++_localeRequest;
    _localeLoading = code;
    notifyListeners();
    final HuiLocaleInstallResult result = await _locales.activate(code);
    if (_disposed || request != _localeRequest) return;
    _localeLoading = null;
    if (result.applied) {
      persistHuiLocale(locale);
      _stampPage();
      _useCatalogs(_catalogs);
    } else {
      messages.problem(huiText('Could not change the language.'));
    }
    // Every text is made anew, the menu that was used with them.
    catchFocus('app-menu');
    notifyListeners();
  }

  // --- colours ------------------------------------------------------------------------

  ThemeChoice get themeChoice => _themeChoice;
  ThemeChoice _themeChoice = ThemeChoice.stored();

  bool get isDark => _themeChoice.isDark(systemIsDark: host.page.prefersDark);
  ArcaneTheme get theme => isDark ? darkTheme : lightTheme;

  void setTheme(ThemeChoice choice) {
    if (choice == _themeChoice) return;
    _themeChoice = choice;
    choice.save();
    _stampPage();
    notifyListeners();
  }

  void _preferenceChanged() {
    playback.stands = host.page.reducesMotion;
    if (_themeChoice == ThemeChoice.system) {
      _stampPage();
      notifyListeners();
    }
  }

  void _stampPage() {
    stampHuiLocaleDocument(host.page, locale, dark: isDark);
    _namePage();
  }

  /// Names the page after the World or the open document, else after the
  /// server.
  void _namePage() {
    final OpenWorkspace? open = _place == Place.editor ? _open : null;
    final String? name = open != null && ui.inWorld
        ? huiText('World')
        : open?.workspace.active?.title ??
              (open != null && open.isServer ? open.name : null);
    final String editor = huiText(huiDocumentTitleSource);
    host.page.title = name == null || name.trim().isEmpty
        ? editor
        : '$name, $editor';
  }

  // --- Simple and Advanced ----------------------------------------------------------------

  EditorMode get mode => _mode;
  EditorMode _mode = EditorMode.simple;
  bool get advanced => _mode == EditorMode.advanced;

  void setMode(EditorMode mode) {
    if (mode == _mode) return;
    _mode = mode;
    StorageService.write(modeStorageKey, mode.name);
    if (mode == EditorMode.advanced) _arrival = null;
    _leaveHiddenDocument(says: false);
    notifyListeners();
  }

  /// Switches to Advanced and opens [documentId] there.
  void showInAdvanced(String? documentId) {
    setMode(EditorMode.advanced);
    if (documentId != null && _open != null) documents.open(documentId);
  }

  /// Simple never shows a document that it does not list: it goes to the
  /// nearest one that it lists, or to the empty middle, and [says] where the
  /// other one is. It waits for the end of the change it hears of. The World
  /// shows the documents of both modes.
  void _leaveHiddenDocument({bool says = true}) {
    final EditorStore? store = _open?.store;
    if (store == null || advanced || ui.inWorld) return;
    final WorkspaceDoc? active = store.workspace.active;
    if (active == null || !kindIsAdvanced(active.kind)) return;
    scheduleMicrotask(() {
      if (_disposed || advanced || !identical(_open?.store, store)) return;
      final Workspace workspace = store.workspace;
      final String? target = simpleLanding(workspace.docs, workspace.activeId);
      if (target == workspace.activeId) return;
      if (says && _arrival == null) {
        _arrival = AdvancedNotice(
          huiText('{name} is in Advanced.', <String, Object?>{
            'name': active.title,
          }),
          active.id,
        );
        notifyListeners();
      }
      if (target == null) {
        store.closeDocument();
      } else {
        store.openDocument(target);
      }
    });
  }

  final ArrivalNotices _arrivals = ArrivalNotices(
    window: const Duration(seconds: 1),
  );

  /// Says what arrived. In Simple, documents that only Advanced lists get one
  /// notice with their count; else [message] shows as a toast. True when the
  /// notice took its place.
  bool announce(
    Arrival arrival,
    List<ArrivedDocument> documents, [
    String? message,
  ]) {
    final AdvancedNotice? notice = advanced
        ? null
        : _arrivals.add(arrival, documents);
    if (notice == null) {
      if (message != null) messages.note(message);
      return false;
    }
    _arrival = notice;
    notifyListeners();
    return true;
  }

  // --- the whole browser --------------------------------------------------------------------

  /// Settings > Storage > Erase all local data: the workspace of this browser,
  /// the copies of every server with their pairings, and the settings. The
  /// empty workspace of this browser is open afterwards.
  Future<LocalDataResetResult> eraseEverything() async {
    if (_open?.isServer ?? false) _closeWorkspace();
    for (final ServerProfile server in List<ServerProfile>.of(
      servers.servers,
    )) {
      if (servers.forget(server.id) case final ForgottenServer gone) {
        unawaited(servers.end(gone));
      }
    }
    await _written;
    await openLocalAnd(() {});
    final OpenWorkspace workspace = _open!;
    final LocalDataResetResult result = await resetAllLocalEditorData(
      workspace.store,
      theme: _themeChoice,
    );
    if (!result.success) return result;
    StorageService.write(modeStorageKey, _mode.name);
    setCatalogs(_catalogs.withCustomItems(HuiCustomItemCatalog.empty()));
    ui.forgetPanes();
    return result;
  }

  @override
  void dispose() {
    _disposed = true;
    for (final void Function() end in _ends) {
      end();
    }
    _closeWorkspace();
    attention.dispose();
    commands.dispose();
    playback.dispose();
    servers.dispose();
    messages.dispose();
    toasts.dispose();
    super.dispose();
  }
}
