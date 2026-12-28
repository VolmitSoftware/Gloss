import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon, IconData;

import '../../model/json_codec.dart' show huiDeepCopy;
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/specs.dart';
import '../../value/value_rows.dart';

/// What a key, a slot and the template of a list hold: an item, and what a
/// click on it does. The game draws no other type here.
enum ItemBody {
  decoration(Words('Decoration'), ArcaneIcon.square),
  button(Words('Button'), ArcaneIcon.mousePointerClick),
  toggle(Words('Toggle'), ArcaneIcon.toggleLeft);

  const ItemBody(this.title, this.icon);

  final Words title;
  final IconData icon;

  static ItemBody? of(PropertyContext body) =>
      values.asNameMap()[body.value(_type)];

  static Map<String, Object?> _item(String item) => <String, Object?>{
    'type': 'item',
    'item': 'minecraft:$item',
  };

  /// A new one.
  Map<String, Object?> get start => switch (this) {
    decoration => <String, Object?>{
      'type': name,
      'icon': _item('gray_stained_glass_pane'),
    },
    button => <String, Object?>{
      'type': name,
      'icon': _item('stone'),
      'actions': <Object?>[],
    },
    toggle => <String, Object?>{
      'type': name,
      'condition': '{{ player.name }}',
      'expectedValue': '',
      'trueIcon': _item('lime_dye'),
      'falseIcon': _item('gray_dye'),
      'trueActions': <Object?>[],
      'falseActions': <Object?>[],
    },
  };

  /// [body] as one of this type. Its item and its actions stay, and a toggle
  /// starts with them on both sides.
  Map<String, Object?> from(Map<String, Object?> body) {
    final Object? icon = body['icon'] ?? body['trueIcon'];
    final Object? actions = body['actions'] ?? body['trueActions'];
    return <String, Object?>{
      ...start,
      for (final MapEntry<String, Object?> entry in body.entries)
        if (!_owned.contains(entry.key)) entry.key: entry.value,
      'type': name,
      if (this == toggle) ...<String, Object?>{
        for (final String key in const <String>['condition', 'expectedValue'])
          if (body[key] != null) key: body[key],
        if (icon != null) ...<String, Object?>{
          'trueIcon': icon,
          'falseIcon': body['falseIcon'] ?? huiDeepCopy(icon),
        },
        if (actions != null) ...<String, Object?>{
          'trueActions': actions,
          'falseActions': body['falseActions'] ?? huiDeepCopy(actions),
        },
      } else ...<String, Object?>{
        'icon': ?icon,
        if (this == button) 'actions': ?actions,
      },
    };
  }

  static const Set<String> _owned = <String>{
    'type',
    'icon',
    'actions',
    'condition',
    'expectedValue',
    'trueIcon',
    'falseIcon',
    'trueActions',
    'falseActions',
  };
}

const JsonPath _type = JsonPath('type');

/// The icons that have a form as an item. A text is drawn as a sheet of paper
/// with that name.
const Set<IconKind> _items = <IconKind>{
  IconKind.item,
  IconKind.block,
  IconKind.customItem,
  IconKind.playerHead,
  IconKind.text,
};

bool _isToggle(PropertyContext body) => ItemBody.of(body) == ItemBody.toggle;
bool _hasIcon(PropertyContext body) => !_isToggle(body);

String? _change(PropertyContext body, Object? type) {
  final ItemBody? next = ItemBody.values.asNameMap()[type];
  final Object? now = body.value(JsonPath.document);
  if (next == null || now is! Map<String, Object?>) return null;
  return body.document.write(
    body.root,
    next.from(now),
    step: 'change component type',
  );
}

/// The groups of an item. [head] stands above its type.
List<GroupSpec> itemGroups({
  List<RowSpec> head = const <RowSpec>[],
}) => <GroupSpec>[
  GroupSpec(
    id: 'item',
    label: const Words('Item'),
    open: true,
    rows: <RowSpec>[
      ...head,
      ChoiceRow(
        _type,
        const Words('Type'),
        options: <Choice>[
          for (final ItemBody type in ItemBody.values) (type.name, type.title),
        ],
        onWrite: _change,
      ),
      const IconRows(
        JsonPath('icon'),
        Words('Icon'),
        kinds: _items,
        shownWhen: _hasIcon,
      ),
    ],
  ),
  const GroupSpec(
    id: 'click',
    label: Words('Actions'),
    open: true,
    shownWhen: _isButton,
    count: JsonPath('actions'),
    rows: <RowSpec>[
      ActionRows(
        JsonPath('actions'),
        Words('Actions'),
        scope: ActionScope.inventory,
      ),
    ],
  ),
  const GroupSpec(
    id: 'condition',
    label: Words('Condition'),
    open: true,
    shownWhen: _isToggle,
    rows: <RowSpec>[
      TextRow(JsonPath('condition'), Words('Condition'), preview: true),
      TextRow(
        JsonPath('expectedValue'),
        Words('Expected value'),
        preview: true,
      ),
    ],
  ),
  _toggleIcon('trueIcon', const Words('True icon')),
  _toggleIcon('falseIcon', const Words('False icon')),
  _toggleActions('trueActions', const Words('Actions when it turns on')),
  _toggleActions('falseActions', const Words('Actions when it turns off')),
];

GroupSpec _toggleIcon(String key, Words label) => GroupSpec(
  id: key,
  label: label,
  open: true,
  shownWhen: _isToggle,
  rows: <RowSpec>[IconRows(JsonPath(key), const Words('Icon'), kinds: _items)],
);

GroupSpec _toggleActions(String key, Words label) => GroupSpec(
  id: key,
  label: label,
  shownWhen: _isToggle,
  count: JsonPath(key),
  rows: <RowSpec>[
    ActionRows(
      JsonPath(key),
      const Words('Actions'),
      scope: ActionScope.inventory,
    ),
  ],
);

bool _isButton(PropertyContext body) => ItemBody.of(body) == ItemBody.button;
