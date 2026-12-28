import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../l10n/hui_localizations.dart';
import '../../logic/number_value.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/edit_field.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import '../../value/color_field.dart';

/// One value of `vars`: yes or no, a number, a colour or a text, told from
/// what was typed.
final class VariableRow extends RowSpec {
  VariableRow(JsonPath path) : super(path, Words(_nameIn(path)));

  static String _nameIn(JsonPath path) => '${path.last ?? ''}';

  /// `true`, `12` and `1.5` are what they look like, all others are texts.
  static Object encode(String text) {
    final String value = text.trim();
    return switch (value.toLowerCase()) {
      'true' => true,
      'false' => false,
      _ => switch (parseNumber(value)) {
        null => value,
        final double number when number == number.roundToDouble() =>
          number.round(),
        final double number => number,
      },
    };
  }

  static String write(Object? value) => switch (value) {
    null => '',
    final num number => formatNumber(number.toDouble(), decimals: 6),
    _ => '$value',
  };

  @override
  Widget build(PropertyContext context) =>
      PropertyRow(context, this, (RowEdit edit) {
        final Object? value = context.value(path);
        return value is String && value.startsWith('#')
            ? ColorField(
                store: context.workspace.store,
                id: edit.id,
                label: edit.label,
                value: value,
                alpha: value.length > 7,
                locked: edit.locked,
                onRefused: edit.refuse,
                onWrite: (String? color) => edit.write(color ?? ''),
              )
            : EditField(
                id: edit.id,
                label: edit.label,
                value: write(value),
                placeholder: huiText('value or #RRGGBB'),
                code: true,
                locked: edit.locked,
                // The letters of a colour are no colour yet, and a `1.` is no
                // number yet.
                whenLeft: true,
                onRefused: edit.refuse,
                onText: (String text) => edit.write(encode(text)),
              );
      });
}
