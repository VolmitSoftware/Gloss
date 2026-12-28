import '../../stage/hud/hud_text.dart';

/// What the client writes under the name of a weapon, a tool or a piece of
/// armour, as `ItemAttributeModifiers` does.
List<HudLine> itemAttributes(String material) {
  final String id = material.split(':').last;
  final int split = id.indexOf('_');
  final String of = split < 0 ? '' : id.substring(0, split);
  final String what = id.substring(split + 1);
  final ({double damage, double speed})? hit = _weapons[id] ?? _tool(of, what);
  if (hit != null) {
    return <HudLine>[
      HudLine.empty,
      HudLine.plain('When in Main Hand:', color: 0xAAAAAA),
      HudLine.plain(' ${_number(hit.damage)} Attack Damage', color: 0x00AA00),
      HudLine.plain(' ${_number(hit.speed)} Attack Speed', color: 0x00AA00),
    ];
  }
  final int place = _pieces.indexOf(what);
  final ({List<int> armor, int toughness, bool heavy})? suit = _suits[of];
  if (place < 0 || suit == null || place >= suit.armor.length) {
    return const <HudLine>[];
  }
  return <HudLine>[
    HudLine.empty,
    HudLine.plain(
      'When on ${const <String>['Head', 'Body', 'Legs', 'Feet'][place]}:',
      color: 0xAAAAAA,
    ),
    HudLine.plain('+${suit.armor[place]} Armor', color: 0x5555FF),
    if (suit.toughness > 0)
      HudLine.plain('+${suit.toughness} Armor Toughness', color: 0x5555FF),
    if (suit.heavy) HudLine.plain('+1 Knockback Resistance', color: 0x5555FF),
  ];
}

String _number(double value) =>
    value == value.roundToDouble() ? '${value.round()}' : '$value';

const Map<String, ({double damage, double speed})> _weapons =
    <String, ({double damage, double speed})>{
      'trident': (damage: 9, speed: 1.1),
      'mace': (damage: 6, speed: .6),
    };

/// What a material adds to the damage of every tool, how hard and how fast its
/// axe is, and how fast its hoe.
const Map<String, ({double more, double axe, double swings, double hoe})>
_materials = <String, ({double more, double axe, double swings, double hoe})>{
  'wooden': (more: 0, axe: 7, swings: .8, hoe: 1),
  'golden': (more: 0, axe: 7, swings: 1, hoe: 1),
  'stone': (more: 1, axe: 9, swings: .8, hoe: 2),
  'copper': (more: 1, axe: 9, swings: .8, hoe: 2),
  'iron': (more: 2, axe: 9, swings: .9, hoe: 3),
  'diamond': (more: 3, axe: 9, swings: 1, hoe: 4),
  'netherite': (more: 4, axe: 10, swings: 1, hoe: 4),
};

({double damage, double speed})? _tool(String material, String tool) {
  final ({double more, double axe, double swings, double hoe})? of =
      _materials[material];
  return of == null
      ? null
      : switch (tool) {
          'sword' => (damage: 4 + of.more, speed: 1.6),
          'pickaxe' => (damage: 2 + of.more, speed: 1.2),
          'shovel' => (damage: 2.5 + of.more, speed: 1),
          'axe' => (damage: of.axe, speed: of.swings),
          'hoe' => (damage: 1, speed: of.hoe),
          _ => null,
        };
}

const List<String> _pieces = <String>[
  'helmet',
  'chestplate',
  'leggings',
  'boots',
];

const Map<String, ({List<int> armor, int toughness, bool heavy})> _suits =
    <String, ({List<int> armor, int toughness, bool heavy})>{
      'leather': (armor: <int>[1, 3, 2, 1], toughness: 0, heavy: false),
      'copper': (armor: <int>[2, 4, 3, 1], toughness: 0, heavy: false),
      'golden': (armor: <int>[2, 5, 3, 1], toughness: 0, heavy: false),
      'chainmail': (armor: <int>[2, 5, 4, 1], toughness: 0, heavy: false),
      'iron': (armor: <int>[2, 6, 5, 2], toughness: 0, heavy: false),
      'turtle': (armor: <int>[2], toughness: 0, heavy: false),
      'diamond': (armor: <int>[3, 8, 6, 3], toughness: 2, heavy: false),
      'netherite': (armor: <int>[3, 8, 6, 3], toughness: 3, heavy: true),
    };
