import 'dart:math' as math;

import '../hud_mark.dart';
import '../hud_text.dart';

/// `AbstractButton`: a press on it is a press on [id]. Without one it is there
/// to be seen, like the buttons of the client's own screens.
void layButton(
  HudSheet sheet,
  HudLine label,
  int x,
  int y,
  int width, {
  int height = 20,
  Object? id,
  bool enabled = true,
  String? icon,
  String? named,
  bool? pressed,
}) {
  final bool hovered = enabled && sheet.hovers(x, y, width, height);
  sheet.image(
    enabled
        ? hovered
              ? 'widget/button_highlighted'
              : 'widget/button'
        : 'widget/button_disabled',
    x,
    y,
    width: width,
    height: height,
  );
  if (icon != null) sheet.image(icon, x, y);
  layLabel(
    sheet,
    enabled ? label : HudLine.plain(label.plain, color: 0xA0A0A0),
    x + 2,
    y,
    width - 4,
    height,
  );
  if (id != null && enabled) {
    sheet.spot(
      id,
      x,
      y,
      width,
      height,
      label: named ?? label.plain,
      pressed: pressed,
    );
  }
}

/// `ActiveTextCollector.defaultScrollingHelper`: in the middle, or to and fro
/// where there is no room.
void layLabel(
  HudSheet sheet,
  HudLine label,
  int x,
  int y,
  int width,
  int height,
) {
  final int top = y + (height - 9) ~/ 2 + 1;
  final int wide = sheet.font.width(label);
  if (wide <= width) {
    sheet.words(label, x + width ~/ 2 - wide ~/ 2, top);
    return;
  }
  final int over = wide - width;
  final double period = math.max(over * .5, 3);
  final double seconds = sheet.tick / 20;
  final double share =
      math.sin(math.pi / 2 * math.cos(math.pi * 2 * seconds / period)) / 2 + .5;
  sheet.crop(
    x,
    y,
    width,
    height,
    () => sheet.words(label, x - (share * over).toInt(), top),
  );
}

/// `HeaderAndFooterLayout`: something [size] high in a band of the screen.
int bandMiddle(int top, int band, int size) => top + (band - size + 1) ~/ 2;
