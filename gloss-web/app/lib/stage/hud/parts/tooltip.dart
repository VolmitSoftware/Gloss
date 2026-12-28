import 'dart:math' as math;

import '../hud_mark.dart';
import '../hud_text.dart';

/// The client's tooltip: at the pointer, turned to the left when there is no
/// room, and never below the edge.
void layTooltip(HudSheet sheet, List<HudLine> lines, int mouseX, int mouseY) {
  if (lines.isEmpty) return;
  int width = 0;
  for (final HudLine line in lines) {
    width = math.max(width, sheet.font.width(line));
  }
  // The name stands two pixels away from what follows it.
  final int height = lines.length == 1 ? 8 : lines.length * 10;
  int x = mouseX + 12, y = mouseY - 12;
  if (x + width > sheet.width) x = math.max(x - 24 - width, 4);
  if (y + height + 3 > sheet.height) y = sheet.height - height - 3;
  for (final String part in const <String>['background', 'frame']) {
    sheet.image(
      'tooltip/$part',
      x - 12,
      y - 12,
      width: width + 24,
      height: height + 24,
    );
  }
  for (final (int i, HudLine line) in lines.indexed) {
    sheet.words(line, x, y + i * 10 + (i > 0 ? 2 : 0));
  }
}
