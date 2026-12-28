import 'package:arcane_ui/arcane_ui.dart';

import '../l10n/hui_localizations.dart';
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/rows/plain_rows.dart';
import '../property/rows/property_row.dart';
import '../property/specs.dart';

/// Numbers of different keys on one line of Properties, such as a width and a
/// height.
class NumberLine extends StatelessWidget {
  const NumberLine(this.edit, this.parts, {required this.rule, super.key});

  final RowEdit edit;

  /// Where each of them stands and what it is called.
  final List<(JsonPath, String)> parts;
  final NumberRule rule;

  @override
  Widget build(BuildContext context) {
    final PropertyContext part = edit.context;
    return NumberFields(
      label: edit.label,
      least: parts.any(((JsonPath, String) part) => part.$2.length > 1)
          ? NumberFields.besideWord
          : 56,
      children: <Widget>[
        for (final (int index, (JsonPath path, String name)) in parts.indexed)
          NumberField(
            id: index == 0 ? edit.id : rowId(part, path),
            label: '${edit.label} $name',
            letter: name,
            value: switch (part.value(path)) {
              final num number => number.toDouble(),
              _ => null,
            },
            fallback: switch (part.defaultAt(path)) {
              final num number => number.toDouble(),
              _ => null,
            },
            rule: rule,
            locked: edit.locked,
            onRefused: edit.refuse,
            onWrite: (double? next) =>
                next == null ? null : edit.write(rule.stored(next), at: path),
          ),
      ],
    );
  }
}

/// Several numbers with keys of their own as one setting, such as a place that
/// the file has as `x`, `y` and `z`.
abstract base class NumbersRow extends RowSpec {
  const NumbersRow(super.path, super.label, {super.advanced, super.shownWhen});

  List<(JsonPath, String)> get parts;
  NumberRule get rule;

  @override
  List<JsonPath> get paths => <JsonPath>[
    for (final (JsonPath path, _) in parts) path,
  ];

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => NumberLine(edit, parts, rule: rule),
    wide: NumberFields.wideIn(context),
  );
}

/// Where something stands in a world, in the keys `x`, `y` and `z`.
final class PlaceRow extends NumbersRow {
  const PlaceRow({super.shownWhen})
    : super(const JsonPath('x'), const Words('Position'));

  @override
  List<(JsonPath, String)> get parts => const <(JsonPath, String)>[
    (JsonPath('x'), 'X'),
    (JsonPath('y'), 'Y'),
    (JsonPath('z'), 'Z'),
  ];

  @override
  NumberRule get rule => const NumberRule(step: .5);
}

/// Where somebody looks, in the keys `yaw` and `pitch`.
final class FacingRow extends NumbersRow {
  const FacingRow() : super(const JsonPath('yaw'), const Words('Direction'));

  @override
  List<(JsonPath, String)> get parts => <(JsonPath, String)>[
    (const JsonPath('yaw'), huiText('Yaw')),
    (const JsonPath('pitch'), huiTextKey('field.pitch.orientation', 'Pitch')),
  ];

  @override
  NumberRule get rule => const NumberRule(step: 1);
}
