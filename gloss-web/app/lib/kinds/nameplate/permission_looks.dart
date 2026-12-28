import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon;

import '../../property/json_path.dart';
import '../../property/looks.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/specs.dart';
import '../../value/value_rows.dart';

/// Looks that a player gets by a permission first and by a condition second,
/// as a nameplate and a nametag have them. A new one asks for [permission]
/// with its number behind it.
PartGroup permissionLooks(LookSpec looks, {required String permission}) {
  final PartGroup all = lookGroup(looks);
  final PageSpec page = PageSpec(<GroupSpec>[
    _when,
    ...looks.lookPage.groups.skip(1),
  ]);
  return PartGroup(
    id: all.id,
    label: all.label,
    list: all.list,
    entries: all.entries,
    page: (PropertyContext part) =>
        part.part.key == LookSpec.defaultKey ? looks.defaultPage : page,
    line: (PropertyContext part) => part.part.key == LookSpec.defaultKey
        ? all.line(part)
        : PartLine(
            partName(part),
            note: _reason(part),
            icon: ArcaneIcon.layers,
          ),
    add: <PartAdd>[
      PartAdd.by(
        const Words('Look'),
        run: (PropertyContext holder) => _add(looks, holder, permission),
        icon: ArcaneIcon.layers,
      ),
    ],
  );
}

const JsonPath _permission = JsonPath('permission');
const JsonPath _condition = JsonPath('when');

const GroupSpec _when = GroupSpec(
  id: 'when',
  label: Words('When'),
  open: true,
  rows: <RowSpec>[
    PickRow(
      _permission,
      Words('Required permission'),
      catalog: Catalog.permissions,
      free: true,
    ),
    ConditionRow(_condition, Words('Condition')),
    NumberRow(
      JsonPath('priority'),
      Words('Priority'),
      rule: NumberRule(whole: true),
      advanced: true,
    ),
    NameRow.id(advanced: true),
  ],
);

String? _reason(PropertyContext part) {
  final String permission = part.text(_permission);
  if (permission.isNotEmpty) return permission;
  final Object? when = part.value(_condition);
  return when == null || when == true || when == 'true' ? null : '$when';
}

String? _add(LookSpec looks, PropertyContext holder, String permission) {
  final Object? json = holder.value(JsonPath.document);
  final List<Object?> list = switch (looks.list.read(json)) {
    final List<Object?> list => list,
    _ => const <Object?>[],
  };
  final Set<String> taken = <String>{
    for (final Object? look in list)
      if (look case {'id': final String id}) id,
  };
  int number = list.length + 1;
  while (taken.contains('rank-$number')) {
    number++;
  }
  final String id = 'rank-$number';
  final String? problem = holder.document.insert(
    holder.root.join(looks.list),
    list.length,
    <String, Object?>{
      'id': id,
      'priority': 10,
      'when': 'true',
      looks.values.text: looks.defaults.read(json) ?? <String, Object?>{},
      'permission': '$permission$number',
    },
    step: 'add look',
  );
  if (problem == null) return id;
  holder.session.messages.problem(problem);
  return null;
}
