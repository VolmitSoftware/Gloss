import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../attention/finding.dart';
import '../commands/key_handler.dart';
import '../commands/key_table.dart';
import '../frame/kit_words.dart';
import '../frame/tool.dart' show moveItems;
import '../l10n/hui_localizations.dart';
import '../logic/action_list.dart';
import '../logic/validation.dart';
import '../model/json_codec.dart' show huiDeepCopy;
import '../property/add_button.dart';
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/rows/property_row.dart';
import '../session/editor_session.dart';
import 'inner_rows.dart';
import 'kept_values.dart';

/// How an entry of an [EntryList] looks while it is closed.
final class EntryLook {
  const EntryLook(
    this.name, {
    this.summary,
    this.drawn,
    this.leading,
    this.marks = const <Widget>[],
    this.muted = false,
    this.menu = const <ArcaneMenuItem>[],
  });

  final String name;

  /// What it does, after its name.
  final String? summary;

  /// Stands in the row instead of the name, such as a text as the game draws
  /// it.
  final Widget? drawn;
  final Widget? leading;
  final List<Widget> marks;

  /// For entries that are never used.
  final bool muted;

  /// More entries of the "..." menu.
  final List<ArcaneMenuItem> menu;
}

/// What the settings of an entry can do with the list around it.
final class EntryTools {
  const EntryTools({
    required this.insert,
    required this.remove,
    required this.open,
    required this.length,
  });

  /// Puts an entry at a place and opens it.
  final void Function(int at, Object? value) insert;

  /// Deletes an entry and opens the one that is at [then] afterwards.
  final void Function(int index, {int? then}) remove;

  /// Opens another entry, for the arrow keys.
  final void Function(int index) open;
  final int length;
}

/// A list whose entries have settings of their own. They open in place, one at
/// a time, and move with the pointer and with Alt and the arrow keys.
class EntryList extends StatefulWidget {
  const EntryList({
    required this.part,
    required this.path,
    required this.label,
    required this.entry,
    required this.look,
    required this.empty,
    this.body,
    this.firstField,
    this.add,
    this.duplicates = true,
    this.moves = true,
    this.limit,
    this.least = 0,
    this.unique,
    super.key,
  });

  final PropertyContext part;

  /// The list, below [part].
  final JsonPath path;

  /// What the entries are, for a screen reader.
  final String label;

  /// What one of them is called in the history, in English.
  final String entry;
  final EntryLook Function(PropertyContext entry, int index) look;

  /// What shows under an open entry. Null for entries without settings.
  final Widget Function(PropertyContext entry, int index, EntryTools tools)?
  body;

  /// The control that takes the focus when an entry opens. Null leaves it on
  /// the row.
  final String? Function(PropertyContext entry)? firstField;

  /// What shows when there are none.
  final String empty;

  /// The control that adds an entry; it calls its argument with the new one.
  final Widget Function(void Function(Object? value) add)? add;
  final bool duplicates, moves;

  /// How many the server takes, and how many there have to be.
  final int? limit;
  final int least;

  /// Changes a copy so that the list may have it, such as its id.
  final Object? Function(Object? copy, List<Object?> all)? unique;

  @override
  State<EntryList> createState() => _EntryListState();
}

int _entries = 0;

class _EntryListState extends State<EntryList> {
  /// A name for each entry that moves with it.
  final List<int> _ids = <int>[];
  int? _open;
  int _shown = 0;

  PropertyContext get _part => widget.part;
  JsonPath get _place => _part.root.join(widget.path);
  EditorSession get _session => _part.session;

  String? get _document => _part.workspace.workspace.activeId;

  List<Object?> get _list => switch (_part.value(widget.path)) {
    final List<Object?> list => list,
    _ => const <Object?>[],
  };

  @override
  void initState() {
    super.initState();
    _open = _session.ui.openEntry(_document, _place);
  }

  void _setOpen(int? index) {
    _open = index;
    _session.ui.keepEntry(_document, _place, index);
    PageWindow.of(context).afterBuild(_session.ui.tellEntry);
  }

  void _match(int length) {
    while (_ids.length < length) {
      _ids.add(_entries++);
    }
    if (_ids.length > length) _ids.removeRange(length, _ids.length);
    if (_open != null && _open! >= length) _setOpen(null);
  }

  /// Opens the entry that somebody asked for, such as the one of a problem.
  void _follow(LitPath? lit, int length) {
    if (lit == null || lit.path == null || lit.number == _shown) return;
    _shown = lit.number;
    final JsonPath? below = lit.path!.from(_place);
    if (below == null || below.isDocument) return;
    if (below.steps.first case final int index when index < length) {
      _setOpen(index);
    }
  }

  void _moved() => KeptValues.moved(_part, _place);

  void _tell(String? problem) {
    if (problem != null) _session.messages.problem(problem, slot: 'entry');
  }

  void _add(Object? value) => _insert(_list.length, value);

  void _insert(int at, Object? value) {
    final String? problem = _part.document.insert(
      _place,
      at,
      value,
      step: 'add ${widget.entry}',
    );
    _tell(problem);
    if (problem != null) return;
    _moved();
    _ids.insert(at, _entries++);
    if (widget.body != null) _setOpen(at);
    if (mounted) setState(() {});
    _focusEntry(at);
  }

  /// Gives the focus to the settings of an entry, or to its row.
  void _focusEntry(int index) => _session.focus(
    (_open == index
            ? widget.firstField?.call(_part.below(widget.path.at(index)))
            : null) ??
        _rowId(index),
  );

  void _tap(int index) {
    final bool opens = _open != index;
    setState(() => _setOpen(opens ? index : null));
    if (opens) _focusEntry(index);
  }

  void _openAt(int index) {
    if (index < 0 || index >= _ids.length) return;
    setState(() => _setOpen(index));
    _focusEntry(index);
  }

  void _duplicate(int index) {
    final List<Object?> list = _list;
    Object? copy = huiDeepCopy(list[index]);
    copy = widget.unique?.call(copy, list) ?? copy;
    final String? problem = _part.document.insert(
      _place,
      index + 1,
      copy,
      step: 'duplicate ${widget.entry}',
    );
    _tell(problem);
    if (problem != null) return;
    _moved();
    _ids.insert(index + 1, _entries++);
    if (_open != null) _setOpen(index + 1);
    if (mounted) setState(() {});
    _focusEntry(index + 1);
  }

  bool _onKey(KeyPress press, String id) {
    if (KeyCommands(_session).letter(press)) return true;
    final int all = _ids.length;
    final int index = List<String>.generate(all, _rowId).indexOf(id);
    if (index < 0 || _part.locked) return false;
    if (KeyTable.of('delete').key.matches(press) && all > widget.least) {
      final PropertyContext entry = _part.below(widget.path.at(index));
      _remove(index, widget.look(entry, index).name);
      return true;
    }
    if (KeyTable.of('duplicate').key.matches(press) && _copies(all)) {
      _duplicate(index);
      return true;
    }
    return false;
  }

  bool _isFull(int length) => widget.limit != null && length >= widget.limit!;

  bool _copies(int length) => widget.duplicates && !_isFull(length);

  void _move(int from, int to) {
    final String? problem = _part.document.move(
      _place,
      from,
      to,
      step: 'move ${widget.entry}',
    );
    _tell(problem);
    if (problem != null) return;
    _moved();
    _ids.insert(to, _ids.removeAt(from));
    _setOpen(openRowAfterMove(_open, from: from, to: to));
    if (mounted) setState(() {});
  }

  void _remove(int index, String name, {int? then}) {
    final String? problem = _part.document.remove(
      _place.at(index),
      step: 'delete ${widget.entry}',
    );
    _tell(problem);
    if (problem != null) return;
    _moved();
    _ids.removeAt(index);
    _setOpen(openRowAfterRemove(_open, removed: index));
    if (mounted) setState(() {});
    _session.messages.undoStep(
      huiText('Deleted {name}', <String, Object?>{'name': name}),
      _part.workspace.store,
      slot: 'entry',
    );
    final int left = _ids.length;
    if (then != null && then >= 0 && then < left) return _openAt(then);
    if (left > 0) _focusEntry(index < left ? index : left - 1);
  }

  static const BoxStyle _body = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    minWidth: Length.zero,
  );

  String _rowId(int index) => 'entry-${_place.text}-${_ids[index]}';

  @override
  Widget build(BuildContext context) {
    final List<Object?> list = _list;
    _match(list.length);
    _follow(LitPath.of(context), list.length);
    final bool locked = _part.locked;
    final bool full = _isFull(list.length);
    final Widget? add = locked || full ? null : widget.add?.call(_add);
    if (list.isEmpty) {
      return _Empty(widget.empty, add: add);
    }
    return WorkOrder(
      label: widget.label,
      words: KitWords.list,
      onMove: locked || !widget.moves ? null : _move,
      add: add,
      items: <WorkOrderItem>[
        for (int index = 0; index < list.length; index++)
          _item(context, index, locked: locked, all: list.length),
      ],
      onKey: _onKey,
    );
  }

  WorkOrderItem _item(
    BuildContext context,
    int index, {
    required bool locked,
    required int all,
  }) {
    final PropertyContext entry = _part.below(widget.path.at(index));
    final EntryLook look = widget.look(entry, index);
    final bool opens = widget.body != null;
    final bool open = opens && _open == index;
    final HuiIssue? worst = open ? null : worstBelow(context, _place.at(index));
    final String title = look.summary == null || look.summary!.isEmpty
        ? look.name
        : '${look.name} ${look.summary}'.trim();
    final bool removes = !locked && all > widget.least;
    return WorkOrderItem(
      WorkRow(
        id: _rowId(index),
        name: '${index + 1}. $title',
        content: EntryName(index: index, look: look),
        marks: look.marks,
        note: worst?.message,
        tone: worst?.severity.tone ?? WorkTone.neutral,
        expanded: opens ? open : null,
        onTap: opens ? () => _tap(index) : null,
        keepsTools: true,
        tools: <Widget>[
          if (removes)
            IconButton(
              icon: ArcaneIcon.x(size: IconSize.sm),
              size: ButtonSize.iconSm,
              tooltip: huiText('Delete'),
              semanticLabel: huiText('Delete {name}', <String, Object?>{
                'name': '${index + 1}. ${look.name}',
              }),
              onPressed: () => _remove(index, look.name),
            ),
        ],
        menuLabel: KitWords.menuOf,
        menu: <ArcaneMenuItem>[
          if (!locked) ...<ArcaneMenuItem>[
            ...look.menu,
            if (_copies(all))
              MenuItemAction(
                label: huiText('Duplicate'),
                icon: ArcaneIcon.copy(size: IconSize.sm),
                onSelect: () => _duplicate(index),
              ),
            if (widget.moves)
              ...moveItems(up: index > 0, down: index < all - 1),
          ],
        ],
      ),
      builder: opens
          ? () => StyledBox(
              // Its fields have short names, so the group says which one.
              semantics: BoxSemantics(
                role: BoxRole.group,
                label: '${index + 1}. $title',
              ),
              styles: const <BoxStyle>[_body],
              children: <Widget>[
                widget.body!(
                  entry,
                  index,
                  EntryTools(
                    insert: _insert,
                    remove: (int at, {int? then}) =>
                        _remove(at, look.name, then: then),
                    open: _openAt,
                    length: all,
                  ),
                ),
              ],
            )
          : null,
    );
  }
}

/// The line of a closed entry: its place, its name and what it does.
class EntryName extends StatelessWidget {
  const EntryName({required this.index, required this.look, super.key});

  final int index;
  final EntryLook look;

  static const BoxStyle _line = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.baseline,
    columnGap: Length.px(6),
    grow: 1,
    minWidth: Length.zero,
  );
  static const BoxStyle _number = BoxStyle(
    shrink: 0,
    fontSize: Length.rem(.75),
    tabularFigures: true,
  );
  static const BoxStyle _picture = BoxStyle(
    alignSelf: BoxAlign.center,
    shrink: 0,
  );
  static const BoxStyle _name = BoxStyle(shrink: 0);
  static const BoxStyle _summary = BoxStyle(
    display: BoxDisplay.block,
    grow: 1,
    basis: Length.zero,
    minWidth: Length.zero,
    whiteSpace: WhiteSpace.nowrap,
    overflowX: BoxOverflow.hidden,
    ellipsis: true,
  );

  @override
  Widget build(BuildContext context) {
    final BoxStyle muted = BoxStyle(color: WorkColors.of(context).muted);
    return StyledBox(
      styles: const <BoxStyle>[_line],
      children: <Widget>[
        StyledBox.text('${index + 1}', styles: <BoxStyle>[_number, muted]),
        if (look.leading case final Widget leading)
          StyledBox(
            styles: const <BoxStyle>[_picture],
            children: <Widget>[leading],
          ),
        if (look.drawn case final Widget drawn)
          drawn
        else if (look.name.isNotEmpty)
          StyledBox.text(
            look.name,
            styles: <BoxStyle>[
              if (look.summary == null) _summary else _name,
              if (look.muted) muted,
            ],
          ),
        if (look.summary case final String summary)
          StyledBox.text(summary, styles: <BoxStyle>[_summary, muted]),
      ],
    );
  }
}

/// A list without entries: what is missing, and the way to add one.
class _Empty extends StatelessWidget {
  const _Empty(this.text, {this.add});

  final String text;
  final Widget? add;

  static const BoxStyle _text = BoxStyle(
    padding: Insets.symmetric(horizontal: Length.px(8), vertical: Length.px(6)),
  );

  @override
  Widget build(BuildContext context) => StyledBox(
    children: <Widget>[
      StyledBox.text(
        text,
        styles: <BoxStyle>[
          _text,
          BoxStyle(color: WorkColors.of(context).muted),
        ],
      ),
      if (add case final Widget add)
        StyledBox(
          styles: const <BoxStyle>[AddButton.place],
          children: <Widget>[add],
        ),
    ],
  );
}
