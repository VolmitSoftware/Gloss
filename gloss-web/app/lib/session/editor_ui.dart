import 'package:arcane_ui/arcane_ui.dart' show Widget;
import 'package:arcane_ui/workbench.dart' show WorkAnswer, WorkQuestions;

import '../property/json_path.dart';
import '../property/specs.dart';
import '../state/notifier.dart';
import 'pane_layout.dart';
import 'way_back.dart';

/// The lists of the side column.
enum SideTab { library, contents, changes }

/// A dialog over the page. [build] gets the function that closes it.
final class EditorDialog {
  const EditorDialog(this.id, this.build);

  final String id;
  final Widget Function(void Function() close) build;
}

/// A setting to scroll to and to mark once. Two requests for the same place
/// have different numbers.
typedef Reveal = ({int number, JsonPath path});

enum RenameAt { header, library }

typedef Renaming = ({String id, RenameAt at});

/// What is open and folded. Nothing in here is saved with a document; the
/// sizes and folds of the panes are kept in the browser.
final class EditorUi extends ChangeNotifier {
  EditorUi() : _panes = PaneLayout.load();

  // --- panes ----------------------------------------------------------------

  PaneLayout get panes => _panes;
  PaneLayout _panes;

  void setPanes(PaneLayout next) {
    if (next == _panes) return;
    _panes = next;
    next.persist();
    notifyListeners();
  }

  void resizePane(Pane pane, double size) =>
      setPanes(_panes.resized(pane, size, viewport: _viewport));

  /// Back to the panes of a browser that never moved one.
  void forgetPanes() {
    _panes = PaneLayout.defaults;
    notifyListeners();
  }

  /// The width of the window in pixels, 0 before the page is drawn.
  double get viewport => _viewport;
  double _viewport = 0;

  set viewport(double width) {
    if (width == _viewport) return;
    _viewport = width;
    notifyListeners();
  }

  /// Whether the columns lie over the work.
  bool get sideCovers =>
      _viewport > 0 && _viewport <= PaneLayout.sideCoversBelow;
  bool get dockCovers =>
      _viewport > 0 && _viewport <= PaneLayout.dockCoversBelow;

  bool get sideDrawer => _sideDrawer;
  bool _sideDrawer = false;
  bool get dockDrawer => _dockDrawer;
  bool _dockDrawer = false;

  set sideDrawer(bool open) {
    if (open == _sideDrawer) return;
    _sideDrawer = open;
    if (open) _dockDrawer = false;
    notifyListeners();
  }

  set dockDrawer(bool open) {
    if (open == _dockDrawer) return;
    _dockDrawer = open;
    if (open) _sideDrawer = false;
    notifyListeners();
  }

  bool get sideShown => sideCovers ? _sideDrawer : _panes.sideOpen;
  bool get dockShown => dockCovers ? _dockDrawer : _panes.dockOpen;

  void showSide(bool open) =>
      sideCovers ? sideDrawer = open : setPanes(_panes.showing(side: open));

  void showDock(bool open) =>
      dockCovers ? dockDrawer = open : setPanes(_panes.showing(dock: open));

  void toggleSide() => showSide(!sideShown);
  void toggleDock() => showDock(!dockShown);

  SideTab get side => _side;
  SideTab _side = SideTab.library;

  /// Which list the side column shows. The column opens for it.
  void showTab(SideTab tab, {bool open = true}) {
    _side = tab;
    if (open && !sideShown) {
      showSide(true);
    }
    notifyListeners();
  }

  bool get problemsOpen => _problemsOpen;
  bool _problemsOpen = false;

  set problemsOpen(bool open) {
    if (open == _problemsOpen) return;
    _problemsOpen = open;
    notifyListeners();
  }

  /// The page of the dock: `properties`, or the id of a `DockPage`.
  String get dockPage => _dockPage;
  String _dockPage = propertiesPage;
  static const String propertiesPage = 'properties';

  set dockPage(String id) {
    if (id == _dockPage) return;
    _dockPage = id;
    notifyListeners();
  }

  /// The page of the dock that stands in the middle, where the window has no
  /// room for a dock. Null while the middle shows its own tab.
  String? get frontPage => _frontPage;
  String? _frontPage;

  set frontPage(String? id) {
    if (id == _frontPage) return;
    _frontPage = id;
    notifyListeners();
  }

  // --- World ----------------------------------------------------------------

  /// Whether the middle shows all documents at once.
  bool get inWorld => _inWorld;
  bool _inWorld = false;

  set inWorld(bool shown) {
    if (shown == _inWorld) return;
    _inWorld = shown;
    _worldPick = null;
    _frontPage = null;
    notifyListeners();
  }

  /// The document whose settings stand beside the World. Null while the list of
  /// what is in it stands there.
  String? get worldPick =>
      _inWorld && _worldPick == _document ? _worldPick : null;
  String? _worldPick;

  set worldPick(String? id) {
    if (id == _worldPick) return;
    _worldPick = id;
    notifyListeners();
  }

  // --- parts ----------------------------------------------------------------

  final Map<String, PartRef> _parts = <String, PartRef>{};
  String? _document;

  /// The session says which document is open.
  void documentOpened(String? id) {
    if (id == _document) return;
    _document = id;
    _reveal = null;
    notifyListeners();
  }

  /// The part of [documentId] that Properties shows and the stage marks.
  PartRef partOf(String documentId) => _parts[documentId] ?? PartRef.document;

  PartRef get part => _document == null ? PartRef.document : partOf(_document!);

  /// Opens [part] of the open document. With [reveal] Properties scrolls to
  /// the setting and marks it.
  void openPart(PartRef part, {JsonPath? reveal}) {
    final String? id = _document;
    if (id == null) return;
    if (_parts[id] == part && reveal == null) return;
    if (_parts[id] != part) _partPage++;
    _parts[id] = part;
    if (reveal != null) _reveal = (number: ++_reveals, path: reveal);
    notifyListeners();
  }

  /// The open part has another name now and is still the same.
  void renamePart(PartRef part) {
    final String? id = _document;
    if (id == null || _parts[id] == part) return;
    _parts[id] = part;
    notifyListeners();
  }

  /// Another number for each part that was opened. The page of one that only
  /// got another name stays as it is, with the focus in it.
  int get partPage => _partPage;
  int _partPage = 0;

  /// Back to the row whose name was to be changed.
  final WayBack wayBack = WayBack();

  int _reveals = 0;

  /// The newest request to show a setting; its path is seen from the
  /// document.
  Reveal? get reveal => _reveal;
  Reveal? _reveal;

  // --- names ----------------------------------------------------------------

  /// The document or folder whose name is being typed, and where its field
  /// stands.
  Renaming? get renaming => _renaming;
  Renaming? _renaming;

  void rename(String id, {RenameAt at = RenameAt.header}) {
    if (at == RenameAt.library) showTab(SideTab.library);
    _renaming = (id: id, at: at);
    notifyListeners();
  }

  void endRename() {
    if (_renaming == null) return;
    _renaming = null;
    notifyListeners();
  }

  // --- groups ---------------------------------------------------------------

  final Map<String, bool> _groups = <String, bool>{};

  /// Whether the person folded or opened the group [key]; null while they did
  /// neither.
  bool? groupOpen(String key) => _groups[key];

  /// Goes up with every group and every entry that is folded or opened.
  int get groupRevision => _groupRevision;
  int _groupRevision = 0;

  void setGroup(String key, bool open) {
    if (_groups[key] == open) return;
    _groups[key] = open;
    _groupRevision++;
    notifyListeners();
  }

  // --- entries of a list ------------------------------------------------------

  final Map<String?, Map<String, int>> _entries = <String?, Map<String, int>>{};

  /// Which entry of [list] in the document [id] is open. Null for none.
  int? openEntry(String? id, JsonPath list) => _entries[id]?[list.text];

  /// Every open entry of the document [id], by its place.
  Iterable<JsonPath> openEntries(String? id) => <JsonPath>[
    for (final MapEntry<String, int> open
        in (_entries[id] ?? const <String, int>{}).entries)
      JsonPath(open.key).at(open.value),
  ];

  /// A list says this while it is built, and [tellEntry] afterwards.
  void keepEntry(String? id, JsonPath list, int? index) {
    final Map<String, int> open = _entries[id] ??= <String, int>{};
    if (index == null) {
      open.remove(list.text);
    } else {
      open[list.text] = index;
    }
    _groupRevision++;
  }

  void tellEntry() => notifyListeners();

  // --- layers over the page ---------------------------------------------------

  /// `session.dialogs.ask` puts one here.
  final WorkQuestions questions = WorkQuestions();

  void _dropQuestions() {
    while (questions.current != null) {
      questions.answer(WorkAnswer.cancel);
    }
  }

  final List<EditorDialog> _dialogs = <EditorDialog>[];

  /// From the first one to the one on top.
  List<EditorDialog> get dialogs => List<EditorDialog>.unmodifiable(_dialogs);
  EditorDialog? get dialog => _dialogs.isEmpty ? null : _dialogs.last;

  /// Opens [dialog] over what is open, or takes the place of the one with the
  /// same id.
  void open(EditorDialog dialog) {
    _searchOpen = false;
    final int at = _dialogs.indexWhere(
      (EditorDialog other) => other.id == dialog.id,
    );
    if (at >= 0) {
      _dialogs[at] = dialog;
    } else {
      _dialogs.add(dialog);
    }
    notifyListeners();
  }

  void close(String id) {
    final int before = _dialogs.length;
    _dialogs.removeWhere((EditorDialog dialog) => dialog.id == id);
    if (_dialogs.length != before) notifyListeners();
  }

  void closeAll() {
    _dropQuestions();
    if (_dialogs.isEmpty && !_searchOpen) return;
    _dialogs.clear();
    _searchOpen = false;
    notifyListeners();
  }

  bool get searchOpen => _searchOpen;
  bool _searchOpen = false;

  set searchOpen(bool open) {
    if (open == _searchOpen) return;
    _searchOpen = open;
    notifyListeners();
  }

  /// Whether the tour runs. The tour itself decides whether it can show.
  bool get tourOpen => _tourOpen;
  bool _tourOpen = false;

  set tourOpen(bool open) {
    if (open == _tourOpen) return;
    _tourOpen = open;
    notifyListeners();
  }

  /// Whether something lies over the page that takes the keys.
  bool get covered =>
      _dialogs.isNotEmpty || _searchOpen || questions.current != null;

  /// The boxes of Properties that hold a text which the document does not have.
  /// One can be gone from the page by now.
  Set<String> heldTexts = const <String>{};

  // --- the way back -----------------------------------------------------------

  /// The box that fills the screen, or null.
  String? get fullScreenBox => _fullScreenBox;
  String? _fullScreenBox;

  set fullScreenBox(String? id) {
    if (id == _fullScreenBox) return;
    _fullScreenBox = id;
    notifyListeners();
  }

  /// Another workspace was opened: nothing that belonged to the old one stays.
  void workspaceChanged() {
    _dropQuestions();
    _parts.clear();
    _dialogs.clear();
    _renaming = null;
    _document = null;
    _reveal = null;
    _searchOpen = false;
    _problemsOpen = false;
    _sideDrawer = false;
    _dockDrawer = false;
    _frontPage = null;
    _inWorld = false;
    _worldPick = null;
    if (_side == SideTab.changes) _side = SideTab.library;
    notifyListeners();
  }
}
