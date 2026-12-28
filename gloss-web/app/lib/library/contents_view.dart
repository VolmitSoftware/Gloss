import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../attention/problem_count.dart';
import '../commands/key_handler.dart';
import '../commands/key_table.dart';
import '../doctype/doctype.dart';
import '../frame/document_body.dart' show column;
import '../frame/kit_words.dart';
import '../frame/tool.dart' show moveItems;
import '../kinds/menu/menu_spec.dart';
import '../l10n/hui_localizations.dart';
import '../logic/validation.dart';
import '../property/add_button.dart';
import '../property/document_editor.dart' show PlacedIssue;
import '../property/json_path.dart';
import '../property/part_menu.dart';
import '../property/part_tree.dart';
import '../property/specs.dart';
import '../session/editor_mode.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../session/watch.dart';
import '../state/editor_store.dart';
import '../state/notifier.dart';
import 'contents_lines.dart';
import 'row_parts.dart';

/// The parts of the open document. A press opens one for editing.
class ContentsView extends StatefulWidget {
  const ContentsView({super.key});

  @override
  State<ContentsView> createState() => _ContentsViewState();
}

class _ContentsViewState extends State<ContentsView> {
  final WorkListPlace _place = WorkListPlace();

  /// The part that was brought into sight last, and its document.
  (String?, PartRef)? _followed;

  /// Whether the next part that opens gets the focus, as the copy of the one
  /// that has it.
  bool _takesFocus = false;

  @override
  Widget build(BuildContext context) => WatchOpen<Object>(
    also: (EditorSession session, OpenWorkspace open) => <Listenable>[
      ?open.sync,
      ?open.sync?.progressChanges,
    ],
    pick: (EditorSession session, OpenWorkspace open) => (
      open.workspace.activeId,
      open.store.documentRevision,
      open.store.issues,
      open.store.openLookId,
      open.store.selectionIds.join('\n'),
      session.ui.part,
      session.ui.groupRevision,
      session.advanced,
      open.locked,
      open.store.unread,
      _isLoading(open),
    ),
    builder: (BuildContext context, OpenWorkspace open, Object _) =>
        _view(EditorScope.of(context), open),
  );

  static bool _isLoading(OpenWorkspace open) {
    final String? id = open.workspace.activeId;
    return id != null && (open.sync?.isLoading(id) ?? false);
  }

  Widget _view(EditorSession session, OpenWorkspace open) {
    final PartTree? parts = session.parts;
    if (parts == null) {
      return WorkEmpty(
        title: huiText('Nothing is open'),
        icon: ArcaneIcon.listTree,
      );
    }
    if (_isLoading(open)) return WorkLoading(open.workspace.active!.title);
    if (open.store.unread != null) {
      return WorkEmpty(
        title: huiText('Cannot be read'),
        icon: ArcaneIcon.fileX,
      );
    }
    final PartRef shown = session.ui.part;
    _follow(open.workspace.activeId, shown, parts, session);
    final List<ContentsLine> lines = contentsLines(
      parts,
      shown: shown,
      isOpen: session.ui.groupOpen,
    );
    return StyledBox(
      styles: const <BoxStyle>[column],
      children: <Widget>[
        StyledBox(
          styles: const <BoxStyle>[listRoom],
          children: <Widget>[
            _ContentsList(
              session: session,
              open: open,
              parts: parts,
              lines: lines,
              shown: shown,
              place: _place,
              onCopy: () => _takesFocus = true,
            ),
          ],
        ),
      ],
    );
  }

  /// Unfolds what a part lies in and scrolls to it when it was opened from
  /// somewhere else.
  void _follow(
    String? document,
    PartRef shown,
    PartTree parts,
    EditorSession session,
  ) {
    if (_followed == (document, shown)) return;
    final bool first = _followed?.$1 != document;
    _followed = (document, shown);
    if (shown.isDocument) return;
    PageWindow.of(context).afterBuild(() {
      if (!mounted || session.ui.part != shown) return;
      for (PartRef? above = shown; above != null; above = above.within) {
        final OpenPart? part = parts.find(above);
        if (part?.group case final PartGroup group
            when !first ||
                session.ui.groupOpen(_groupOf(parts, group)) == null) {
          session.ui.setGroup(_groupOf(parts, group), true);
        }
        if (above != shown &&
            session.ui.groupOpen(ContentsLine.partId(above)) == false) {
          session.ui.setGroup(ContentsLine.partId(above), true);
        }
      }
      _place.show(ContentsLine.partId(shown), focuses: _takesFocus);
      _takesFocus = false;
    });
  }

  static String _groupOf(PartTree parts, PartGroup group) =>
      ContentsLine.groupId(parts.spec, group);
}

/// The words of a line over the lists, with its picture at the edge of their
/// headings.
class _Pictured extends StatelessWidget {
  const _Pictured(this.icon, this.words, {required this.moved});

  final Widget icon, words;

  /// Whether the line has to move in by itself.
  final bool moved;

  static const BoxStyle _line = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(8),
    minWidth: Length.zero,
  );
  static const BoxStyle _in = BoxStyle(
    padding: Insets.only(start: Length.px(20)),
  );

  @override
  Widget build(BuildContext context) => StyledBox(
    tag: BoxTag.span,
    styles: <BoxStyle>[_line, if (moved) _in],
    children: <Widget>[
      icon,
      StyledBox(
        tag: BoxTag.span,
        styles: const <BoxStyle>[BoxStyle(minWidth: Length.zero)],
        children: <Widget>[words],
      ),
    ],
  );
}

class _ContentsList extends StatelessWidget {
  _ContentsList({
    required this.session,
    required this.open,
    required this.parts,
    required this.lines,
    required this.shown,
    required this.place,
    required this.onCopy,
  }) : byId = <String, ContentsLine>{
         for (final ContentsLine line in lines) line.id: line,
       };

  final EditorSession session;
  final OpenWorkspace open;
  final PartTree parts;
  final List<ContentsLine> lines;
  final PartRef shown;
  final WorkListPlace place;

  /// Before a key copies the part of a row.
  final VoidCallback onCopy;
  final Map<String, ContentsLine> byId;

  EditorStore get _store => open.store;
  bool get _writes => !open.locked;

  // --- the selection of a menu ----------------------------------------------------

  /// Only the components of a menu can be chosen several at a time.
  static bool _isComponent(ContentsLine line) =>
      line.type == ContentsLineKind.part &&
      line.group?.id == MenuSpec.components &&
      line.part!.isEntry;

  bool get _selects => _store.isMenuDoc;

  Set<String> get _selected {
    final Set<String> ids = _store.selectionIds;
    return <String>{
      for (final ContentsLine line in lines)
        if (_isComponent(line) && ids.contains(line.part!.ref.key)) line.id,
    };
  }

  void _select(Set<String> rows) {
    final List<String> ids = <String>[
      for (final ContentsLine line in lines)
        if (rows.contains(line.id) && _isComponent(line)) line.part!.ref.key,
    ];
    // One component stays open until another part is.
    if (ids.isEmpty && _store.selectionIds.length < 2) return;
    _store.selectMany(ids);
  }

  bool _isInSelection(ContentsLine line) =>
      _isComponent(line) &&
      _store.selectionIds.length > 1 &&
      _store.isSelected(line.part!.ref.key);

  // --- what a press and a key do ----------------------------------------------------

  void _press(ContentsLine line) {
    final OpenPart part = line.part!;
    final EditorView view = _store.view;
    if (line.settings case final GroupSpec group) {
      final JsonPath? first = placesOf(part, group).firstOrNull;
      if (view == EditorView.code) {
        session.ui.openPart(part.ref, reveal: first);
      } else {
        session.editPart(part.ref);
        if (first != null) session.ui.openPart(part.ref, reveal: first);
      }
    } else if (view == EditorView.code) {
      session.ui.openPart(part.ref, reveal: part.context.root);
    } else if (view == EditorView.preview && !session.ui.sideCovers) {
      session.ui.openPart(part.ref);
    } else {
      session.editPart(part.ref);
    }
    if (session.ui.sideCovers) session.ui.sideDrawer = false;
  }

  bool _onKey(KeyPress press, String id) {
    if (KeyCommands(session).letter(press)) return true;
    final ContentsLine? line = byId[id];
    if (line == null) return false;
    final bool plain =
        !press.control && !press.meta && !press.alt && !press.shift;
    final OpenPart? part = line.type == ContentsLineKind.part
        ? line.part
        : null;
    // Only the first line stands for the document, whose name F2 changes
    // everywhere else.
    if (plain &&
        press.place == 'f2' &&
        line.type != ContentsLineKind.document) {
      if (_writes && part != null) session.editName(part, back: _toOpenPart);
      return true;
    }
    if (part == null || !part.isEntry || !_writes) return false;
    if (KeyTable.of('delete').key.matches(press)) {
      _delete(line);
      return true;
    }
    if (KeyTable.of('duplicate').key.matches(press)) {
      onCopy();
      if (_isInSelection(line)) {
        session.commands.arrange?.duplicate();
      } else {
        parts.duplicate(part);
      }
      return true;
    }
    return false;
  }

  /// The open part may have another name by now.
  void _toOpenPart() =>
      place.show(ContentsLine.partId(session.ui.part), focuses: true);

  void _delete(ContentsLine line) {
    if (_isInSelection(line)) {
      session.commands.arrange?.delete();
    } else {
      parts.delete(line.part!);
    }
  }

  // --- the order ----------------------------------------------------------------------

  /// Whether a line has one beside it to change places with.
  bool get _moves {
    if (!_writes) return false;
    final Set<(PartGroup, PartRef?)> seen = <(PartGroup, PartRef?)>{};
    return lines.any(
      (ContentsLine line) =>
          line.type == ContentsLineKind.part &&
          line.group!.ordered &&
          line.part!.isEntry &&
          !seen.add((line.group!, line.part!.ref.within)),
    );
  }

  void _move(int from, int to) {
    final int? place = landingOf(lines, from, to);
    if (place != null) parts.move(lines[from].part!, place);
  }

  /// The list sets a row that folds apart from the others, but only while it
  /// has one.
  bool get _folds => lines.any((ContentsLine line) => line.open != null);

  @override
  Widget build(BuildContext context) => WorkLongList(
    // The rows of one document would keep room for those of another.
    key: ValueKey<String?>(open.workspace.activeId),
    label: huiText('Contents'),
    place: place,
    words: KitWords.list,
    ids: <String>[for (final ContentsLine line in lines) line.id],
    row: (int index) => _row(context, lines[index]),
    selected: _selects ? _selected : null,
    onSelected: _selects ? _select : null,
    checks: false,
    onMove: _moves ? _move : null,
    canMove: _moves
        ? (int from, int to) => landingOf(lines, from, to) != null
        : null,
    onKey: _onKey,
  );

  WorkRow _row(BuildContext context, ContentsLine line) => switch (line.type) {
    ContentsLineKind.document => WorkRow(
      id: line.id,
      name: line.name,
      content: _Pictured(
        DocumentTypeRegistry.of(parts.spec.kind).railIcon(),
        RowText(line.name),
        moved: !_folds,
      ),
      active: shown.isDocument,
      marks: problemMarks(_ownProblems),
      onTap: () => _press(line),
    ),
    ContentsLineKind.group => _heading(line),
    ContentsLineKind.part => _part(context, line),
    ContentsLineKind.settings => WorkRow(
      id: line.id,
      depth: 1,
      name: line.name,
      marks: problemMarks(
        ProblemCount.of(_below(placesOf(line.part!, line.settings!))),
      ),
      onTap: () => _press(line),
    ),
    ContentsLineKind.advanced => _advanced(line),
  };

  WorkRow _advanced(ContentsLine line) {
    final String text = parts.spec.groups.isEmpty
        ? huiPlural(
            'library.in_advanced',
            line.count,
            oneEnglish: '{count} in Advanced',
            otherEnglish: '{count} in Advanced',
          )
        : huiPlural(
            'contents.in_advanced',
            line.count,
            oneEnglish: '{count} part in Advanced',
            otherEnglish: '{count} parts in Advanced',
          );
    return WorkRow(
      id: line.id,
      name: text,
      content: _Pictured(
        ArcaneIcon.layers(size: IconSize.sm),
        RowText(text, muted: true),
        moved: !_folds,
      ),
      onTap: () => session.setMode(EditorMode.advanced),
    );
  }

  WorkRow _heading(ContentsLine line) => WorkRow(
    id: line.id,
    name: line.name,
    content: RowText(line.name, strong: true),
    expanded: line.open,
    onExpand: (bool open) => session.ui.setGroup(line.id, open),
    marks: <Widget>[
      if (line.open == false) ...<Widget>[
        ...problemMarks(
          ProblemCount.of(
            _below(<JsonPath>[
              for (final OpenPart part in parts.entries(
                line.group!,
                within: line.within,
              ))
                if (part.isEntry) part.context.root,
            ]),
          ),
        ),
        WorkCount(line.count),
      ],
    ],
    tools: _adds(<PartGroup>[line.group!], line.within, line.name),
    keepsTools: true,
    menuLabel: KitWords.menuOf,
  );

  /// "+", as a button for one kind of part and as a menu for several.
  List<Widget> _adds(List<PartGroup> groups, OpenPart? within, String name) {
    if (!_writes) return const <Widget>[];
    final List<(PartGroup, PartAdd)> adds = <(PartGroup, PartAdd)>[
      for (final PartGroup group in groups)
        for (final PartAdd add in group.add)
          if (session.advanced || !add.advanced) (group, add),
    ];
    if (adds.isEmpty) return const <Widget>[];
    void run((PartGroup, PartAdd) add) {
      if (!parts.add(add.$1, add.$2, within: within)) return;
      // A new part is there to be filled in.
      if (_store.view != EditorView.code) session.editPart(session.ui.part);
      if (session.ui.sideCovers) session.ui.sideDrawer = false;
    }

    final Widget button = IconButton(
      icon: ArcaneIcon.plus(size: IconSize.sm),
      size: ButtonSize.iconSm,
      tooltip: adds.length == 1
          ? addText(adds.single.$2.label.text)
          : huiText('Add to {name}', <String, Object?>{'name': name}),
      onPressed: adds.length == 1 ? () => run(adds.single) : null,
    );
    if (adds.length == 1) return <Widget>[button];
    return <Widget>[
      ArcaneDropdownMenu(
        trigger: button,
        items: <ArcaneMenuItem>[
          for (final (PartGroup, PartAdd) add in adds)
            MenuItemAction(
              label: add.$2.label.text,
              icon: add.$2.icon?.call(size: IconSize.sm),
              onSelect: () => run(add),
            ),
        ],
      ),
    ];
  }

  WorkRow _part(BuildContext context, ContentsLine line) {
    final OpenPart part = line.part!;
    final PartLine words = part.line;
    final List<PartGroup> below = <PartGroup>[
      if (line.group!.id != parts.spec.looks?.id)
        for (final PartGroup group in line.group!.below)
          if (session.advanced || !group.advanced) group,
    ];
    final List<Widget> adds = _adds(below, part, words.name);
    return WorkRow(
      id: line.id,
      depth: line.depth,
      name: words.name,
      content: words.note == null && !words.muted
          ? tipOf(words.name)
          : RowText(words.name, note: words.note, muted: words.muted),
      leading: words.leading ?? words.icon?.call(size: IconSize.sm),
      active: part.ref == shown,
      expanded: line.open,
      onExpand: line.open == null
          ? null
          : (bool open) => session.ui.setGroup(line.id, open),
      foldLabel: KitWords.contentsOf,
      onTap: () => _press(line),
      marks: marksBesideMenu(
        problemMarks(
          ProblemCount.of(
            part.isEntry
                ? open.document.problemsBelow(part.context.root)
                : _below(<JsonPath>[
                    for (final GroupSpec group in part.page.groups)
                      ...placesOf(part, group),
                  ]),
          ),
        ),
      ),
      tools: adds,
      keepsTools: adds.isNotEmpty,
      menu: _menu(context, line),
      menuLabel: KitWords.menuOf,
    );
  }

  List<ArcaneMenuItem> _menu(BuildContext context, ContentsLine line) {
    final OpenPart part = line.part!;
    final List<ArcaneMenuItem> all = _isInSelection(line)
        ? _selectionMenu()
        : partMenu(parts, part);
    final bool moves =
        _writes && line.group!.ordered && part.isEntry && !_isInSelection(line);
    final int at = all.lastIndexWhere(
      (ArcaneMenuItem item) => item is MenuItemSeparator,
    );
    final List<ArcaneMenuItem> more = <ArcaneMenuItem>[
      // A finger has no key to hold.
      if (_isComponent(line) &&
          !_isInSelection(line) &&
          !PageWindow.of(context).hovers &&
          _store.selectionIds.isNotEmpty &&
          !_store.isSelected(part.ref.key))
        MenuItemAction(
          label: huiText('Add to selection'),
          icon: ArcaneIcon.circlePlus(size: IconSize.sm),
          onSelect: () => _store.addToSelection(part.ref.key),
        ),
      if (moves) ..._moveItems(part),
    ];
    if (more.isEmpty) return all;
    return at < 0
        ? <ArcaneMenuItem>[
            ...all,
            if (all.isNotEmpty) const MenuItemSeparator(),
            ...more,
          ]
        : <ArcaneMenuItem>[
            ...all.take(at),
            const MenuItemSeparator(),
            ...more,
            ...all.skip(at),
          ];
  }

  List<ArcaneMenuItem> _moveItems(OpenPart part) => <ArcaneMenuItem>[
    ...moveItems(),
    MenuItemAction(
      label: huiText('Move to top'),
      icon: ArcaneIcon.arrowUpToLine(size: IconSize.sm),
      onSelect: () => parts.move(part, 0),
    ),
    MenuItemAction(
      label: huiText('Move to bottom'),
      icon: ArcaneIcon.arrowDownToLine(size: IconSize.sm),
      onSelect: () => parts.move(part, _lastPlaceOf(part)),
    ),
  ];

  int _lastPlaceOf(OpenPart part) =>
      switch (open.document.read(part.context.root.parent!)) {
        final List<Object?> list => list.length - 1,
        _ => 0,
      };

  List<ArcaneMenuItem> _selectionMenu() => <ArcaneMenuItem>[
    if (_writes) ...<ArcaneMenuItem>[
      MenuItemAction(
        label: huiText('Duplicate'),
        icon: ArcaneIcon.copy(size: IconSize.sm),
        onSelect: () => session.commands.arrange?.duplicate(),
      ),
      const MenuItemSeparator(),
      MenuItemAction(
        label: huiText('Delete'),
        icon: ArcaneIcon.trash2(size: IconSize.sm),
        destructive: true,
        onSelect: () => session.commands.arrange?.delete(),
      ),
    ],
  ];

  // --- the problems --------------------------------------------------------------------

  Iterable<HuiIssue> _below(Iterable<JsonPath> places) {
    final List<PlacedIssue> all = open.document.problems;
    if (all.isEmpty) return const <HuiIssue>[];
    final List<JsonPath> paths = places.toList();
    return <HuiIssue>[
      for (final PlacedIssue placed in all)
        if (paths.any((JsonPath path) => path.contains(placed.path)))
          placed.issue,
    ];
  }

  /// The problems that no line under the document counts.
  late final ProblemCount _ownProblems = _readOwnProblems();
  ProblemCount _readOwnProblems() {
    final List<PlacedIssue> all = open.document.problems;
    if (all.isEmpty || parts.spec.groups.isEmpty) return ProblemCount.none;
    return ProblemCount.of(<HuiIssue>[
      for (final PlacedIssue placed in all)
        if (parts.partAt(placed.path).ref.isDocument) placed.issue,
    ]);
  }
}
