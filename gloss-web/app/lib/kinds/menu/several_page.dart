import 'package:arcane_ui/arcane_ui.dart';

import '../../commands/arrange.dart';
import '../../commands/commands.dart' show alignIcon;
import '../../l10n/hui_localizations.dart';
import '../../logic/gloss_show.dart';
import '../../logic/multi_select.dart';
import '../../logic/preview_expr.dart';
import '../../model/model.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/number_rows.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import '../../state/editor_store.dart';
import '../../value/expression_field.dart';
import '../../value/expression_reading.dart' show rawExpression;
import 'depth_step.dart';
import 'menu_page.dart' show blockSteps;

/// What can be set for several components at once.
const PageSpec severalPage = PageSpec(<GroupSpec>[
  GroupSpec(
    id: 'components',
    label: Words('Components'),
    open: true,
    actions: <GroupAction>[
      GroupAction(Words('Duplicate'), ArcaneIcon.copy, duplicateSelected),
      GroupAction(Words('Delete'), ArcaneIcon.trash2, deleteSelected),
    ],
    rows: <RowSpec>[_OffsetChange(), _ShowAll()],
  ),
  GroupSpec(
    id: 'arrange',
    label: Words('Arrange'),
    open: true,
    rows: <RowSpec>[_AlignRow(), _DistributeRow(), _OrderRow()],
  ),
]);

Arrange _arrange(PropertyContext part) => part.session.commands.arrange!;

void duplicateSelected(PropertyContext part) => _arrange(part).duplicate();
void deleteSelected(PropertyContext part) => _arrange(part).delete();

const BoxStyle _line = BoxStyle(
  display: BoxDisplay.flex,
  align: BoxAlign.center,
  wrap: true,
  columnGap: Length.px(4),
  rowGap: Length.px(4),
  minWidth: Length.zero,
);

/// Moves all of them by the same way.
final class _OffsetChange extends RowSpec {
  const _OffsetChange()
    : super(const JsonPath('offsets'), const Words('Offset change'));

  @override
  List<JsonPath> get paths => const <JsonPath>[];

  @override
  Object? watch(PropertyContext context) => context.part;

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    hasControlId: false,
    (RowEdit edit) => _Moves(context),
  );
}

class _Moves extends StatefulWidget {
  const _Moves(this.part);

  final PropertyContext part;

  @override
  State<_Moves> createState() => _MovesState();
}

class _MovesState extends State<_Moves> {
  List<double> _by = <double>[0, 0, 0];

  void _move() {
    final EditorStore store = widget.part.workspace.store;
    final Map<String, Vec3> offsets = <String, Vec3>{
      for (final HuiComponent component in store.selectedComponents)
        component.id: Vec3(
          _sum(component.offset.x, _by[0]),
          _sum(component.offset.y, _by[1]),
          _sum(component.offset.z, _by[2]),
        ),
    };
    store.setOffsets('move ${offsets.length} components', offsets);
    setState(() => _by = <double>[0, 0, 0]);
  }

  static double _sum(double a, double b) =>
      ((a + b) * 10000).roundToDouble() / 10000;

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: const <BoxStyle>[_line],
    children: <Widget>[
      for (final (int axis, String name) in axisLetters.indexed)
        NumberField(
          label: '${huiText('Offset change')} $name',
          letter: name,
          value: _by[axis],
          rule: blockSteps,
          width: 84,
          locked: widget.part.locked,
          onWrite: (double? value) {
            setState(
              () => _by = <double>[
                for (int at = 0; at < 3; at++)
                  at == axis ? value ?? 0 : _by[at],
              ],
            );
            return null;
          },
        ),
      Button.outline(
        label: huiText('Move'),
        size: ButtonSize.sm,
        disabled: widget.part.locked || _by.every((double value) => value == 0),
        onPressed: _move,
      ),
    ],
  );
}

/// One show condition for all of them.
final class _ShowAll extends RowSpec {
  const _ShowAll()
    : super(
        const JsonPath('shows'),
        const Words('Show condition'),
        advanced: true,
      );

  @override
  List<JsonPath> get paths => const <JsonPath>[];

  static List<Object?> _conditions(PropertyContext context) => <Object?>[
    for (final HuiComponent component
        in context.workspace.store.selectedComponents)
      component.extras['show'],
  ];

  @override
  Object? watch(PropertyContext context) => _conditions(context).join('\n');

  static String? _write(PropertyContext part, String text) {
    final EditorStore store = part.workspace.store;
    final String plain = text.trim();
    final Set<String> ids = Set<String>.of(store.selectionIds);
    store.mutate('change ${huiText('Show condition')}', (HuiMenu _) {
      for (final HuiComponent component in store.lookComponents) {
        if (!ids.contains(component.id)) continue;
        if (plain.isEmpty) {
          component.extras.remove('show');
        } else {
          component.extras['show'] = switch (plain) {
            'true' => true,
            'false' => false,
            _ => plain,
          };
        }
      }
    });
    return null;
  }

  @override
  Widget build(PropertyContext context) {
    final List<Object?> all = _conditions(context);
    final bool same = all.every((Object? each) => each == all.first);
    return PropertyRow(
      context,
      this,
      wide: true,
      (RowEdit edit) => ExpressionField(
        context: context,
        id: edit.id,
        label: edit.label,
        value: same ? rawExpression(all.first) : '',
        placeholder: same ? null : huiText('Different values'),
        locked: edit.locked,
        onRefused: edit.refuse,
        check: (PExpr expression) {
          if (isConstantExpr(expression)) {
            evalBool(expression, GlossShowScope());
          }
        },
        onText: (String text) => _write(context, text),
      ),
    );
  }
}

/// Buttons that do something with all of them.
abstract base class _ButtonsRow extends RowSpec {
  const _ButtonsRow(super.path, Words super.label);

  @override
  List<JsonPath> get paths => const <JsonPath>[];

  @override
  Object? watch(PropertyContext context) => context.part;

  List<(String, IconData, VoidCallback?)> buttons(Arrange arrange);

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    hasControlId: false,
    (RowEdit edit) => StyledBox(
      styles: const <BoxStyle>[_line],
      semantics: BoxSemantics(role: BoxRole.group, label: edit.label),
      children: <Widget>[
        for (final (String label, IconData icon, VoidCallback? run) in buttons(
          _arrange(context),
        ))
          IconButton(
            icon: icon(size: IconSize.sm),
            size: ButtonSize.iconSm,
            tooltip: label,
            semanticLabel: label,
            disabled: edit.locked || run == null,
            onPressed: run,
          ),
      ],
    ),
  );
}

final class _AlignRow extends _ButtonsRow {
  const _AlignRow() : super(const JsonPath('align'), const Words('Align'));

  @override
  List<(String, IconData, VoidCallback?)> buttons(Arrange arrange) =>
      <(String, IconData, VoidCallback?)>[
        for (final HuiAlign align in HuiAlign.values)
          (alignLabel(align), alignIcon(align), () => arrange.align(align)),
      ];
}

final class _DistributeRow extends _ButtonsRow {
  const _DistributeRow()
    : super(const JsonPath('distribute'), const Words('Distribute'));

  @override
  List<(String, IconData, VoidCallback?)> buttons(Arrange arrange) {
    VoidCallback? along(HuiAxis axis) =>
        arrange.canDistribute ? () => arrange.distribute(axis) : null;
    return <(String, IconData, VoidCallback?)>[
      (
        huiText('Distribute horizontally'),
        ArcaneIcon.alignHorizontalDistributeCenter,
        along(HuiAxis.horizontal),
      ),
      (
        huiText('Distribute vertically'),
        ArcaneIcon.alignVerticalDistributeCenter,
        along(HuiAxis.vertical),
      ),
    ];
  }
}

final class _OrderRow extends _ButtonsRow {
  const _OrderRow() : super(const JsonPath('order'), const Words('Order'));

  @override
  List<(String, IconData, VoidCallback?)> buttons(Arrange arrange) =>
      <(String, IconData, VoidCallback?)>[
        for (final DepthStep step in DepthStep.values)
          (step.label.text, step.icon, () => step.run(arrange)),
      ];
}
