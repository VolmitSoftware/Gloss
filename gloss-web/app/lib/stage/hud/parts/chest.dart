import '../../../l10n/hui_localizations.dart';
import '../../slots.dart' show StageCursor;
import '../hud_mark.dart';
import '../hud_text.dart';
import 'item.dart';
import 'tooltip.dart';
import 'window.dart';

final class HudSlot {
  const HudSlot({
    this.item,
    this.tooltip = const <HudLine>[],
    this.id,
    this.label,
  });

  final HudItem? item;
  final List<HudLine> tooltip;

  /// Answers a press on the slot, which is called [label].
  final Object? id;
  final String? label;
}

/// The window of a chest, a hopper or a dispenser over the darkened world.
final class HudChest implements HudWindow {
  const HudChest(
    this.title,
    this.slots, {
    required this.columns,
    this.items = const <HudItem?>[],
    this.marked,
    this.marks = false,
    this.tips = true,
    this.held,
    this.resizes = false,
    this.grips = false,
  });

  final HudLine title;

  /// [columns] in a row: 9, 5 or 3.
  final List<HudSlot> slots;
  final int columns;

  /// What the player has: 27 slots, then the hotbar.
  final List<HudItem?> items;

  /// The slot that is open in Properties.
  final int? marked;

  /// Whether a press opens the slot there.
  final bool marks;

  /// Whether the pointer brings up the names of the items.
  final bool tips;

  /// The slot whose item hangs on the pointer.
  final int? held;

  /// Whether the lower edge can be dragged, and whether that shows before the
  /// pointer is there.
  final bool resizes, grips;

  /// The lower edge as the id of a spot.
  static const String edge = 'chest-edge';

  /// The id of a slot, and the slot of an id.
  static String slotId(int index) => 'slot-$index';
  static int? slotIn(Object? id) => id is String && id.startsWith('slot-')
      ? int.parse(id.substring('slot-'.length))
      : null;

  int get rows => slots.length ~/ columns;

  /// The texture, the size of the window and its first slot.
  ({String sprite, int height, int x, int y}) get _shape => switch (columns) {
    5 => (sprite: 'container/hopper', height: 133, x: 44, y: 20),
    3 => (sprite: 'container/dispenser', height: 166, x: 62, y: 17),
    _ => (sprite: 'container/generic_54', height: 114 + rows * 18, x: 8, y: 18),
  };

  static const int width = 176;

  ({int x, int y}) originOn(HudSheet sheet) =>
      (x: (sheet.width - width) ~/ 2, y: (sheet.height - _shape.height) ~/ 2);

  /// Where the item of a slot stands.
  ({int x, int y}) slotOn(HudSheet sheet, int index) {
    final ({int x, int y}) origin = originOn(sheet);
    return (
      x: origin.x + _shape.x + index % columns * 18,
      y: origin.y + _shape.y + index ~/ columns * 18,
    );
  }

  @override
  bool get fillsScreen => false;
  @override
  bool get blurs => false;

  @override
  void lay(HudSheet sheet) {
    final (x: int left, y: int top) = originOn(sheet);
    final int height = _shape.height;
    sheet.fill(0, 0, sheet.width, sheet.height, 0xC0101010, below: 0xD0101010);
    if (columns == 9) {
      final int upper = rows * 18 + 17;
      sheet
        ..image(_shape.sprite, left, top, height: upper)
        ..image(_shape.sprite, left, top + upper, top: 126, height: 96);
    } else {
      sheet.image(_shape.sprite, left, top);
    }
    final int titleX = columns == 3
        ? (width - sheet.font.width(title)) ~/ 2
        : 8;
    sheet.words(title, left + titleX, top + 6, shadow: false);
    List<HudLine>? tooltip = layInventory(
      sheet,
      items,
      left,
      top + height,
      gap: columns == 9 ? 83 : 82,
    );
    for (final (int i, HudSlot slot) in slots.indexed) {
      final (:int x, :int y) = slotOn(sheet, i);
      if (laySlot(sheet, i == held ? null : slot.item, x, y)) {
        tooltip = slot.tooltip;
      }
      if (i == marked) _mark(sheet, x, y);
      if (slot.id case final Object id) {
        sheet.spot(
          id,
          x - 1,
          y - 1,
          18,
          18,
          label: slot.label ?? slot.item?.name,
          pressed: marks ? i == marked : null,
        );
      }
    }
    if (resizes) _layEdge(sheet, left, top + height);
    final ({double x, double y})? pointer = sheet.pointer;
    if (pointer == null) return;
    final int x = pointer.x.floor(), y = pointer.y.floor();
    if (held case final int held) {
      slots[held].item?.lay(sheet, x - 8, y - 8);
    } else if (tooltip != null && tips) {
      layTooltip(sheet, tooltip, x, y);
    }
  }

  void _layEdge(HudSheet sheet, int left, int bottom) {
    sheet.spot(
      edge,
      left,
      bottom - 5,
      width,
      18,
      cursor: StageCursor.resizeVertical,
    );
    if (!grips && !sheet.hovers(left, bottom - 5, width, 18)) return;
    sheet
      ..fill(sheet.middle - 13, bottom + 2, 26, 4, 0xFF000000)
      ..fill(sheet.middle - 12, bottom + 3, 24, 2, 0xFFFFFFFF);
  }

  static void _mark(HudSheet sheet, int x, int y) {
    for (final (int grow, int color) in const <(int, int)>[
      (2, 0xFF000000),
      (1, 0xFFFFFFFF),
    ]) {
      final int left = x - grow, top = y - grow, side = 16 + 2 * grow;
      sheet
        ..fill(left, top, side, 1, color)
        ..fill(left, top + side - 1, side, 1, color)
        ..fill(left, top + 1, 1, side - 2, color)
        ..fill(left + side - 1, top + 1, 1, side - 2, color);
    }
  }

  @override
  Iterable<String> get spoken => <String>[
    title.plain,
    for (final HudSlot slot in slots) ...<String>[
      ?slot.item?.name,
      for (final HudLine line in slot.tooltip.skip(1)) line.plain,
    ],
  ];
}

/// The item of a slot. Answers whether the pointer is on it.
bool laySlot(HudSheet sheet, HudItem? item, int x, int y) {
  final bool over = sheet.hovers(x - 1, y - 1, 18, 18);
  if (over) sheet.image('container/slot_highlight_back', x - 4, y - 4);
  item?.lay(sheet, x, y);
  if (over) sheet.image('container/slot_highlight_front', x - 4, y - 4);
  return over;
}

/// What the player has with him, in the lower part of a window that ends at
/// [bottom]: 27 slots, [gap] over its edge, then the hotbar. Answers the
/// tooltip of what is under the pointer.
List<HudLine>? layInventory(
  HudSheet sheet,
  List<HudItem?> items,
  int left,
  int bottom, {
  required int gap,
}) {
  sheet.words(
    HudLine.plain(huiText('Inventory'), color: _windowInk),
    left + 8,
    bottom - 94,
    shadow: false,
  );
  List<HudLine>? tooltip;
  for (final (int i, HudItem? item) in items.indexed) {
    final int y = bottom - gap + (i < 27 ? i ~/ 9 * 18 : 58);
    final bool over = laySlot(sheet, item, left + 8 + i % 9 * 18, y);
    if (over && item != null) {
      tooltip = <HudLine>[HudLine.plain(item.name)];
    }
  }
  return tooltip;
}

const int _windowInk = 0x404040;
