import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../attention/problem_count.dart';
import '../commands/key_handler.dart';
import '../commands/key_table.dart';
import '../config/kind_groups.dart';
import '../dialogs/dialog_parts.dart' show TabLine;
import '../doctype/doctype.dart';
import '../frame/document_body.dart' show column;
import '../frame/document_menu.dart';
import '../frame/document_words.dart';
import '../frame/empty_editor.dart';
import '../frame/kit_words.dart';
import '../frame/places.dart';
import '../l10n/hui_localizations.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/editor_ui.dart';
import '../session/open_workspace.dart';
import '../session/watch.dart';
import '../state/editor_store.dart';
import '../state/notifier.dart';
import '../state/workspace.dart';
import 'folder_actions.dart';
import 'folder_menu.dart';
import 'library_list.dart';
import 'row_parts.dart';

/// All documents of the open workspace, under their kinds or in their
/// folders.
class LibraryView extends StatefulWidget {
  const LibraryView({super.key});

  /// The tabs that choose between kinds and folders.
  static const String orderId = 'library-order';

  @override
  State<LibraryView> createState() => _LibraryViewState();
}

class _LibraryViewState extends State<LibraryView> {
  final WorkListPlace _place = WorkListPlace();
  String _query = '';

  /// The document that was brought into sight last.
  String? _followed;

  /// Whether the next document that opens gets the focus, as the copy of the
  /// one that has it.
  bool _takesFocus = false;

  /// The row whose name is typed next. Each request is a new value.
  (String, int)? _naming;
  int _namings = 0;
  Renaming? _asked;

  /// A kind with more documents than this is folded until somebody opens it.
  static const int _many = 30;

  void _search(String query) => setState(() => _query = query);

  // --- what the rows are ----------------------------------------------------------

  bool Function(String id, int count) _openIn(
    EditorUi ui, {
    required bool folders,
  }) => (String id, int count) {
    if (_query.trim().isNotEmpty) return true;
    return ui.groupOpen(id) ??
        (!folders &&
            (id.startsWith(LibraryLine.groupPrefix) || count <= _many));
  };

  List<LibraryLine> _linesOf(EditorSession session, OpenWorkspace open) {
    final Workspace workspace = open.workspace;
    final bool searching = _query.trim().isNotEmpty;
    final Map<String?, String> paths = <String?, String>{};
    bool matches(WorkspaceDoc doc) =>
        !searching ||
        libraryDocumentMatches(
          doc,
          _query,
          folder: paths[doc.folderId] ??= folderPath(workspace, doc.folderId),
        );
    bool hidden(WorkspaceDoc doc) =>
        !listedInMode(doc, advanced: session.advanced);
    return switch (open.store.library) {
      LibraryOrder.kinds => kindLines(<WorkspaceDoc>[
        for (final WorkspaceDoc doc in workspace.docs)
          if (!hidden(doc) && matches(doc)) doc,
      ], isOpen: _openIn(session.ui, folders: false)),
      LibraryOrder.folders => folderLines(
        folders: workspace.folders,
        docs: workspace.docs,
        listed: matches,
        elsewhere: hidden,
        filtering: searching,
        isOpen: _openIn(session.ui, folders: true),
      ),
    };
  }

  /// How many documents only Advanced lists.
  int _hiddenIn(EditorSession session, OpenWorkspace open) => session.advanced
      ? 0
      : open.workspace.docs
            .where(
              (WorkspaceDoc doc) =>
                  kindIsAdvanced(doc.kind) &&
                  libraryDocumentMatches(doc, _query),
            )
            .length;

  // --- following what happens elsewhere ---------------------------------------------

  /// Unfolds everything around the document or folder [id].
  void _unfold(EditorSession session, String id, {required bool forced}) {
    final OpenWorkspace? open = session.open;
    if (open == null) return;
    void unfold(String line) {
      if (forced || session.ui.groupOpen(line) == null) {
        session.ui.setGroup(line, true);
      }
    }

    final WorkspaceDoc? doc = open.workspace.byId(id);
    if (doc != null) {
      unfold(LibraryLine.groupLine(groupOf(doc.kind)));
      unfold(LibraryLine.kindLine(doc.kind));
    }
    String? folder = doc == null
        ? open.workspace.folderById(id)?.parentId
        : doc.folderId;
    final Set<String> seen = <String>{};
    while (folder != null && seen.add(folder)) {
      unfold(LibraryLine.folderLine(folder));
      folder = open.workspace.folderById(folder)?.parentId;
    }
  }

  /// Brings the open document into sight when another one was opened, and
  /// opens the field for a name that somebody asked for.
  void _follow(EditorSession session, String? active) {
    final PageWindow window = PageWindow.of(context);
    if (active != _followed) {
      final bool first = _followed == null;
      _followed = active;
      if (active != null) {
        window.afterBuild(() {
          if (!mounted) return;
          _unfold(session, active, forced: !first);
          _place.show(LibraryLine.documentLine(active), focuses: _takesFocus);
          _takesFocus = false;
        });
      }
    }
    final Renaming? asked = session.ui.renaming;
    if (asked?.at != RenameAt.library) {
      _asked = null;
      return;
    }
    if (identical(asked, _asked)) return;
    _asked = asked;
    final String id = asked!.id;
    window.afterBuild(() {
      if (!mounted) return;
      _query = '';
      _unfold(session, id, forced: true);
      final String line = session.open?.workspace.byId(id) == null
          ? LibraryLine.folderLine(id)
          : LibraryLine.documentLine(id);
      _place.show(line);
      // The row has to be there before it can open its field.
      window.afterBuild(() {
        if (mounted) setState(() => _naming = (line, ++_namings));
        session.ui.endRename();
      });
    });
  }

  // --- what a press and a key do ------------------------------------------------------

  void _open(EditorSession session, String id) {
    session.documents.open(id);
    if (session.ui.sideCovers) session.ui.sideDrawer = false;
  }

  void _openWorld(EditorSession session) {
    session.showWorld();
    if (session.ui.sideCovers) session.ui.sideDrawer = false;
  }

  bool _onKey(EditorSession session, KeyPress press, LibraryLine? line) {
    if (KeyCommands(session).letter(press)) return true;
    if (line == null || session.open!.readOnly) return false;
    if (KeyTable.of('delete').key.matches(press)) {
      if (line.doc case final WorkspaceDoc doc) {
        session.documents.delete(doc.id);
        return true;
      }
      if (line.folder case final WorkspaceFolder folder) {
        FolderActions(session).delete(folder.id);
        return true;
      }
      return false;
    }
    if (KeyTable.of('duplicate').key.matches(press)) {
      if (line.doc case final WorkspaceDoc doc) {
        _takesFocus = true;
        session.documents.duplicate(doc.id);
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => WatchOpen<Object>(
    also: (EditorSession session, OpenWorkspace open) => <Listenable>[
      open.workspace,
      open.problems,
      session.attention,
      ?open.sync,
      ?open.sync?.progressChanges,
    ],
    pick: (EditorSession session, OpenWorkspace open) => (
      open.workspace.contentRevision,
      open.workspace.activeId,
      session.ui.inWorld,
      open.store.library,
      session.advanced,
      open.readOnly,
      session.ui.groupRevision,
      session.ui.renaming,
      session.attention.marksRevision,
      open.problems.revision,
      (open.sync?.firstListing ?? false) ? open.sync?.progress : null,
    ),
    builder: (BuildContext context, OpenWorkspace open, Object _) =>
        _view(EditorScope.of(context), open),
  );

  Widget _view(EditorSession session, OpenWorkspace open) {
    // What is picked in the World is not opened.
    final String? active = session.ui.inWorld
        ? _followed
        : open.workspace.activeId;
    _follow(session, active);
    final List<LibraryLine> lines = _linesOf(session, open);
    final bool searching = _query.trim().isNotEmpty;
    // Beside the list the middle says it when nothing else is there.
    final int hidden =
        !searching &&
            !session.ui.sideCovers &&
            EmptyEditor.pointsToAdvanced(session, open)
        ? 0
        : _hiddenIn(session, open);
    final LibraryLine? hit = lines
        .where((LibraryLine line) => line.doc != null)
        .firstOrNull;
    final bool folders = open.store.library == LibraryOrder.folders;
    return StyledBox(
      styles: const <BoxStyle>[column],
      children: <Widget>[
        ListTop(
          children: <Widget>[
            Fills(
              child: WorkSearch(
                id: Places.librarySearch,
                label: huiText('Search library'),
                clearLabel: huiText('Clear search'),
                value: _query,
                onChanged: _search,
                onSubmitted: hit != null
                    ? () => _open(session, hit.doc!.id)
                    : searching && _hasWorld
                    ? () => _openWorld(session)
                    : null,
                onKey: (KeyPress press) {
                  if (press.key != BoxKey.arrowDown || lines.isEmpty) {
                    return false;
                  }
                  _place.show((hit ?? lines.first).id, focuses: true);
                  return true;
                },
                matches: lines
                    .where((LibraryLine line) => line.doc != null)
                    .length,
              ),
            ),
            if (folders && !open.readOnly)
              IconButton(
                icon: ArcaneIcon.folderPlus(size: IconSize.sm),
                size: ButtonSize.iconSm,
                tooltip: huiText('New folder'),
                onPressed: FolderActions(session).create,
              ),
          ],
        ),
        TabLine(
          inset: 8,
          child: WorkTabs<LibraryOrder>(
            id: LibraryView.orderId,
            label: huiText('Order'),
            height: 30,
            selected: open.store.library,
            onSelected: (LibraryOrder order) => open.store.library = order,
            tabs: <WorkTab<LibraryOrder>>[
              WorkTab<LibraryOrder>(LibraryOrder.kinds, huiText('Kinds')),
              WorkTab<LibraryOrder>(LibraryOrder.folders, huiText('Folders')),
            ],
          ),
        ),
        if (open.sync?.progress case (:final int loaded, :final int total)
            when open.sync!.firstListing)
          _Loading(loaded, total),
        WorkTabPanel(
          tabs: LibraryView.orderId,
          label: folders ? huiText('Folders') : huiText('Kinds'),
          child: searching && lines.isEmpty && hidden == 0 && !_hasWorld
              ? WorkEmpty(
                  title: huiText('Nothing matches'),
                  icon: ArcaneIcon.search,
                  actions: <Widget>[
                    Button.outline(
                      label: huiText('Clear search'),
                      size: ButtonSize.sm,
                      onPressed: () {
                        _search('');
                        session.focus(Places.librarySearch);
                      },
                    ),
                  ],
                )
              : StyledBox(
                  styles: const <BoxStyle>[listRoom],
                  children: <Widget>[_list(session, open, lines, hidden)],
                ),
        ),
      ],
    );
  }

  static const String _advancedLine = 'library-advanced';
  static const String _worldLine = 'library-world';

  /// Everything of the workspace in one place, over its documents.
  bool get _hasWorld {
    final String query = _query.trim().toLowerCase();
    return huiText('World').toLowerCase().contains(query);
  }

  WorkRow _world(EditorSession session) => WorkRow(
    id: _worldLine,
    name: huiText('World'),
    leading: ArcaneIcon.earth(size: IconSize.sm),
    active: session.ui.inWorld,
    onTap: () => _openWorld(session),
  );

  Widget _list(
    EditorSession session,
    OpenWorkspace open,
    List<LibraryLine> lines,
    int hidden,
  ) {
    final bool moves =
        open.store.library == LibraryOrder.folders && !open.readOnly;
    final Map<String, LibraryLine> byId = <String, LibraryLine>{
      for (final LibraryLine line in lines) line.id: line,
    };
    Iterable<String> targets(List<String> rows) => <String>[
      for (final String row in rows)
        ?byId[row]?.doc?.id ?? byId[row]?.folder?.id,
    ];
    final FolderActions folders = FolderActions(session);
    final int first = _hasWorld ? 1 : 0;
    return WorkLongList(
      label: huiText('Documents'),
      place: _place,
      words: KitWords.list,
      ids: <String>[
        if (first > 0) _worldLine,
        for (final LibraryLine line in lines) line.id,
        if (hidden > 0) _advancedLine,
      ],
      row: (int index) => index < first
          ? _world(session)
          : index - first < lines.length
          ? _row(session, open, lines[index - first])
          : _advanced(session, hidden),
      onDrop: moves
          ? (List<String> rows, String? onto) =>
                folders.move(targets(rows), byId[onto]?.folder?.id)
          : null,
      canDrop: moves
          ? (List<String> rows, String? onto) =>
                (onto == null || byId[onto]?.folder != null) &&
                folders.canMove(targets(rows), byId[onto]?.folder?.id)
          : null,
      onKey: (KeyPress press, String id) => _onKey(session, press, byId[id]),
    );
  }

  WorkRow _row(EditorSession session, OpenWorkspace open, LibraryLine line) =>
      switch (line.type) {
        LibraryLineKind.group => WorkRow(
          id: line.id,
          name: line.group!.label,
          content: RowText(line.group!.label, strong: true),
          expanded: line.open,
          onExpand: (bool open) => session.ui.setGroup(line.id, open),
          marks: _countMarks(open, line, folded: true),
        ),
        LibraryLineKind.kind => WorkRow(
          id: line.id,
          depth: line.depth,
          name: kindLabel(line.kind!),
          leading: DocumentTypeRegistry.of(line.kind!).railIcon(),
          expanded: line.open,
          onExpand: (bool open) => session.ui.setGroup(line.id, open),
          marks: _countMarks(open, line),
          menu: open.readOnly
              ? const <ArcaneMenuItem>[]
              : <ArcaneMenuItem>[
                  MenuItemAction(
                    label: huiText('New document'),
                    icon: ArcaneIcon.filePlus(size: IconSize.sm),
                    onSelect: () =>
                        session.dialogs.newDocument(kind: line.kind),
                  ),
                ],
          menuLabel: KitWords.menuOf,
        ),
        LibraryLineKind.folder => _folder(session, open, line),
        LibraryLineKind.document => _document(session, open, line),
      };

  /// How many entries a line has and, while they are folded away, how many
  /// problems.
  List<Widget> _countMarks(
    OpenWorkspace open,
    LibraryLine line, {
    bool folded = false,
  }) {
    ProblemCount problems = ProblemCount.none;
    if (!line.open!) {
      for (final WorkspaceDoc doc in line.documents) {
        problems += open.problems.countOf(doc.id);
      }
    }
    return <Widget>[
      ...problemMarks(problems),
      if (!folded || !line.open!) WorkCount(line.count),
    ];
  }

  WorkRow _folder(EditorSession session, OpenWorkspace open, LibraryLine line) {
    final WorkspaceFolder folder = line.folder!;
    return WorkRow(
      id: line.id,
      depth: line.depth,
      name: folder.title,
      content: tipOf(folder.title),
      leading: line.open!
          ? ArcaneIcon.folderOpen(size: IconSize.sm)
          : ArcaneIcon.folder(size: IconSize.sm),
      expanded: line.open,
      onExpand: (bool open) => session.ui.setGroup(line.id, open),
      marks: _countMarks(open, line),
      menu: open.readOnly
          ? const <ArcaneMenuItem>[]
          : folderMenu(session, folder),
      menuLabel: KitWords.menuOf,
      onRename: open.readOnly
          ? null
          : (String name) => FolderActions(session).rename(folder.id, name),
      renames: _namingOf(line.id),
      renameLabel: huiText('Name'),
    );
  }

  int? _namingOf(String line) => _naming?.$1 == line ? _naming!.$2 : null;

  WorkRow _document(
    EditorSession session,
    OpenWorkspace open,
    LibraryLine line,
  ) {
    final WorkspaceDoc doc = line.doc!;
    final bool kindRow = line.standsForKind;
    final String name = kindRow ? kindSingular(doc.kind) : doc.title;
    final String? note = kindRow
        ? (sameWords(doc.title, name) ||
                  sameWords(doc.title, doc.runtimeId ?? '')
              ? null
              : doc.title)
        : session.advanced
        ? idBeside(doc)
        : null;
    return WorkRow(
      id: line.id,
      depth: line.depth,
      name: name,
      content: note == null
          ? tipOf(name)
          : RowText(name, note: note, code: !kindRow),
      leading: kindRow || open.store.library == LibraryOrder.folders
          ? DocumentTypeRegistry.of(doc.kind).railIcon()
          : null,
      active: !session.ui.inWorld && doc.id == open.workspace.activeId,
      onTap: () => _open(session, doc.id),
      marks: marksBesideMenu(documentMarks(session, open, doc.id)),
      menu: documentMenu(session, doc, at: RenameAt.library),
      menuLabel: KitWords.menuOf,
      onRename: open.readOnly
          ? null
          : (String name) => session.documents.rename(doc.id, name),
      renames: _namingOf(line.id),
      renameLabel: huiText('Name'),
    );
  }

  WorkRow _advanced(EditorSession session, int hidden) => advancedRow(
    session,
    id: _advancedLine,
    text: huiPlural(
      'library.in_advanced',
      hidden,
      oneEnglish: '{count} in Advanced',
      otherEnglish: '{count} in Advanced',
    ),
  );
}

/// How far the first reading of a server is.
class _Loading extends StatelessWidget {
  const _Loading(this.loaded, this.total);

  final int loaded, total;

  static const BoxStyle _line = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(8),
    padding: Insets.symmetric(
      horizontal: Length.px(14),
      vertical: Length.px(6),
    ),
    fontSize: Length.rem(.75),
    shrink: 0,
  );

  @override
  Widget build(BuildContext context) {
    final String text = huiText('Loading {done} of {total}', <String, Object?>{
      'done': loaded,
      'total': total,
    });
    return StyledBox(
      styles: <BoxStyle>[
        _line,
        BoxStyle(color: WorkColors.of(context).muted),
      ],
      children: <Widget>[
        WorkMeter.progress(total == 0 ? 0 : loaded / total, label: text),
        StyledBox.text(text),
      ],
    );
  }
}
