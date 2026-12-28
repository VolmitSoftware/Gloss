import 'package:arcane_ui/arcane_ui.dart';

import '../l10n/hui_localizations.dart';
import '../logic/duration_value.dart';
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/rows/plain_rows.dart';
import '../property/rows/property_row.dart';
import '../property/specs.dart';
import 'inner_rows.dart';

/// How often a display asks for new content, conditions and places.
final class RefreshRows extends RowSpec {
  const RefreshRows(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
  });

  static const List<RowSpec> _rows = <RowSpec>[
    IntervalRow(JsonPath('contentTicks'), Words('Content')),
    IntervalRow(JsonPath('visibilityTicks'), Words('Visibility')),
    IntervalRow(JsonPath('motionTicks'), Words('Motion')),
  ];
  static const Set<String> _known = <String>{
    'contentTicks',
    'visibilityTicks',
    'motionTicks',
  };

  @override
  Iterable<(PropertyContext, RowSpec)> inside(PropertyContext context) =>
      <(PropertyContext, RowSpec)>[
        for (final RowSpec row in _rows) (context.below(path), row),
      ];

  @override
  Widget build(PropertyContext context) {
    final PropertyContext refresh = context.below(path);
    return WholeRow(
      context,
      this,
      InnerRows(refresh, <RowSpec>[
        ..._rows,
        ...otherKeys(refresh, _known),
      ], owner: this),
    );
  }
}

/// A time in ticks, or the one that Gloss takes by itself.
final class IntervalRow extends RowSpec {
  const IntervalRow(
    super.path,
    super.label, {
    super.advanced,
    this.start = 2,
    this.rule = const NumberRule(min: 1, max: 1200, whole: true),
    this.usual,
  });

  /// What the field starts with.
  final int start;
  final NumberRule rule;

  /// What Gloss takes by itself, where that is known.
  final int Function(PropertyContext context)? usual;

  static const BoxStyle _line = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    wrap: true,
    columnGap: Length.px(10),
    rowGap: Length.px(4),
    minWidth: Length.zero,
  );

  @override
  Widget build(PropertyContext context) => PropertyRow(context, this, (
    RowEdit edit,
  ) {
    final double? ticks = switch (context.value(path)) {
      final num value => value.toDouble(),
      _ => null,
    };
    return StyledBox(
      styles: const <BoxStyle>[_line],
      children: <Widget>[
        Checkbox(
          value: ticks == null,
          label: huiText('Default'),
          ariaLabel: '${edit.label}, ${huiText('Default')}',
          onChanged: edit.locked
              ? null
              : (bool standard) =>
                    edit.refuse(standard ? edit.clear() : edit.write(start)),
        ),
        if (ticks != null)
          TimeField(
            ticks,
            HuiDurationUnit.ticks,
            field: NumberField(
              id: edit.id,
              label: edit.label,
              value: ticks,
              rule: rule,
              unit: HuiDurationUnit.ticks.suffix,
              locked: edit.locked,
              onRefused: edit.refuse,
              onWrite: (double? next) =>
                  next == null ? edit.clear() : edit.write(rule.stored(next)),
            ),
          )
        else if (usual case final int Function(PropertyContext) usual)
          TimeReading(usual(context).toDouble(), HuiDurationUnit.ticks),
      ],
    );
  }, hasControlId: context.value(path) != null);
}
