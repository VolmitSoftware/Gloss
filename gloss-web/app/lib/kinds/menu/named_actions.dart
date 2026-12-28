import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon;

import '../../l10n/hui_localizations.dart';
import '../../property/json_path.dart';
import '../../property/looks.dart' show freeName;
import '../../property/property_context.dart';
import '../../property/rows/name_row.dart';
import '../../property/specs.dart';
import '../../value/value_rows.dart';

/// Lists of actions with a name, which others run with "call".
const PartGroup namedActions = PartGroup(
  id: 'actions',
  label: Words('Actions'),
  list: JsonPath('actions'),
  ordered: false,
  page: _page,
  line: _line,
  add: <PartAdd>[
    PartAdd(Words('Action'), make: _empty, name: _name, icon: ArcaneIcon.zap),
  ],
);

PageSpec _page(PropertyContext part) => const PageSpec(<GroupSpec>[
  GroupSpec(
    id: 'action',
    label: Words('Action'),
    open: true,
    rows: <RowSpec>[NameRow.key(check: _check, rename: renameNamedAction)],
  ),
  GroupSpec(
    id: 'steps',
    label: Words('Actions'),
    open: true,
    count: JsonPath.document,
    rows: <RowSpec>[ActionRows(JsonPath.document, Words('Actions'))],
  ),
]);

PartLine _line(PropertyContext part) =>
    PartLine(partName(part), icon: ArcaneIcon.zap);

Object? _empty(PropertyContext document) => <Object?>[];

String _name(PropertyContext document) => freeName('action', <String>{
  ...?(document.value(
    const JsonPath('actions'),
  ) as Map<String, Object?>?)?.keys,
});

String? _check(String name) => RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(name)
    ? null
    : huiText('Letters, digits, dash and underscore, at most 64');

/// Gives a named action another name, everywhere it is called as well.
String? renameNamedAction(PropertyContext part, String from, String to) =>
    part.document.change((Map<String, Object?> document) {
      final Object? actions = document['actions'];
      if (actions is! Map<String, Object?>) return null;
      return _called(
        <String, Object?>{
          ...document,
          'actions': <String, Object?>{
            for (final MapEntry<String, Object?> entry in actions.entries)
              entry.key == from ? to : entry.key: entry.value,
          },
        },
        from,
        to,
      );
    }, step: 'rename $from');

Object? _called(Object? value, String from, String to) => switch (value) {
  {'type': 'call', 'action': final Object? action} when action == from =>
    <String, Object?>{...value as Map<String, Object?>, 'action': to},
  final Map<String, Object?> map => <String, Object?>{
    for (final MapEntry<String, Object?> entry in map.entries)
      entry.key: _called(entry.value, from, to),
  },
  final List<Object?> list => <Object?>[
    for (final Object? each in list) _called(each, from, to),
  ],
  _ => value,
};
