import 'package:arcane_ui/arcane_ui.dart';

import '../l10n/hui_localizations.dart';
import '../value/value_rows.dart';
import 'json_path.dart';
import 'property_context.dart';
import 'rows/plain_rows.dart';
import 'specs.dart';

/// The looks of a document as a list of Contents: Default first, then the
/// others in the order in which they are tried.
PartGroup lookGroup(LookSpec looks) => PartGroup(
  id: looks.id,
  label: looks.label,
  list: looks.list,
  below: looks.below,
  entries: (PropertyContext holder) => <PartEntry>[
    (key: LookSpec.defaultKey, path: looks.defaultRoot),
    for (final (int index, Object? look) in _looksOf(looks, holder).indexed)
      (key: _idOf(look, index), path: looks.list.at(index)),
  ],
  line: (PropertyContext part) => part.part.key == LookSpec.defaultKey
      ? PartLine(huiText('Default'), icon: ArcaneIcon.layers)
      : PartLine(
          partName(part),
          note: part.text(JsonPath(looks.condition)),
          icon: ArcaneIcon.layers,
        ),
  page: (PropertyContext part) =>
      part.part.key == LookSpec.defaultKey ? looks.defaultPage : looks.lookPage,
  add: <PartAdd>[
    PartAdd.by(
      const Words('Look'),
      run: (PropertyContext holder) => _add(looks, holder),
      icon: ArcaneIcon.layers,
    ),
  ],
);

List<Object?> _looksOf(LookSpec looks, PropertyContext holder) =>
    switch (holder.value(looks.list)) {
      final List<Object?> list => list,
      _ => const <Object?>[],
    };

String _idOf(Object? look, int index) => switch (look) {
  {'id': final String id} when id.isNotEmpty => id,
  _ => '$index',
};

String? _add(LookSpec looks, PropertyContext holder) {
  final Set<String> taken = <String>{
    for (final (int index, Object? look) in _looksOf(looks, holder).indexed)
      _idOf(look, index),
  };
  final String id = freeName(looks.sampleName.english, taken);
  final Object? document = holder.document.read(holder.root);
  Object? look = <String, Object?>{
    'id': id,
    looks.condition: looks.sampleCondition,
  };
  void copy(JsonPath path) {
    final Object? value = looks.defaults.join(path).read(document);
    if (value != null) look = jsonWith(look, looks.values.join(path), value);
  }

  for (final GroupSpec group in looks.page.groups) {
    if (looks.follows.contains(group.id)) continue;
    for (final RowSpec row in group.rows) {
      row.paths.forEach(copy);
    }
  }
  for (final PartGroup list in looks.below) {
    if (looks.follows.contains(list.id)) continue;
    final Object? value = looks.defaultRoot.join(list.list).read(document);
    if (value != null) look = jsonWith(look, list.list, value);
  }
  looks.copied.forEach(copy);
  final int at = taken.length;
  final String? problem = holder.document.insert(
    holder.root.join(looks.list),
    at,
    look,
    step: 'add look',
  );
  if (problem == null) return id;
  holder.session.messages.problem(problem);
  return null;
}

/// [wanted], or the first of `wanted-2`, `wanted-3`, ... that is not taken.
String freeName(String wanted, Set<String> taken) {
  if (!taken.contains(wanted)) return wanted;
  int number = 2;
  while (taken.contains('$wanted-$number')) {
    number++;
  }
  return '$wanted-$number';
}

extension LookPages on LookSpec {
  /// The highest one is tried first; the order in the file decides between
  /// equal ones.
  static const JsonPath _priority = JsonPath('priority');

  /// The place in the document that stands for the look Default: what lies
  /// above its values.
  JsonPath get defaultRoot {
    if (values.isDocument) return defaults;
    if (defaults == values) return JsonPath.document;
    final String end = '.${values.text}';
    return defaults.text.endsWith(end)
        ? JsonPath(
            defaults.text.substring(0, defaults.text.length - end.length),
          )
        : defaults;
  }

  PageSpec get defaultPage => PageSpec(<GroupSpec>[
    for (final GroupSpec group in page.groups)
      GroupSpec.at(group, defaults.from(defaultRoot) ?? JsonPath.document),
  ], known: page.known);

  /// The settings of a look with its id and its condition on top.
  PageSpec get lookPage => PageSpec(<GroupSpec>[
    GroupSpec(
      id: 'when',
      label: const Words('When'),
      open: true,
      rows: <RowSpec>[
        const NameRow.id(advanced: true),
        ConditionRow(JsonPath(condition), const Words('Condition')),
        NumberRow(
          _priority,
          const Words('Priority'),
          rule: const NumberRule(decimals: 0),
          advanced: true,
          shownWhen: (PropertyContext look) => look.field(_priority) != null,
        ),
      ],
    ),
    for (final GroupSpec group in page.groups)
      GroupSpec.at(
        group,
        values,
        model: defaults,
        follows: follows.contains(group.id) ? defaults : null,
        same: same,
      ),
  ], known: page.known);
}
