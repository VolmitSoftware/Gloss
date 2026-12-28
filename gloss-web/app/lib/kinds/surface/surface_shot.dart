import '../../logic/surface_line.dart';
import '../../logic/surface_selection.dart';
import '../../model/gloss_surface.dart';
import '../../stage/hud/hud_text.dart';
import '../../stage/hud/parts/boss_bars.dart';
import '../../stage/hud/parts/messages.dart';
import '../scoreboard/game_text.dart';

/// What [doc] shows to the person of [text], with the values of its look.
GlossSurfacePresentation surfaceShown(GlossSurfaceDoc doc, GameText text) =>
    glossSurfaceEffective(
      doc.resolvedSurface,
      glossResolveSurfacePresentation(doc, context: text.person),
    );

HudTitle titleText(
  GlossSurfacePresentation shown,
  GameText text, {
  Object? id,
}) => HudTitle(
  HudLine.of(text.line(shown.title ?? '')),
  subtitle: (shown.subtitle ?? '').isEmpty
      ? null
      : HudLine.of(text.line(shown.subtitle!)),
  id: id,
);

HudTitle? titleAt(HudTitle whole, GlossSurfacePresentation shown, double age) {
  final double alpha = HudTitle.alphaFor(
    age,
    shown.fadeInTicks ?? 0,
    shown.stayTicks ?? 0,
    shown.fadeOutTicks ?? 0,
  );
  return alpha <= 0
      ? null
      : HudTitle(
          whole.title,
          subtitle: whole.subtitle,
          alpha: alpha,
          id: whole.id,
        );
}

/// The text over the hotbar, for `LiveHud.composeActionBar`.
SurfaceSegment<HudLine> actionBarOf(
  GlossSurfacePresentation shown,
  GameText text, {
  Object? id,
}) {
  final HudLine line = HudLine.of(text.line(shown.text ?? ''));
  return SurfaceSegment<HudLine>(
    id == null ? line : line.tagged(id),
    letters: line.plain.length,
    slots: shown.slots ?? const <String>['center'],
    priority: surfacePriorities[shown.priority] ?? 40,
    owner: '${id ?? ''}',
  );
}

/// The boss bar with its own progress, or at [progress] on the way to [goal].
HudBossBar bossBarOf(
  GlossSurfacePresentation shown,
  GameText text, {
  Object? id,
  double? progress,
  double? goal,
}) {
  if ((shown.progress ?? '').contains('time.')) text.moves = true;
  return HudBossBar(
    HudLine.of(text.line(shown.title ?? '')),
    progress ?? glossSurfaceProgressValue(shown.progress, context: text.person),
    goal: goal,
    color: shown.color ?? 'white',
    notches: glossSurfaceStyleSegments(shown.style),
    priority: surfacePriorities[shown.priority] ?? 40,
    flags: shown.flags ?? const <String>[],
    id: id,
  );
}
