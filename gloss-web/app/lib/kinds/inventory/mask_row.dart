import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../property/property_context.dart';
import '../../property/rows/edit_field.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';

/// The rows of a chest as text, one character for every slot.
final class MaskRow extends RowSpec {
  const MaskRow(super.path, super.label, {super.help});

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => EditField(
      id: edit.id,
      label: edit.label,
      value: maskOf(context.value(path)).join('\n'),
      code: true,
      maxLines: 6,
      locked: edit.locked,
      onRefused: edit.refuse,
      onText: (String text) => text.isEmpty
          ? edit.clear()
          : edit.write(<Object?>[...text.split('\n')]),
    ),
    wide: true,
  );
}

/// The rows of a mask.
List<String> maskOf(Object? value) => <String>[
  if (value is List<Object?>)
    for (final Object? row in value)
      if (row is String) row,
];
