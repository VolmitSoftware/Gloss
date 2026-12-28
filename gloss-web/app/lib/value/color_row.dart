import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../property/property_context.dart';
import '../property/rows/property_row.dart';
import '../property/specs.dart';
import 'color_field.dart';

/// A colour, with [alpha] as `#AARRGGBB`.
final class ColorRow extends RowSpec {
  const ColorRow(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    this.alpha = false,
  });

  final bool alpha;

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => ColorField(
      store: context.workspace.store,
      id: edit.id,
      label: edit.label,
      alpha: alpha,
      value: switch (context.value(path)) {
        null => null,
        final Object value => '$value',
      },
      placeholder: switch (context.defaultAt(path)) {
        final String standard when standard.isNotEmpty => standard,
        _ => null,
      },
      locked: edit.locked,
      onRefused: edit.refuse,
      onWrite: (String? color) =>
          color == null ? edit.clear() : edit.write(color),
    ),
  );
}
