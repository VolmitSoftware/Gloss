import '../../property/json_path.dart';
import '../../property/looks.dart';
import '../../property/specs.dart';

/// The looks of a kind whose own page has the values of Default already, so
/// the list has only the others.
///
/// ```dart
/// parts => <PartGroup>[otherLooks(looks), ...]
/// ```
PartGroup otherLooks(LookSpec looks, {bool advanced = false}) {
  final PartGroup all = lookGroup(looks);
  return PartGroup(
    id: all.id,
    label: all.label,
    list: all.list,
    page: all.page,
    line: all.line,
    add: all.add,
    below: all.below,
    advanced: advanced,
  );
}

/// The place of the values that every look of [looks] can have, for the page
/// that shows the ones of Default.
List<GroupSpec> defaultGroups(LookSpec looks) => <GroupSpec>[
  for (final GroupSpec group in looks.page.groups)
    looks.defaults.isDocument ? group : GroupSpec.at(group, looks.defaults),
];

/// Whether [path] holds something other than an empty list.
bool hasEntries(Object? json, JsonPath path) => switch (path.read(json)) {
  final List<Object?> list => list.isNotEmpty,
  _ => false,
};
