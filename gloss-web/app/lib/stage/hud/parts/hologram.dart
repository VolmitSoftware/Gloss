import 'dart:math' as math;

import '../hud_mark.dart';
import '../hud_state.dart';
import '../hud_text.dart';
import 'sidebar.dart';

/// A text display in the world, seen from the front.
final class HudHologram implements HudPart {
  const HudHologram(
    this.lines, {
    this.distance = 3,
    this.up = .4,
    this.right = 0,
    this.size = 1,
    this.plate = 0x40000000,
    this.shadow = false,
    this.ids = const <int, Object>{},
    this.beside,
  });

  /// From top to bottom.
  final List<HudLine> lines;

  /// Where its lowest line stands from the eye of the player, in blocks.
  final double distance, up, right;
  final double size;

  /// The colour behind it, `0xAARRGGBB`.
  final int plate;
  final bool shadow;

  /// The rows that answer a press.
  final Map<int, Object> ids;

  /// Keeps to the left of this one, and is smaller where that is not enough.
  final HudSidebar? beside;

  static const double _pixel = .025;
  static final double _slope = math.tan(35 * math.pi / 180);

  /// Half a pixel of the screen is not to be seen, so a text keeps to whole
  /// ones as long as it is not smaller than one.
  static double _whole(double scale) =>
      scale < 1 ? scale : (scale * 2).round() / 2;

  @override
  void lay(HudSheet sheet) {
    final double block = sheet.height / 2 / _slope / distance;
    double scale = _whole(block * _pixel * size);
    int widest = 0;
    for (final HudLine line in lines) {
      widest = math.max(widest, sheet.font.width(line));
    }
    if (widest == 0) return;
    double middle = sheet.width / 2 + right * block;
    if (beside case final HudSidebar beside) {
      final double room = beside.leftOn(sheet) - 4;
      scale = math.min(scale, (room - 4) / widest);
      middle = math.min(middle, room - widest * scale / 2);
    }
    final double top =
        sheet.height / 2 - up * block - lines.length * 10 * scale;
    final int left = (middle - widest * scale / 2).round();
    sheet.fill(
      (left - scale).round(),
      (top - scale).round(),
      ((widest + 1) * scale).round(),
      ((lines.length * 10 + 1) * scale).round(),
      plate,
    );
    for (final (int i, HudLine line) in lines.indexed) {
      final int width = sheet.font.width(line);
      final int x = (middle - width * scale / 2).round();
      final int y = (top + i * 10 * scale).round();
      sheet.words(line, x, y, scale: scale, shadow: shadow);
      if (ids[i] case final Object id) {
        sheet.spot(
          id,
          left,
          y - 1,
          (widest * scale).round(),
          (10 * scale).round(),
          label: line.plain,
        );
      }
    }
  }

  @override
  Iterable<String> get spoken => spokenLines(lines);
}
