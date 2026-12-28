import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../commands/key_table.dart' show Shortcut;
import '../frame/dialog_box.dart';
import '../l10n/hui_localizations.dart';
import '../session/editor_scope.dart';
import 'findings.dart';

/// Finds documents, parts, settings and commands. It shows while
/// `session.ui.searchOpen` is set.
///
/// The focus stays in the field. The arrow keys move the mark through the
/// results, and Enter takes the marked one.
class SearchPalette extends StatefulWidget {
  const SearchPalette({super.key});

  @override
  State<SearchPalette> createState() => _SearchPaletteState();
}

class _SearchPaletteState extends State<SearchPalette> {
  static const String _list = 'search-results';

  String _query = '';
  int _marked = 0;

  /// The dialog stands over everything, so nothing under it changes what can
  /// be found.
  late final SearchIndex _index = SearchIndex.of(EditorScope.of(context));
  late SearchResults _found = _index.find('');

  void _type(String text) => setState(() {
    _query = text;
    _marked = 0;
    _found = _index.find(text);
  });

  void _mark(int index) {
    if (index == _marked) return;
    setState(() => _marked = index);
    PageWindow.of(context).afterBuild(() {
      if (mounted) PageWindow.of(context).reveal(_row(index), nearest: true);
    });
  }

  static String _row(int index) => 'search-result-$index';

  bool _key(KeyPress press) {
    if (press.alt || press.control || press.meta) return false;
    final int shown = _found.rows.length;
    if (shown == 0) return false;
    switch (press.key) {
      case BoxKey.arrowDown:
        _mark((_marked + 1) % shown);
      case BoxKey.arrowUp:
        _mark((_marked - 1) % shown);
      case BoxKey.pageDown:
        _mark((_marked + 10).clamp(0, shown - 1));
      case BoxKey.pageUp:
        _mark((_marked - 10).clamp(0, shown - 1));
      case BoxKey.enter:
        _run(_found.rows[_marked]);
      default:
        return false;
    }
    return true;
  }

  /// Closes first: what runs may open a dialog, and the focus goes there.
  void _run(Finding result) {
    EditorScope.of(context).ui.searchOpen = false;
    result.run();
  }

  @override
  Widget build(BuildContext context) {
    final WorkColors c = WorkColors.of(context);
    final _Ink ink = _Ink.of(c);
    final FieldLook look = FieldLook(c);
    final List<Finding> found = _found.rows;
    return DialogBox(
      title: huiText('Search'),
      width: 640,
      nearTop: true,
      child: StyledBox(
        styles: const <BoxStyle>[_column],
        children: <Widget>[
          // Escape closes the dialog, while a WorkSearch would empty itself.
          StyledBox(
            styles: <BoxStyle>[
              FieldStyles.frame,
              FieldStyles.row,
              _frame,
              look.frame(),
            ],
            children: <Widget>[
              Icon.catalogue(
                ArcaneIcon.search,
                size: IconSize.sm,
                tint: c.muted,
              ),
              StyledField(
                id: 'search-field',
                type: TextInputType.search,
                value: _query,
                placeholder: huiText('Documents, settings and commands'),
                semantics: BoxSemantics(
                  role: BoxRole.combobox,
                  label: huiText('Search'),
                  expanded: true,
                  popup: BoxPopup.listbox,
                  controls: _list,
                  activeChild: found.isEmpty ? null : _row(_marked),
                ),
                autocomplete: 'off',
                spellcheck: false,
                autofocus: true,
                onChanged: _type,
                onKey: _key,
                styles: const <BoxStyle>[FieldStyles.line],
                placeholderStyle: look.muted,
              ),
            ],
          ),
          StyledBox(
            styles: const <BoxStyle>[_scroll],
            children: <Widget>[
              StyledBox(
                id: _list,
                semantics: BoxSemantics(
                  role: BoxRole.listbox,
                  label: huiText('Search'),
                ),
                children: <Widget>[
                  for (final FindingGroup group in FindingGroup.values)
                    if (found.any((Finding one) => one.group == group))
                      _group(group, found, ink),
                ],
              ),
              if (found.isEmpty)
                StyledBox.text(
                  huiText('Nothing matches'),
                  semantics: const BoxSemantics(role: BoxRole.status),
                  styles: <BoxStyle>[_last, ink.muted],
                )
              else if (_found.more > 0)
                StyledBox.text(
                  huiText('{count} more, type to narrow', <String, Object?>{
                    'count': _found.more,
                  }),
                  styles: <BoxStyle>[_last, ink.muted],
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _group(FindingGroup group, List<Finding> found, _Ink ink) => StyledBox(
    semantics: BoxSemantics(role: BoxRole.group, label: group.label.text),
    children: <Widget>[
      StyledBox.text(
        group.label.text,
        semantics: BoxSemantics.decoration,
        styles: <BoxStyle>[_heading, ink.muted],
      ),
      for (int index = 0; index < found.length; index++)
        if (found[index].group == group)
          _FindingRow(
            found[index],
            id: _row(index),
            marked: index == _marked,
            onRun: () => _run(found[index]),
          ),
    ],
  );

  static const BoxStyle _frame = BoxStyle(
    columnGap: Length.px(6),
    padding: Insets.symmetric(horizontal: Length.px(7)),
  );
  static const BoxStyle _heading = BoxStyle(
    display: BoxDisplay.block,
    fontSize: Length.rem(.75),
    weight: 600,
    padding: Insets.only(
      left: Length.px(8),
      right: Length.px(8),
      top: Length.px(8),
      bottom: Length.px(4),
    ),
  );
  static const BoxStyle _column = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(8),
    minWidth: Length.zero,
  );

  /// As high with one result as with many, so nothing jumps while somebody
  /// types.
  static const BoxStyle _scroll = BoxStyle(
    height: Length.dvh(52),
    overflowY: BoxOverflow.auto,
    on: <BoxOn>[
      // What the title and the field leave of the screen of a phone.
      BoxOn(
        BoxWhen.atMost(ArcaneDialog.phoneWidth),
        BoxStyle(
          height: Length.sum(<Length>[Length.dvh(100), Length.px(-134)]),
        ),
      ),
    ],
  );
  static const BoxStyle _last = BoxStyle(
    padding: Insets.symmetric(horizontal: Length.px(8), vertical: Length.px(4)),
  );
}

class _FindingRow extends StatelessWidget {
  const _FindingRow(
    this.result, {
    required this.id,
    required this.marked,
    required this.onRun,
  });

  final Finding result;
  final String id;
  final bool marked;
  final VoidCallback onRun;

  @override
  Widget build(BuildContext context) {
    final WorkColors c = WorkColors.of(context);
    final _Ink ink = _Ink.of(c);
    return StyledBox(
      id: id,
      semantics: BoxSemantics(role: BoxRole.option, selected: marked),
      onTap: onRun,
      styles: <BoxStyle>[_row, marked ? ink.marked : ink.plain],
      children: <Widget>[
        StyledBox(
          semantics: BoxSemantics.decoration,
          styles: <BoxStyle>[_icon, ink.muted],
          children: <Widget>[?result.icon?.sized(IconSize.sm)],
        ),
        StyledBox.text(result.label, styles: const <BoxStyle>[_label]),
        StyledBox.text(result.detail, styles: <BoxStyle>[_detail, ink.muted]),
        if (result.shortcut case final Shortcut shortcut)
          if (PageWindow.of(context).hovers)
            WorkKeys(shortcut.key.words(context)),
      ],
    );
  }

  static const BoxStyle _row = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(8),
    minHeight: Length.px(WorkSize.row),
    shrink: 0,
    padding: Insets.symmetric(horizontal: Length.px(8)),
    corners: BoxCorners.all(Length.px(4)),
    cursor: BoxCursor.pointer,
    on: <BoxOn>[
      BoxOn(BoxWhen.coarsePointer, BoxStyle(minHeight: Length.px(44))),
    ],
  );
  // As wide without an icon, so that the names stand under each other.
  static const BoxStyle _icon = BoxStyle(width: Length.px(16), shrink: 0);
  static const BoxStyle _label = BoxStyle(
    grow: 1,
    basis: Length.zero,
    minWidth: Length.zero,
    whiteSpace: WhiteSpace.nowrap,
    overflowX: BoxOverflow.hidden,
    ellipsis: true,
  );
  static const BoxStyle _detail = BoxStyle(
    fontSize: Length.rem(.75),
    whiteSpace: WhiteSpace.nowrap,
    shrink: 0,
  );
}

/// The colours of Search in one theme.
final class _Ink {
  _Ink(WorkColors c)
    : muted = BoxStyle(color: c.muted),
      marked = BoxStyle(background: c.selected),
      plain = BoxStyle(
        on: <BoxOn>[BoxOn(BoxWhen.hovered, BoxStyle(background: c.hover))],
      );

  static final Expando<_Ink> _known = Expando<_Ink>();
  static _Ink of(WorkColors c) => _known[c] ??= _Ink(c);

  final BoxStyle muted, marked, plain;
}
