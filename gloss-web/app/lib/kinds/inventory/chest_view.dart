import '../../l10n/hui_localizations.dart';
import '../../logic/gloss_text.dart';
import '../../logic/mc_text.dart';
import '../../model/gloss_inventory.dart';
import '../../property/specs.dart';
import '../../services/catalogs.dart';
import '../../stage/hud/hud_text.dart';
import '../../stage/hud/parts/chest.dart';
import '../../stage/hud/parts/item.dart';
import '../scoreboard/game_text.dart';
import 'chest_toggles.dart';
import 'chest_window.dart';
import 'item_attributes.dart';
import 'shown_item.dart';

/// What the player has with him. Two stacks are enough to tell his rows from
/// those of the chest.
List<HudItem?> sampleItems(HuiCatalogs catalogs) => <HudItem?>[
  for (final (String id, int count) in const <(String, int)>[
    ('paper', 3),
    ('diamond', 8),
  ])
    HudItem(
      ShownItem('minecraft:$id').ownName,
      picture: ShownItem('minecraft:$id').texture(catalogs),
      count: count,
    ),
];

/// A chest as the sample sees it at one moment.
final class ChestView {
  ChestView(
    GlossInventoryDoc document,
    this.text, {
    required this.catalogs,
    int look = -1,
    PartRef? lookPart,
    int page = 0,
    this.toggles,
    this.values = const <String, Object>{},
  }) : window = ChestWindow(
         document,
         look: look < 0 ? null : document.variants[look],
         lookPart: lookPart,
         scope: text.person,
         nowMs: text.ms,
         page: page,
       );

  final GameText text;
  final HuiCatalogs catalogs;
  final ChestWindow window;

  /// What presses made of the toggles. Without it each shows what its
  /// condition says.
  final ChestToggles? toggles;

  /// What actions have set.
  final Map<String, Object> values;

  /// The place of the look that the sample gets, or -1 for Default. The
  /// highest priority goes first, then the id, as on the server.
  static int lookFor(GlossInventoryDoc document, GameText text) {
    int found = -1;
    int rank(Map<String, Object?> look) => switch (look['priority']) {
      final num priority => priority.toInt(),
      _ => 0,
    };
    for (final (int index, Map<String, Object?> look)
        in document.variants.indexed) {
      if (!text.shows(look['when'] ?? 'false')) continue;
      if (found >= 0) {
        final Map<String, Object?> before = document.variants[found];
        final int order = rank(look).compareTo(rank(before));
        if (order < 0 ||
            order == 0 && '${look['id']}'.compareTo('${before['id']}') >= 0) {
          continue;
        }
      }
      found = index;
    }
    return found;
  }

  /// The window. [id] names what answers a press on a slot, or null for one
  /// that takes none.
  HudChest hud({
    required Object? Function(ChestSlot slot) id,
    int? marked,
    bool marks = false,
    List<HudItem?> items = const <HudItem?>[],
    int? held,
    bool tips = true,
    bool resizes = false,
    bool grips = false,
  }) => HudChest(
    // The title goes through the old way of the server, so tags stay as they
    // are written.
    HudLine.of(text.line(window.title, color: mcContainerTitleColor)),
    <HudSlot>[for (final ChestSlot slot in window.slots) _slot(slot, id(slot))],
    columns: window.columns,
    items: <HudItem?>[...List<HudItem?>.filled(27, null), ...items],
    marked: marked,
    marks: marks,
    held: held,
    tips: tips,
    resizes: resizes && window.columns == 9,
    grips: grips,
  );

  HudSlot _slot(ChestSlot slot, Object? id) {
    final ShownItem? item = itemIn(slot);
    if (item == null) {
      return HudSlot(
        id: id,
        label: huiText('Slot {slot}, empty', <String, Object?>{
          'slot': slot.index,
        }),
      );
    }
    final HudLine name = switch (item.name) {
      null => HudLine.plain(item.ownName),
      final String name => _written(name, slot),
    };
    final String plain = name.plain.trim();
    return HudSlot(
      item: HudItem(
        item.plainName,
        picture: item.texture(catalogs),
        count: item.count,
      ),
      tooltip: <HudLine>[
        name,
        for (final String line in item.lore)
          _written(line, slot, color: 0xAA00AA),
        if (item.standsFor case final String kind)
          HudLine.plain(
            huiText('Not drawable in a chest slot ({kind})', <String, Object?>{
              'kind': kind,
            }),
            color: 0xAAAAAA,
          ),
        ...itemAttributes(item.material),
      ],
      id: id,
      label: huiText('Slot {slot}, {name}', <String, Object?>{
        'slot': slot.index,
        'name': plain.isEmpty || item.name == null ? item.plainName : plain,
      }),
    );
  }

  /// The item that a slot shows now, or null.
  ShownItem? itemIn(ChestSlot slot) => switch (slot.body['type']) {
    'toggle' => ShownItem.of(slot.body[isOn(slot) ? 'trueIcon' : 'falseIcon']),
    'decoration' || 'button' => ShownItem.of(slot.body['icon']),
    _ => null,
  };

  bool isOn(ChestSlot slot) {
    final Object? condition = slot.body['condition'];
    final Object? wanted = slot.body['expectedValue'];
    bool starts() =>
        _plain(condition, slot).toLowerCase() ==
        _plain(wanted, slot).toLowerCase();
    return toggles?.resolve(
          slot.index,
          slot.listed ? '${slot.entry}' : slot.body,
          listed: slot.listed,
          changes: _readsViewer(condition) || _readsViewer(wanted),
          starts: starts,
        ) ??
        starts();
  }

  /// `TextPipeline.viewerDependent`.
  static bool _readsViewer(Object? text) =>
      text is String && _changing.hasMatch(text);
  static final RegExp _changing = RegExp(r'\{\{|%.*%|\|.*\|', dotAll: true);

  /// Letters without a colour of their own lean, as the client has them.
  HudLine _written(
    String raw,
    ChestSlot slot, {
    int color = mcDefaultTextColor,
  }) => HudLine.of(
    text.line('&o$raw', rich: true, color: color, samples: _samples(slot)),
  );

  String _plain(Object? raw, ChestSlot slot) => raw is String
      ? plainGlossLine(text.line(raw, rich: true, samples: _samples(slot)))
            .trim()
      : '';

  GlossTextExpressionSamples? _samples(ChestSlot slot) =>
      slot.variables.isEmpty && values.isEmpty
      ? null
      : text.samplesWith(<String, Object>{...values, ...slot.variables});
}
