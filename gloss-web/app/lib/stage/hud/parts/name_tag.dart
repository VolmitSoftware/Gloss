import 'dart:math' as math;

import '../hud_mark.dart';
import '../hud_state.dart';
import '../hud_text.dart';

/// Lines of text over somebody who stands in front of the player, such as his
/// name with an objective under it.
final class HudNameTag implements HudPart {
  const HudNameTag(this.lines, {this.distance = 3});

  /// From top to bottom.
  final List<HudLine> lines;

  /// How far away he stands, in blocks.
  final double distance;

  /// A player's name stands half a block over his 1.8, the eye is at 1.62.
  static const double _height = 1.8 + .5 - 1.62;

  /// Of one pixel of the text, in blocks.
  static const double _pixel = .025;

  static final double _slope = math.tan(35 * math.pi / 180);

  @override
  void lay(HudSheet sheet) {
    final double block = sheet.height / 2 / _slope / distance;
    final double scale = block * _pixel;
    double top = sheet.height / 2 - _height * block;
    for (final HudLine line in lines.reversed) {
      final double width = sheet.font.width(line) * scale;
      final int left = (sheet.middle - width / 2).round();
      sheet
        ..fill(
          (left - scale).round(),
          (top - scale).round(),
          (width + 2 * scale).round(),
          (10 * scale).round(),
          0x40000000,
        )
        ..words(line, left, top.round(), scale: scale, shadow: false);
      top -= 9 * 1.15 * scale;
    }
  }

  @override
  Iterable<String> get spoken => spokenLines(lines);
}
