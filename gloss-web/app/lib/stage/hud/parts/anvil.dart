import '../../slots.dart' show StageCursor;
import '../hud_mark.dart';
import '../hud_text.dart';
import 'chat.dart' show HudTyped, layTyped;
import 'chest.dart';
import 'item.dart';
import 'tooltip.dart';
import 'window.dart';

/// `AnvilScreen` with a sheet of paper that somebody gives a name.
final class HudAnvil implements HudWindow {
  const HudAnvil(
    this.title,
    this.typed, {
    required this.paper,
    this.result,
    this.items = const <HudItem?>[],
  });

  final HudLine title;
  final HudTyped typed;
  final HudItem paper;

  /// Null while the name is the one that the paper has already.
  final HudItem? result;

  /// What the player has: 27 slots, then the hotbar.
  final List<HudItem?> items;

  static const String field = 'anvil-field', taken = 'anvil-result';
  static const int width = 176, height = 166;

  @override
  bool get fillsScreen => false;
  @override
  bool get blurs => false;

  @override
  void lay(HudSheet sheet) {
    final int left = (sheet.width - width) ~/ 2;
    final int top = (sheet.height - height) ~/ 2;
    sheet
      ..fill(0, 0, sheet.width, sheet.height, 0xC0101010, below: 0xD0101010)
      ..image('container/anvil', left, top)
      ..image('container/anvil/text_field', left + 59, top + 20);
    if (result == null) {
      sheet.image('container/anvil/error', left + 99, top + 45);
    }
    sheet.words(title, left + 60, top + 6, shadow: false);
    layTyped(sheet, typed, left + 62, top + 24, 103, color: 0xFFFFFF);
    List<HudLine>? tooltip = layInventory(
      sheet,
      items,
      left,
      top + height,
      gap: 82,
    );
    for (final (HudItem? item, int x) in <(HudItem?, int)>[
      (paper, 27),
      (null, 76),
      (result, 134),
    ]) {
      if (laySlot(sheet, item, left + x, top + 47) && item != null) {
        tooltip = <HudLine>[HudLine.plain(item.name)];
      }
    }
    sheet
      ..spot(field, left + 60, top + 21, 107, 14, cursor: StageCursor.text)
      ..spot(
        taken,
        left + 133,
        top + 46,
        18,
        18,
        label: result?.name ?? paper.name,
      );
    if (tooltip != null) {
      final (:double x, :double y) = sheet.pointer!;
      layTooltip(sheet, tooltip, x.floor(), y.floor());
    }
  }

  @override
  Iterable<String> get spoken => <String>[title.plain, typed.text];
}
