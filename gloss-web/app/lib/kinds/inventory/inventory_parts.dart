import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon;

import '../../l10n/hui_localizations.dart';
import '../../logic/duration_value.dart';
import '../../model/gloss_inventory.dart';
import '../../property/json_path.dart';
import '../../property/looks.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/specs.dart';
import '../../state/editor_store.dart' show StoreOpenDocument;
import '../../value/value_rows.dart';
import '../container_preview/presence_row.dart';
import '../menu/named_actions.dart';
import '../scoreboard/game_text.dart' show plainGlossText;
import 'chest_window.dart';
import 'item_body.dart';
import 'mask_row.dart';
import 'shown_item.dart';

// --- keys and slots ---------------------------------------------------------------

/// The items of the mask, one per character.
final PartGroup inventoryKeys = _keysAt(const JsonPath('keys'));

/// Items for single slots, which go before the mask.
final PartGroup inventorySlots = _slotsAt(const JsonPath('slots'));

const JsonPath _lookKeys = JsonPath('presentation.keys');
const JsonPath _lookSlots = JsonPath('presentation.slots');

PartGroup _keysAt(JsonPath list) => PartGroup(
  id: 'keys',
  label: const Words('Keys'),
  list: list,
  ordered: false,
  line: (PropertyContext part) => _itemLine(part, '${part.root.last}'),
  page: (PropertyContext _) => _keyPage,
  copyName: _nextKey,
  add: <PartAdd>[
    for (final ItemBody body in ItemBody.values)
      PartAdd.by(
        body.title,
        icon: body.icon,
        run: (PropertyContext holder) => _addKey(holder, list, body),
      ),
  ],
);

PartGroup _slotsAt(JsonPath list) => PartGroup(
  id: 'slots',
  label: const Words('Slots'),
  list: list,
  ordered: false,
  entries: (PropertyContext holder) => <PartEntry>[
    // The file has them in the order in which somebody wrote them.
    for (final String slot in _names(
      holder.value(list),
    ).toList()..sort(_bySlot))
      (key: slot, path: list.key(slot)),
  ],
  line: (PropertyContext part) => _itemLine(
    part,
    huiText('Slot {slot}', <String, Object?>{'slot': part.root.last}),
  ),
  page: (PropertyContext _) => _slotPage,
  copyName: _nextSlot,
  add: <PartAdd>[
    for (final ItemBody body in ItemBody.values)
      PartAdd.by(
        body.title,
        icon: body.icon,
        run: (PropertyContext holder) => _addSlot(holder, list, body),
      ),
  ],
);

int _bySlot(String a, String b) => switch ((int.tryParse(a), int.tryParse(b))) {
  (final int a, final int b) => a.compareTo(b),
  _ => a.compareTo(b),
};

Iterable<String> _names(Object? map) =>
    map is Map<String, Object?> ? map.keys : const <String>[];

final PageSpec _keyPage = PageSpec(
  itemGroups(
    head: const <RowSpec>[
      NameRow.key(
        label: Words('Key'),
        check: _oneCharacter,
        rename: _renameKey,
      ),
    ],
  ),
);

final PageSpec _slotPage = PageSpec(
  itemGroups(
    head: const <RowSpec>[
      NameRow.key(label: Words('Slot'), rename: _renameSlot),
    ],
  ),
);

/// Its name, and which item it is.
PartLine _itemLine(PropertyContext part, String name) {
  final ItemBody? body = ItemBody.of(part);
  final ShownItem? item = ShownItem.of(
    part.value(const JsonPath('icon')) ??
        part.value(const JsonPath('trueIcon')),
  );
  return PartLine(
    name,
    note: item == null ? null : itemTitle(item),
    leading: item == null || body == null
        ? null
        : ItemPicture(item, session: part.session),
    icon: body?.icon ?? ArcaneIcon.circleQuestionMark,
  );
}

/// The name that the item shows, without its colours.
String itemTitle(ShownItem item) {
  final String name = plainGlossText(item.name ?? '').trim();
  return name.isEmpty ? item.plainName : name;
}

String? _oneCharacter(String name) =>
    name.length == 1 ? null : huiText('A key is one character of the mask.');

GlossInventoryDoc? _documentOf(PropertyContext part) =>
    part.workspace.store.inventoryDoc;

/// The look that [part] stands in.
JsonPath? _lookOf(PropertyContext part) {
  final List<Object> steps = part.root.steps;
  return steps.length > 2 && steps.first == 'variants'
      ? JsonPath.of(steps.take(2))
      : null;
}

/// Gives a key another character, in the mask as well. A look without keys of
/// its own uses these, so its mask changes with them.
String? _renameKey(PropertyContext part, String from, String to) {
  final JsonPath? look = _lookOf(part);
  final JsonPath keys = part.root.parent!;
  final List<JsonPath> masks = <JsonPath>[
    if (look != null)
      look.join(const JsonPath('presentation.mask'))
    else ...<JsonPath>[
      const JsonPath('mask'),
      for (final (int index, Object? other) in switch (part.document.read(
        const JsonPath('variants'),
      )) {
        final List<Object?> looks => looks,
        _ => const <Object?>[],
      }.indexed)
        if (_names(_lookKeys.read(other)).isEmpty)
          JsonPath('variants[$index].presentation.mask'),
    ],
  ];
  final List<String> written = <String>[
    for (final JsonPath mask in masks) ...maskOf(part.document.read(mask)),
  ];
  bool inMask(String key) => written.any((String row) => row.contains(key));
  if (inMask(from) && inMask(to)) {
    return huiText('{name} already stands in the mask.', <String, Object?>{
      'name': to,
    });
  }
  return part.document.change((Map<String, Object?> document) {
    Object? next = jsonChanged(
      document,
      keys,
      (Object? map) => _renamed(map, from, to),
    );
    for (final JsonPath mask in masks) {
      final List<String> rows = maskOf(mask.read(next));
      if (rows.isEmpty) continue;
      next = jsonWith(next, mask, <Object?>[
        for (final String row in rows) row.replaceAll(from, to),
      ]);
    }
    return next;
  }, step: 'rename key');
}

String? _renameSlot(PropertyContext part, String from, String to) {
  final int size = _sizeOf(part);
  final int? slot = int.tryParse(to);
  if (slot == null || slot < 0 || slot >= size) {
    return huiText('Slots go from 0 to {last}.', <String, Object?>{
      'last': size - 1,
    });
  }
  final JsonPath slots = part.root.parent!;
  // `07` is the slot 7 for the server.
  if (part.document.read(slots.key('$slot')) != null) {
    return huiText('{name} is taken.', <String, Object?>{'name': slot});
  }
  return part.document.change(
    (Map<String, Object?> document) =>
        jsonChanged(document, slots, (Object? map) => _renamed(map, from, to)),
    step: 'move slot',
  );
}

Object? _renamed(Object? map, String from, String to) =>
    map is Map<String, Object?>
    ? <String, Object?>{
        for (final MapEntry<String, Object?> entry in map.entries)
          entry.key == from ? to : entry.key: entry.value,
      }
    : null;

int _sizeOf(PropertyContext part) => switch (_documentOf(part)) {
  final GlossInventoryDoc document => document.width * document.rows,
  null => 27,
};

/// Characters that are easy to tell apart in a mask.
const String _characters =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789#@%&*+=-';

String? _freeKey(PropertyContext part, Set<String> taken) {
  final String used = <String>[
    ...maskOf(part.document.read(const JsonPath('mask'))),
    part.document.read(const JsonPath('list.area')) as String? ?? '',
  ].join();
  for (final String letter in _characters.split('')) {
    if (!taken.contains(letter) && !used.contains(letter)) return letter;
  }
  part.session.messages.problem(huiText('No character is left for a key.'));
  return null;
}

String? _nextKey(PropertyContext part, Set<String> taken) =>
    _freeKey(part, taken);

String? _nextSlot(PropertyContext part, Set<String> taken) {
  final int size = _sizeOf(part);
  final int from = int.tryParse('${part.root.last}') ?? -1;
  for (int step = 1; step <= size; step++) {
    final String slot = '${(from + step) % size}';
    if (!taken.contains(slot)) return slot;
  }
  return _noSlot(part);
}

String? _noSlot(PropertyContext part) {
  part.session.messages.problem(huiText('Every slot is taken.'));
  return null;
}

String? _addKey(PropertyContext holder, JsonPath list, ItemBody body) {
  final Map<String, Object?> own = switch (holder.value(list)) {
    final Map<String, Object?> keys => keys,
    _ => const <String, Object?>{},
  };
  // The first key of a look takes the place of all the keys of the document,
  // so the look gets them as well.
  final Map<String, Object?> before = own.isEmpty && list == _lookKeys
      ? switch (holder.document.read(const JsonPath('keys'))) {
          final Map<String, Object?> keys => keys,
          _ => own,
        }
      : own;
  final String? key = _freeKey(holder, before.keys.toSet());
  if (key == null) return null;
  return _done(
    holder,
    holder.document.write(holder.root.join(list), <String, Object?>{
      ...before,
      key: body.start,
    }, step: 'add part'),
    key,
  );
}

String? _addSlot(PropertyContext holder, JsonPath list, ItemBody body) {
  final Set<String> taken = _names(holder.value(list)).toSet();
  final GlossInventoryDoc? document = _documentOf(holder);
  if (document == null) return null;
  final Object? look = holder.root.isDocument
      ? null
      : holder.value(JsonPath.document);
  final ChestWindow window = ChestWindow(
    document,
    look: look is Map<String, Object?> ? look : null,
  );
  final int? slot =
      freeSlots(window).firstOrNull ??
      <int>[
        for (int index = 0; index < window.slots.length; index++)
          if (!taken.contains('$index')) index,
      ].firstOrNull;
  if (slot == null) return _noSlot(holder);
  return _done(
    holder,
    holder.document.write(
      holder.root.join(list).key('$slot'),
      body.start,
      step: 'add part',
    ),
    '$slot',
  );
}

String? _done(PropertyContext holder, String? refused, String key) {
  if (refused == null) return key;
  holder.session.messages.problem(refused);
  return null;
}

// --- the list ---------------------------------------------------------------------

bool _isOn(PropertyContext list) => list.isWritten(JsonPath.document);

/// Items out of an expression, a page of them at a time. A document has one.
final PartGroup inventoryList = PartGroup(
  id: listPart.group,
  label: const Words('List'),
  list: const JsonPath('list'),
  ordered: false,
  fixed: true,
  entries: (PropertyContext _) => <PartEntry>[
    (key: listPart.key, path: const JsonPath('list')),
  ],
  line: (PropertyContext list) => PartLine(
    huiText('List'),
    note: list.text(const JsonPath('source')),
    icon: ArcaneIcon.listIcon,
    muted: !_isOn(list),
  ),
  page: (PropertyContext _) => _listPage,
);

final PageSpec _listPage = PageSpec(<GroupSpec>[
  const GroupSpec(
    id: 'list',
    label: Words('List'),
    open: true,
    rows: <RowSpec>[
      PresenceRow(
        JsonPath.document,
        Words('Enabled'),
        make: _newList,
        onWrite: _startList,
      ),
      ExpressionRow(
        JsonPath('source'),
        null,
        result: ExpressionKind.text,
        shownWhen: _isOn,
      ),
      TextRow(
        JsonPath('var'),
        null,
        code: true,
        shownWhen: _isOn,
        onWrite: _variable,
      ),
      TextRow(JsonPath('area'), null, code: true, limit: 1, shownWhen: _isOn),
      NumberRow(
        JsonPath('pageSize'),
        null,
        rule: NumberRule(min: 1, max: 54, whole: true),
        shownWhen: _isOn,
      ),
      TimeRow(
        JsonPath('refreshTicks'),
        null,
        unit: HuiDurationUnit.ticks,
        rule: NumberRule(min: 0, max: 1200, whole: true),
        advanced: true,
        shownWhen: _isOn,
      ),
    ],
  ),
  for (final GroupSpec group in itemGroups())
    GroupSpec(
      id: 'template-${group.id}',
      label: group.id == 'item' ? const Words('Template') : group.label,
      base: const JsonPath('template'),
      open: true,
      count: group.count,
      rows: group.rows,
      shownWhen: (PropertyContext template) =>
          template.document.isWritten(const JsonPath('list')) &&
          (group.shownWhen?.call(template) ?? true),
    ),
]);

String? _variable(PropertyContext list, Object? name) =>
    RegExp(r'^[a-z][a-z0-9_]*$').hasMatch('$name')
    ? list.document.write(list.root.key('var'), name, step: 'change variable')
    : huiText(
        'Start with a small letter, then letters, digits and underscores.',
      );

Map<String, Object?> _newList(PropertyContext list) {
  final GlossInventoryDoc? document = _documentOf(list);
  // A character of the mask without an item is what the list is for.
  final String area =
      <String>[
        for (final String row in document?.mask ?? const <String>[])
          ...row.split(''),
      ].where((String cell) => !document!.keys.containsKey(cell)).firstOrNull ??
      '.';
  return <String, Object?>{
    'area': area,
    'var': 'entry',
    'source': "['stone', 'dirt', 'oak_log']",
    'template': <String, Object?>{
      ...ItemBody.button.start,
      'icon': <String, Object?>{
        'type': 'item',
        'item': 'minecraft:stone',
        'name': '&f{{ entry }}',
      },
    },
  };
}

/// Without a mask there is no room for the list, so an empty one is written
/// with it.
String? _startList(PropertyContext list, Object? value) {
  final GlossInventoryDoc? document = _documentOf(list);
  return list.document.writeAll(<JsonPath, Object?>{
    const JsonPath('list'): value,
    if (document != null && document.mask.isEmpty)
      const JsonPath('mask'): <Object?>[
        for (int row = 0; row < document.rows; row++) '.' * document.width,
      ],
  }, step: 'add list');
}

// --- looks ------------------------------------------------------------------------

/// Another window for some viewers. Its title, mask and keys are those of the
/// document while it has none; its slots are always its own.
final PartGroup inventoryLooks = PartGroup(
  id: 'looks',
  label: const Words('Looks'),
  list: const JsonPath('variants'),
  line: (PropertyContext look) => PartLine(
    partName(look),
    note: look.text(const JsonPath('when')),
    icon: ArcaneIcon.layers,
  ),
  page: (PropertyContext _) => _lookPage,
  add: const <PartAdd>[
    PartAdd(Words('Look'), make: _newLook, icon: ArcaneIcon.layers),
  ],
  below: <PartGroup>[_keysAt(_lookKeys), _slotsAt(_lookSlots)],
);

final PageSpec _lookPage = const LookSpec(
  page: PageSpec(<GroupSpec>[
    GroupSpec(
      id: 'window',
      label: Words('Window'),
      open: true,
      rows: <RowSpec>[titleRow, MaskRow(JsonPath('mask'), Words('Mask'))],
    ),
  ]),
  defaults: JsonPath.document,
  follows: <String>{'window'},
).lookPage;

const TextRow titleRow = TextRow(
  JsonPath('title'),
  Words('Title'),
  preview: true,
);

Object? _newLook(PropertyContext document) {
  final Object? looks = document.value(const JsonPath('variants'));
  final Object? slots = document.value(const JsonPath('slots'));
  return <String, Object?>{
    'id': freeName('variant', <String>{
      if (looks is List<Object?>)
        for (final Object? look in looks)
          if (look case {'id': final String id}) id,
    }),
    'when': 'viewer.healthPercent <= 25',
    'presentation': <String, Object?>{
      if (slots is Map<String, Object?> && slots.isNotEmpty) 'slots': slots,
    },
  };
}

// --- actions ----------------------------------------------------------------------

/// The actions with a name are the ones of a menu, with what an inventory can
/// do.
final PartGroup inventoryActions = PartGroup(
  id: namedActions.id,
  label: namedActions.label,
  list: namedActions.list,
  ordered: false,
  line: namedActions.line,
  add: namedActions.add,
  page: (PropertyContext part) => _actionPage ??= PageSpec(<GroupSpec>[
    namedActions.page(part).groups.first,
    const GroupSpec(
      id: 'steps',
      label: Words('Actions'),
      open: true,
      count: JsonPath.document,
      rows: <RowSpec>[
        ActionRows(
          JsonPath.document,
          Words('Actions'),
          scope: ActionScope.inventory,
        ),
      ],
    ),
  ]),
);

PageSpec? _actionPage;
