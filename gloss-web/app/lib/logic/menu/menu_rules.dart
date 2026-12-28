import '../../model/gloss_hologram_box.dart';
import '../../model/hui_component.dart';
import '../../model/hui_menu.dart';
import '../gloss_show.dart';
import '../gloss_text.dart';
import '../java_numbers.dart';
import '../scoreboard_selection.dart' show GlossConditionContext;
import '../world_choice.dart';

/// The look that an open menu has for [viewer], null for the menu itself.
HuiMenuVariant? menuLook(
  List<HuiMenuVariant> looks,
  GlossConditionContext viewer, {
  int nowMs = 0,
}) => strongest(
  looks,
  priority: (HuiMenuVariant look) => look.priority,
  id: (HuiMenuVariant look) => look.id,
  holds: (HuiMenuVariant look) =>
      glossShowMatches(look.when, scope: viewer, nowMs: nowMs),
);

/// Pixels an image of a menu may have on each side. A bigger one shows the
/// checkerboard, and so does an animated one with a single frame that is.
const int menuImageMost = 16;

/// Ticks between two readings of the text of an icon; 0 for never again.
int menuTextEvery(String text, int? refreshTicks, {bool functions = true}) =>
    refreshTicks ?? (functions && glossTextRequiresFastRefresh(text) ? 1 : 10);

/// The state a toggle opens in, from its two texts as the viewer reads them.
bool toggleOpensOn(String condition, String? expected) =>
    condition.toLowerCase() == expected?.toLowerCase();

/// What a slider that holds [held] holds after a click with [trigger].
double sliderAfter(HuiSliderData slider, Object? held, String trigger) {
  final double low = javaFloat(slider.min ?? 0);
  final double high = javaFloat(slider.max ?? 100);
  final double authored = slider.step ?? 1;
  final double step =
      javaFloat(authored > 0 ? authored : 1) *
      (trigger.startsWith('shift_') ? 5 : 1);
  final double now = held is num ? javaClamp(held.toDouble(), low, high) : low;
  return javaClamp(
    trigger.endsWith('right_click') ? now - step : now + step,
    low,
    high,
  );
}

/// Which of the planes a look runs into, by how far away each is; null for one
/// that it misses. The earlier of two equal ones wins.
int? nearestHit(Iterable<double?> distances, double most) {
  int? nearest;
  double least = double.infinity;
  for (final (int index, double? distance) in distances.indexed) {
    if (distance == null || distance > most || distance >= least) continue;
    nearest = index;
    least = distance;
  }
  return nearest;
}

/// How far the frame of a text reaches past the text, in blocks. [scale] is
/// that of the menu times the `scaleY` of the text.
double textFrame(GlossHologramBox box, double scale) =>
    box.enabled ? (box.padding + box.borderWidth) * 0.025 * scale : 0;

/// A tooltip hangs in front of its button and above the icon of it.
abstract final class TooltipPlace {
  /// Towards the viewer, in blocks of the menu.
  static const double forward = 0.05;

  /// Between the icon and the pane; [icon] and [pane] are the [textFrame] of
  /// the two, 0 for an icon that is not a text.
  static double gap(double scale, {double icon = 0, double pane = 0}) =>
      0.08 * scale + icon + pane;

  /// How far the pane goes up along its own plane. [icon] and [pane] are the
  /// middles of the two along that direction.
  static double lift({
    required double icon,
    required double iconHeight,
    required double pane,
    required double paneHeight,
    required double gap,
  }) => icon + iconHeight / 2 + gap - (pane - paneHeight / 2);
}
