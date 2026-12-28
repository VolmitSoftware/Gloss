import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../l10n/hui_localizations.dart';
import '../logic/gloss_show.dart';
import '../logic/json_schema.dart';
import '../logic/preview_expr.dart';
import '../property/property_context.dart';
import '../property/rows/property_row.dart';
import '../property/specs.dart';
import 'expression_field.dart';
import 'expression_reading.dart';

/// When something shows or runs. [scope] are names that only this place
/// knows, such as the variable of a loop.
final class ConditionRow extends RowSpec {
  const ConditionRow(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    super.within,
    this.scope = const <String>[],
  });

  final List<String> scope;

  @override
  Widget build(PropertyContext context) => SampleReading(
    context: context,
    raw: context.value(path),
    reading: (Object value) => value is bool
        ? value
              ? huiText('true for the sample')
              : huiText('false for the sample')
        : null,
    builder: (String? note) => PropertyRow(
      context,
      this,
      wide: true,
      note: note,
      (RowEdit edit) => ExpressionField(
        context: context,
        id: edit.id,
        label: edit.label,
        scope: scope,
        value: rawExpression(context.value(path)),
        locked: edit.locked,
        onRefused: edit.refuse,
        check: (PExpr expression) {
          // One that never changes has to be yes or no.
          if (isConstantExpr(expression)) {
            evalBool(expression, GlossShowScope());
          }
        },
        onText: (String text) {
          final String plain = text.trim();
          if (plain.isEmpty) return edit.clear();
          final bool onlyText =
              context.field(path)?.type == GlossJsonType.string;
          return edit.write(switch (plain.toLowerCase()) {
            'true' when !onlyText => true,
            'false' when !onlyText => false,
            _ => plain,
          });
        },
      ),
    ),
  );
}
