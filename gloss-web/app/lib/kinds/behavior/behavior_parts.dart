import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon;

import '../../l10n/hui_localizations.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/specs.dart';
import '../../value/value_rows.dart';
import '../scoreboard/game_rows.dart' show listIsFull;
import 'behavior_rows.dart';
import 'trigger_kind.dart';

const JsonPath _on = JsonPath('on');
const JsonPath _state = JsonPath('state');
const JsonPath _do = JsonPath('do');
const int _triggersPerDocument = 256;

// --- triggers ---------------------------------------------------------------

final PartGroup triggerGroup = PartGroup(
  id: 'triggers',
  label: const Words('Triggers'),
  list: _on,
  line: _triggerLine,
  page: (PropertyContext _) => _triggerPage,
  add: const <PartAdd>[
    PartAdd.by(Words('Trigger'), icon: ArcaneIcon.zap, run: _addTrigger),
  ],
);

String? _addTrigger(PropertyContext behavior) {
  final Object? all = behavior.value(_on);
  final int count = all is List<Object?> ? all.length : 0;
  if (count >= _triggersPerDocument) {
    return listIsFull(behavior, _triggersPerDocument);
  }
  final String? refused = behavior.document.insert(
    behavior.root.join(_on),
    count,
    <String, Object?>{'trigger': TriggerKind.join.key, 'do': <Object?>[]},
    step: 'add trigger',
  );
  if (refused == null) return '$count';
  behavior.session.messages.problem(refused);
  return null;
}

PartLine _triggerLine(PropertyContext entry) {
  final TriggerKind? kind = TriggerKind.of(entry);
  final String note = <String>[
    for (final String option in kind?.options ?? const <String>{})
      if (option != 'scope' && option != 'everyTicks')
        entry.text(JsonPath.document.key(option)),
  ].where((String value) => value.isNotEmpty).join(' · ');
  final double ticks = entry.number(const JsonPath('everyTicks'));
  return PartLine(
    kind?.label.text ?? partName(entry),
    note: kind == TriggerKind.interval
        ? huiText('{ticks} ticks', <String, Object?>{'ticks': ticks.round()})
        : note.isEmpty
        ? null
        : note,
    icon: ArcaneIcon.zap,
  );
}

/// Shows an option for the triggers that accept it, and where the file has it
/// all the same, so that it can be taken out.
bool Function(PropertyContext) _accepts(
  String option, [
  Set<TriggerKind>? only,
]) => (PropertyContext entry) {
  final TriggerKind? kind = TriggerKind.of(entry);
  final bool accepted = kind?.options.contains(option) ?? false;
  if (only != null) return accepted && only.contains(kind);
  return accepted || entry.isWritten(JsonPath.document.key(option));
};

String? _changeTrigger(PropertyContext entry, Object? key) {
  final TriggerKind? kind = TriggerKind.named('$key');
  final Object? stored = entry.value(JsonPath.document);
  if (kind == null || stored is! Map<String, Object?>) return null;
  return entry.document.write(
    entry.root,
    kind.start(stored),
    step: 'change trigger',
  );
}

const JsonPath _name = JsonPath('name');

final PageSpec _triggerPage = PageSpec(<GroupSpec>[
  GroupSpec(
    id: 'when',
    label: const Words('When'),
    open: true,
    rows: <RowSpec>[
      ChoiceRow(
        TriggerKind.path,
        const Words('Trigger'),
        anyCase: true,
        onWrite: _changeTrigger,
        options: <Choice>[
          for (final TriggerKind kind in TriggerKind.values)
            (kind.key, kind.label),
        ],
      ),
      TextRow(
        const JsonPath('pattern'),
        const Words('Chat pattern'),
        code: true,
        shownWhen: _accepts('pattern'),
      ),
      TextRow(
        _name,
        const Words('Command'),
        code: true,
        shownWhen: _accepts('name', <TriggerKind>{TriggerKind.command}),
      ),
      TextRow(
        _name,
        const Words('Name'),
        code: true,
        shownWhen: (PropertyContext entry) =>
            TriggerKind.of(entry) != TriggerKind.command &&
            _accepts('name')(entry),
      ),
      PickRow(
        const JsonPath('material'),
        const Words('Material'),
        catalog: Catalog.materials,
        free: true,
        shownWhen: _accepts('material'),
      ),
      TextRow(
        const JsonPath('region'),
        const Words('Region'),
        code: true,
        shownWhen: _accepts('region'),
      ),
      PickRow(
        const JsonPath('menu'),
        const Words('Menu'),
        catalog: Catalog.menus,
        free: true,
        shownWhen: (PropertyContext entry) =>
            TriggerKind.of(entry) != TriggerKind.inventoryClick &&
            _accepts('menu')(entry),
      ),
      TextRow(
        const JsonPath('menu'),
        const Words('Inventory'),
        code: true,
        shownWhen: _accepts('menu', <TriggerKind>{TriggerKind.inventoryClick}),
      ),
      TextRow(
        const JsonPath('component'),
        const Words('Component'),
        code: true,
        shownWhen: _accepts('component'),
      ),
      TimeRow(
        const JsonPath('everyTicks'),
        const Words('Interval'),
        rule: const NumberRule(min: 1, max: 1728000, whole: true),
        shownWhen: _accepts('everyTicks'),
      ),
      ChoiceRow(
        const JsonPath('scope'),
        const Words('Runs'),
        options: const <Choice>[
          ('player', Words('For each player')),
          ('global', Words('Once for the server')),
        ],
        shownWhen: _accepts('scope'),
      ),
      const TriggerConditionRow(),
      const PickRow(
        JsonPath('permission'),
        Words('Permission'),
        catalog: Catalog.permissions,
        free: true,
      ),
    ],
  ),
  const GroupSpec(
    id: 'actions',
    label: Words('Actions'),
    open: true,
    count: _do,
    rows: <RowSpec>[
      ActionRows(_do, Words('Actions'), scope: ActionScope.behavior),
    ],
  ),
]);

// --- state ------------------------------------------------------------------

final PartGroup stateGroup = PartGroup(
  id: 'state',
  label: const Words('State'),
  list: _state,
  ordered: false,
  line: _stateLine,
  page: (PropertyContext _) => _statePage,
  copyName: (PropertyContext _, Set<String> taken) => _free(taken),
  add: const <PartAdd>[
    PartAdd(
      Words('State'),
      icon: ArcaneIcon.database,
      name: _freeState,
      make: _newState,
    ),
  ],
);

Object? _newState(PropertyContext behavior) => <String, Object?>{
  'scope': 'player',
  'type': 'number',
};

String _freeState(PropertyContext behavior) => _free(<String>{
  if (behavior.value(_state) case final Map<String, Object?> all) ...all.keys,
});

String _free(Set<String> taken) {
  int number = 1;
  while (taken.contains('state$number')) {
    number++;
  }
  return 'state$number';
}

const List<Choice> _scopes = <Choice>[
  ('player', Words('Player')),
  ('world', Words('World')),
  ('global', Words('Global')),
];

PartLine _stateLine(PropertyContext state) => PartLine(
  partName(state),
  note: _scopes
      .where((Choice scope) => scope.$1 == state.text(const JsonPath('scope')))
      .firstOrNull
      ?.$2
      .text,
  icon: ArcaneIcon.database,
);

String? _checkState(String name) => RegExp(r'^[a-z][a-z0-9_.]*$').hasMatch(name)
    ? null
    : huiText(
        'Start with a small letter, then letters, digits, dots and underscores.',
      );

const PageSpec _statePage = PageSpec(<GroupSpec>[
  GroupSpec(
    id: 'state',
    label: Words('State'),
    open: true,
    rows: <RowSpec>[
      NameRow.key(label: Words('Key'), check: _checkState),
      ChoiceRow(JsonPath('scope'), Words('Scope'), options: _scopes),
      ChoiceRow(
        JsonPath('type'),
        Words('Type'),
        onWrite: StateDefaultRow.changeType,
        options: <Choice>[
          ('number', Words('Number')),
          ('string', Words('Text')),
          ('boolean', Words('Boolean')),
        ],
      ),
      StateDefaultRow(),
    ],
  ),
]);
