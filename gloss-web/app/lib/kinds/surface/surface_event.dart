import '../../logic/scoreboard_selection.dart';
import '../../logic/gloss_show.dart';
import '../../logic/surface_line.dart';
import '../../logic/surface_run.dart';
import '../../logic/surface_selection.dart';
import '../../model/gloss_doc.dart';
import '../../model/gloss_surface.dart';
import '../../model/json_codec.dart' show HuiFormatException;
import '../../session/editor_session.dart';
import '../../stage/hud/stage_event.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart';
import '../scoreboard/game_text.dart';

/// What the surface [id] of the workspace shows when an action sends it
/// (`SurfaceDriver.submit`). Null without one, or while its show condition is
/// false.
StageEvent? surfaceEvent(String id, EditorStore store, EditorSession session) {
  final GlossSurfaceDoc? doc = _named(id, store);
  if (doc == null) return null;
  final GlossConditionContext person = session.sample.condition(
    more: GameText.knownOf(session, store),
  );
  if (!glossShowMatches(
    doc.extras['show'],
    scope: person,
    nowMs: session.playback.ms,
  )) {
    return null;
  }
  final String kind = doc.resolvedSurface;
  final GlossSurfacePresentation shown = glossSurfaceEffective(
    kind,
    glossResolveSurfacePresentation(doc, context: person),
  );
  final int ticks = SurfaceRun.showTicks(kind, shown);
  final int priority = surfacePriorities[shown.priority] ?? 40;
  return switch (kind) {
    glossSurfaceKindTitle => TitleEvent(
      shown.title ?? '',
      subtitle: shown.subtitle,
      fadeIn: shown.fadeInTicks ?? glossSurfaceDefaultFadeInTicks,
      stay: shown.stayTicks ?? glossSurfaceDefaultStayTicks,
      fadeOut: shown.fadeOutTicks ?? glossSurfaceDefaultFadeOutTicks,
      priority: priority,
    ),
    glossSurfaceKindBossbar => BossBarEvent(
      'surface:$id',
      shown.title ?? '',
      progress: glossSurfaceProgressValue(shown.progress, context: person),
      color: shown.color ?? 'white',
      notches: glossSurfaceStyleSegments(shown.style),
      ticks: ticks,
      priority: priority,
      flags: shown.flags ?? const <String>[],
    ),
    _ => ActionBarEvent(
      shown.text ?? '',
      ticks: ticks,
      slots: shown.slots ?? const <String>['center'],
      priority: priority,
      purpose: 'surface:$id',
    ),
  };
}

GlossSurfaceDoc? _named(String id, EditorStore store) {
  for (final WorkspaceDoc doc in store.workspace.docs) {
    if (doc.kind != WorkspaceDocKind.surface || doc.runtimeId != id) continue;
    final GlossDoc? open = store.glossDoc;
    if (doc.id == store.workspace.activeId && open is GlossSurfaceDoc) {
      return open;
    }
    try {
      return decodeGlossSurfaceDoc(doc.json);
    } on FormatException {
      return null;
    } on HuiFormatException {
      return null;
    }
  }
  return null;
}
