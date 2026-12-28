import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../attention/finding.dart';
import '../../frame/reading_order.dart';
import '../../l10n/hui_localizations.dart';
import '../../logic/validation.dart';
import '../json_path.dart';
import '../property_context.dart';
import '../specs.dart';
import 'property_row.dart';

/// Settings inside one value. They open in place, one step deeper in tone.
final class GroupRow extends RowSpec {
  const GroupRow(
    super.path,
    super.label,
    this.rows, {
    super.help,
    super.advanced,
    super.shownWhen,
  });

  /// Their paths are seen from the part, not from this row.
  final List<RowSpec> rows;

  @override
  List<JsonPath> get paths => <JsonPath>[
    path,
    for (final RowSpec row in rows) ...row.paths,
  ];

  @override
  Object? watch(PropertyContext context) => (
    super.watch(context),
    context.session.ui.groupOpen(_key(context)),
    <Object?>[for (final RowSpec row in rows) row.watch(context)].join('|'),
  );

  @override
  Iterable<(PropertyContext, RowSpec)> inside(PropertyContext context) =>
      <(PropertyContext, RowSpec)>[
        for (final RowSpec row in rows) (context, row),
      ];

  String _key(PropertyContext context) =>
      '${context.kind.name}/${context.modelPath.join(path).text}';

  @override
  Widget build(PropertyContext context) => _Group(this, context);
}

class _Group extends StatelessWidget {
  const _Group(this.spec, this.context);

  final GroupRow spec;
  final PropertyContext context;

  @override
  Widget build(BuildContext tree) {
    final List<RowSpec> rows = spec.rows;
    final String key = spec._key(context);
    final bool open = context.session.ui.groupOpen(key) ?? false;
    final HuiIssue? worst = open
        ? null
        : RowProblems.worst(RowProblems.under(tree, context, spec));
    final List<RowSpec> shown = <RowSpec>[
      for (final RowSpec row in rows)
        if ((context.advanced || !row.advanced) &&
            (row.shownWhen?.call(context) ?? true))
          row,
    ];
    final int set = shown
        .where((RowSpec row) => row.paths.any(context.isWritten))
        .length;
    return StyledBox(
      styles: const <BoxStyle>[
        BoxStyle(display: BoxDisplay.flex, direction: FlexDirection.column),
      ],
      children: <Widget>[
        WorkProperty(
          label: labelOf(context, spec),
          problem: worst.asProblem,
          warning: worst.asWarning,
          note: worst.asNote,
          control: FoldButton(
            name: labelOf(context, spec),
            set: set,
            open: open,
            onToggle: () => context.session.ui.setGroup(key, !open),
          ),
        ),
        if (open)
          WorkFade(
            show: key,
            child: WorkProperties(
              depth: 1,
              children: <Widget>[
                for (final RowSpec row in shown) row.build(context),
              ],
            ),
          ),
      ],
    );
  }
}

/// Opens the settings inside a row and says how many of them the file has.
class FoldButton extends StatelessWidget {
  const FoldButton({
    required this.name,
    required this.set,
    required this.open,
    required this.onToggle,
    super.key,
  });

  final String name;
  final int set;
  final bool open;
  final VoidCallback onToggle;

  /// The arrow stands on the edge of the fields above and below, and only the
  /// ground under the pointer reaches past it.
  static const BoxStyle _box = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(6),
    minHeight: Length.px(WorkSize.row),
    margin: Insets.only(start: Length.px(-4)),
    padding: Insets.only(start: Length.px(4), end: Length.px(8)),
    corners: BoxCorners.all(Length.px(4)),
    whiteSpace: WhiteSpace.nowrap,
    cursor: BoxCursor.pointer,
    on: <BoxOn>[
      BoxOn(BoxWhen.coarsePointer, BoxStyle(minHeight: Length.px(44))),
    ],
  );

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: const <BoxStyle>[BoxStyle(display: BoxDisplay.flex)],
    children: <Widget>[
      StyledBox(
        tag: BoxTag.button,
        onTap: onToggle,
        semantics: BoxSemantics(label: name, expanded: open),
        styles: <BoxStyle>[
          _box,
          BoxStyle(
            on: <BoxOn>[
              BoxOn(
                BoxWhen.hovered,
                BoxStyle(background: WorkColors.of(context).hover),
              ),
            ],
          ),
        ],
        children: <Widget>[
          (open ? ArcaneIcon.chevronDown : onwardIcon(context))(
            size: IconSize.xs,
          ),
          StyledBox.text(
            set == 0
                ? huiText('Default')
                : huiText('{count} set', <String, Object?>{'count': set}),
          ),
        ],
      ),
    ],
  );
}
