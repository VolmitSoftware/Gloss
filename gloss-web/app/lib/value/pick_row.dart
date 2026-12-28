import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../property/property_context.dart';
import '../property/rows/property_row.dart';
import '../property/specs.dart';
import 'catalog.dart';
import 'name_field.dart';
import 'name_source.dart';

/// One name out of a [catalog]. With [free] any other name counts as well.
final class PickRow extends RowSpec {
  const PickRow(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    required this.catalog,
    this.free = false,
    this.placeholder,
  });

  final Catalog catalog;
  final bool free;

  /// An example of a name. Null shows the default of the JSON model.
  final String? placeholder;

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => NameField(
      source: NameSource(context.session, context.workspace, catalog),
      id: edit.id,
      label: edit.label,
      value: context.text(path),
      placeholder:
          placeholder ??
          switch (context.defaultAt(path)) {
            final String standard when standard.isNotEmpty => standard,
            _ => null,
          },
      free: free,
      locked: edit.locked,
      onRefused: edit.refuse,
      onName: (String name) => name.isEmpty ? edit.clear() : edit.write(name),
    ),
  );
}
