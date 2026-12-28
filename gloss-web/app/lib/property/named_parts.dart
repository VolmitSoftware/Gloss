import 'package:arcane_ui/arcane_ui.dart' show IconData;

import 'json_path.dart';
import 'property_context.dart';
import 'specs.dart';

/// Parts that a kind always has under the same names, such as Join and Leave.
/// They cannot be added, moved or deleted.
PartGroup namedParts({
  required String id,
  required Words label,
  required Map<String, Words> names,
  required Map<String, IconData> icons,
  required PageSpec Function(PropertyContext part) page,
  List<PartGroup> below = const <PartGroup>[],
}) => PartGroup(
  id: id,
  label: label,
  list: JsonPath.document,
  ordered: false,
  fixed: true,
  below: below,
  page: page,
  entries: (PropertyContext holder) => <PartEntry>[
    for (final String name in names.keys) (key: name, path: JsonPath(name)),
  ],
  line: (PropertyContext part) => PartLine(
    names[part.part.key]?.text ?? part.part.key,
    icon: icons[part.part.key],
    muted: !part.isWritten(JsonPath.document),
  ),
);
