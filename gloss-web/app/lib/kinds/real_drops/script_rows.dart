import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../logic/real_drop_script.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import '../../value/expression_field.dart';
import '../../value/expression_reading.dart';

/// An expression of the script of a drop. It knows the values of the drop and
/// the variables of the script, and the file has it as a text always.
final class ScriptRow extends RowSpec {
  const ScriptRow(super.path, super.label, {required this.neutral});

  /// One of the variables of the script.
  static RowSpec variable(JsonPath path) => ScriptRow(path, null, neutral: '0');

  /// What counts while there is none, or an example for it.
  final String neutral;

  static const String _script = 'script';

  /// The variables of the script that the row at [place] belongs to.
  static List<String> _variables(PropertyContext context, JsonPath place) {
    final List<Object> steps = place.steps;
    final int at = steps.indexOf(_script);
    if (at < 0) return const <String>[];
    JsonPath script = JsonPath.document;
    for (final Object step in steps.take(at + 1)) {
      script = step is int ? script.at(step) : script.key('$step');
    }
    return switch (context.document.read(script.key('vars'))) {
      final Map<String, Object?> vars => vars.keys.toList(),
      _ => const <String>[],
    };
  }

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => ExpressionField(
      context: context,
      id: edit.id,
      label: edit.label,
      scope: <String>[
        ..._variables(context, context.root.join(path)),
        ...realDropScriptVariables,
      ],
      value: rawExpression(context.value(path)),
      placeholder: neutral,
      locked: edit.locked,
      onRefused: edit.refuse,
      onText: (String text) {
        final String plain = text.trim();
        return plain.isEmpty ? edit.clear() : edit.write(plain);
      },
    ),
  );
}
