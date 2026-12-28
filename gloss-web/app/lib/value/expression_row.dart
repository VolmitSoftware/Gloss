import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../property/property_context.dart';
import '../property/rows/property_row.dart';
import '../property/specs.dart';
import 'expression_field.dart';
import 'expression_reading.dart';

/// What an expression has to come to.
enum ExpressionKind { number, text, yesNo }

/// A value that may be written as a calculation.
final class ExpressionRow extends RowSpec {
  const ExpressionRow(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    required this.result,
    this.scope = const <String>[],
  });

  final ExpressionKind result;

  /// Names that only this place knows, such as the variable of a loop.
  final List<String> scope;

  @override
  Widget build(PropertyContext context) => SampleReading(
    context: context,
    raw: context.value(path),
    reading: (Object value) => '= ${readingOf(value)}',
    builder: (String? note) => PropertyRow(
      context,
      this,
      note: note,
      (RowEdit edit) => ExpressionField(
        context: context,
        id: edit.id,
        label: edit.label,
        scope: scope,
        value: rawExpression(context.value(path)),
        placeholder: switch (context.defaultAt(path)) {
          null || '' => null,
          final Object standard => rawExpression(standard),
        },
        locked: edit.locked,
        onRefused: edit.refuse,
        onText: (String text) {
          final String plain = text.trim();
          return plain.isEmpty ? edit.clear() : edit.write(_stored(plain));
        },
      ),
    ),
  );

  /// A plain number and a plain yes or no stand as themselves in the file.
  Object _stored(String text) => switch (result) {
    ExpressionKind.number => switch (double.tryParse(text)) {
      final double number when number.isFinite =>
        number == number.roundToDouble() && number.abs() < 1e15
            ? number.toInt()
            : number,
      _ => text,
    },
    ExpressionKind.yesNo => switch (text.toLowerCase()) {
      'true' => true,
      'false' => false,
      _ => text,
    },
    ExpressionKind.text => text,
  };
}
