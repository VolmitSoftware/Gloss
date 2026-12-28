import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon;

import '../../config/defaults.dart';
import '../../l10n/hui_localizations.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/specs.dart';
import '../../services/showcase_randomizer.dart';
import '../../value/value_rows.dart';
import 'card_color_row.dart';
import 'card_element.dart';
import 'presence_row.dart';
import 'variable_row.dart';
import 'workspace_cards.dart';

/// The parts of a card: what it draws, and what it is drawn for.
final PartGroup cardElements = PartGroup(
  id: 'elements',
  label: const Words('Elements'),
  list: const JsonPath('elements'),
  line: (PropertyContext element) {
    final CardElementType? type = CardElementType.of(element.value(_type));
    return PartLine(
      '${(element.root.last! as int) + 1}. ${cardElementName(element)}',
      note: _note(element, type),
      icon: type?.icon ?? ArcaneIcon.circleQuestionMark,
      muted: element.value(const JsonPath('visible')) == false,
    );
  },
  page: _elementPage,
  add: <PartAdd>[
    for (final CardElementType type in CardElementType.values)
      PartAdd(
        type.title,
        icon: type.icon,
        make: (PropertyContext _) =>
            createDefaultPreviewElement(type.name).toJson(),
      ),
  ],
  actions: <PartAction>[
    PartAction(
      const Words('Randomize'),
      (PropertyContext element) => randomizePreviewElement(
        element.workspace.store,
        element.root.last! as int,
      ),
      icon: ArcaneIcon.dices,
      shownWhen: (PropertyContext element) =>
          CardElementType.of(element.value(_type)) != null,
    ),
  ],
);

const JsonPath _type = JsonPath('type');

String cardElementName(PropertyContext element) {
  final String type = element.text(_type);
  return CardElementType.of(type)?.title.text ??
      (type.isEmpty ? huiText('(no type)') : type);
}

/// What tells one element from the next: its slot, or its text.
String? _note(PropertyContext element, CardElementType? type) => switch (type) {
  CardElementType.slot => switch (element.value(const JsonPath('index'))) {
    null => null,
    final Object index => huiText('Slot {slot}', <String, Object?>{
      'slot': index,
    }),
  },
  CardElementType.label => element.text(const JsonPath('text')),
  _ => null,
};

PageSpec _elementPage(PropertyContext element) {
  final CardElementType? type = CardElementType.of(element.value(_type));
  return _pages.putIfAbsent(type, () => _pageOf(type));
}

final Map<CardElementType?, PageSpec> _pages = <CardElementType?, PageSpec>{};

PageSpec _pageOf(CardElementType? type) {
  ExpressionRow number(String key, Words label, {bool advanced = false}) =>
      ExpressionRow(
        JsonPath(key),
        label,
        help: 'preview.element.$key',
        result: ExpressionKind.number,
        advanced: advanced,
      );
  CardColorRow color(String key, Words label) =>
      CardColorRow(JsonPath(key), label, help: 'preview.element.$key');
  return PageSpec(
    <GroupSpec>[
      if (type == null)
        const GroupSpec(
          id: 'type',
          label: Words('Type'),
          open: true,
          rows: <RowSpec>[
            FactRow(
              Words('Type'),
              cardElementName,
              help: 'preview.element.type',
            ),
          ],
        ),
      GroupSpec(
        id: 'placement',
        label: const Words('Placement'),
        open: true,
        rows: <RowSpec>[
          number('x', const Words('X')),
          number('y', const Words('Y')),
          number('z', const Words('Z'), advanced: true),
        ],
      ),
      if (type != null)
        GroupSpec(
          id: type.name,
          label: type.title,
          open: true,
          rows: switch (type) {
            CardElementType.panel => <RowSpec>[
              number('width', const Words('Width')),
              number('height', const Words('Height')),
              color('color', const Words('Color')),
            ],
            CardElementType.cell => <RowSpec>[
              number('size', const Words('Size')),
              color('color', const Words('Color')),
            ],
            CardElementType.slot => <RowSpec>[
              number('index', const Words('Index')),
              number('size', const Words('Size')),
              color('wellColor', const Words('Well color')),
            ],
            CardElementType.label => <RowSpec>[
              const ExpressionRow(
                JsonPath('text'),
                Words('Text'),
                help: 'preview.element.text',
                result: ExpressionKind.text,
              ),
              color('background', const Words('Background')),
            ],
          },
        ),
      const GroupSpec(
        id: 'visibility',
        label: Words('Visibility'),
        rows: <RowSpec>[
          ExpressionRow(
            JsonPath('visible'),
            Words('Visible'),
            help: 'preview.element.visible',
            result: ExpressionKind.yesNo,
          ),
          ConditionRow(
            JsonPath('show'),
            Words('Show condition'),
            help: 'preview.element.show',
            advanced: true,
          ),
        ],
      ),
      const GroupSpec(
        id: 'repeat',
        label: Words('Repeat'),
        rows: <RowSpec>[
          PresenceRow(
            JsonPath('repeat'),
            Words('Repeat this element'),
            help: 'preview.element.repeat',
            starts: <String, Object?>{'count': 2, 'var': 'i'},
          ),
          ExpressionRow(
            JsonPath('repeat.count'),
            Words('Count'),
            help: 'preview.repeat.count',
            result: ExpressionKind.number,
            shownWhen: _repeats,
          ),
          TextRow(
            JsonPath('repeat.var'),
            Words('Loop variable'),
            help: 'preview.repeat.var',
            code: true,
            placeholder: Words('i'),
            shownWhen: _repeats,
          ),
        ],
      ),
      const GroupSpec(
        id: 'style',
        label: Words('Display style'),
        rows: <RowSpec>[DisplayRows(JsonPath('style'), Words('Display style'))],
      ),
      if (type == CardElementType.label)
        const GroupSpec(
          id: 'box',
          label: Words('Box decoration'),
          rows: <RowSpec>[BoxRows(JsonPath('box'), Words('Box decoration'))],
        ),
    ],
    known: const <JsonPath>[_type],
  );
}

bool _repeats(PropertyContext element) =>
    element.isWritten(const JsonPath('repeat'));

/// Other blocks and entities that the same card is drawn for, with values of
/// their own.
final PartGroup cardTargets = PartGroup(
  id: 'targets',
  label: const Words('Targets'),
  list: const JsonPath('variants'),
  line: (PropertyContext target) => PartLine(
    huiText('Target {number}', <String, Object?>{
      'number': (target.root.last! as int) + 1,
    }),
    note: _targetNames(target),
    icon: ArcaneIcon.crosshair,
  ),
  page: (PropertyContext _) => _targetPage,
  add: <PartAdd>[
    PartAdd(
      const Words('Target'),
      icon: ArcaneIcon.crosshair,
      make: (PropertyContext _) => <String, Object?>{},
    ),
  ],
);

/// "BLAST_FURNACE, SMOKER".
String? _targetNames(PropertyContext target) {
  final String names = <Object?>[
    for (final String key in const <String>['blocks', 'entities'])
      if (target.value(JsonPath(key)) case final List<Object?> list) ...list,
  ].join(', ');
  return names.isEmpty ? null : names;
}

final PageSpec _targetPage = PageSpec(<GroupSpec>[
  matchGroup(help: 'preview.variant', label: const Words('Target')),
  variablesGroup(help: 'preview.variant.vars'),
]);

/// What only the card itself is matched by. The server reads neither from a
/// target.
final List<RowSpec> ownMatchRows = <RowSpec>[
  FactRow(
    const Words('Another card wins'),
    (PropertyContext card) =>
        WorkspaceCards.winnerOver(card.workspace.store) ?? '',
    shownWhen: (PropertyContext card) =>
        WorkspaceCards.winnerOver(card.workspace.store) != null,
  ),
  const ChoiceRow(
    JsonPath('match.special'),
    Words('Special'),
    help: 'preview.match.special',
    menu: true,
    none: Words('None'),
    options: <Choice>[
      ('enderChest', Words('Ender chest')),
      ('locked', Words('Locked')),
      ('anyInventoryHolder', Words('Any inventory holder')),
    ],
  ),
  const NumberRow(
    JsonPath('match.priority'),
    Words('Priority'),
    help: 'preview.match.priority',
    rule: NumberRule(min: -1000000, max: 1000000, whole: true, optional: true),
    advanced: true,
  ),
];

/// What a card, or a target of it, belongs to. Its values stand at [base].
GroupSpec matchGroup({
  required String help,
  required Words label,
  JsonPath base = JsonPath.document,
  List<RowSpec> more = const <RowSpec>[],
}) => GroupSpec(
  id: 'match',
  label: label,
  open: true,
  rows: <RowSpec>[
    NamesRow(
      base.key('blocks'),
      const Words('Blocks'),
      help: '$help.blocks',
      catalog: Catalog.blocks,
    ),
    NamesRow(
      base.key('entities'),
      const Words('Entities'),
      help: '$help.entities',
      catalog: Catalog.entities,
    ),
    ...more,
  ],
);

GroupSpec variablesGroup({
  required String help,
  JsonPath path = const JsonPath('vars'),
}) => GroupSpec(
  id: 'variables',
  label: const Words('Variables'),
  open: true,
  count: path,
  rows: <RowSpec>[
    MapRows(
      path,
      const Words('Variables'),
      help: help,
      names: MapNames.variable,
      value: VariableRow.new,
    ),
  ],
);
