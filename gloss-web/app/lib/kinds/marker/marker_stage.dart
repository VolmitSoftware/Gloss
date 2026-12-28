import 'package:arcane_ui/arcane_ui.dart';
import 'package:block_stage/block_stage.dart' show Eye, StageThing, Vector3;

import '../../l10n/hui_localizations.dart';
import '../../logic/number_value.dart';
import '../../logic/waypoint_dot.dart';
import '../../logic/world/waypoints.dart';
import '../../mc/scene/mc_math.dart' show McVec3;
import '../../model/model.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../services/catalogs.dart';
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/parts/hotbar.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_controller.dart';
import '../../stage/world_handles.dart';
import '../../stage/world_icon.dart';
import '../../stage/world_shot.dart';
import '../../stage/world_stage.dart';
import '../../state/editor_store.dart' show StoreOpenDocument;
import '../scoreboard/game_text.dart';
import 'marker_handles.dart';
import 'marker_things.dart';

/// A marker from the eyes of a player who is as far away as the sample says.
/// The arrow to it comes when he turns away.
class MarkerStage extends StatelessWidget {
  const MarkerStage(this.context, {super.key});

  final PropertyContext context;

  @override
  Widget build(BuildContext context) => WorldStage(
    part: this.context,
    label: huiText('Marker in game'),
    draw: _draw,
    home: _home,
    run: _run(),
    screen: _screen,
    followsEye: true,
    asPlayer: true,
    person: true,
  );

  GlossMarkerDoc? get _doc => context.workspace.store.markerDoc;

  /// Only a marker with a lifetime ends.
  StageRun? _run() {
    final int ticks = _doc?.lifetimeTicks ?? 0;
    return ticks <= 0 ? null : StageRun(ticks.toDouble(), of: ticks, best: 0);
  }

  WorldHome _home(StageSituation now) {
    final GlossMarkerDoc? doc = _doc;
    if (doc == null) return WorldHome.empty;
    final MarkerPicture picture = MarkerPicture(doc, now);
    return WorldHome(
      picture.bounds,
      // A little below it, so that the crosshair does not cover the label.
      look: picture.middle - Vector3(0, now.distance * .14, 0),
    );
  }

  WorldShot _draw(StageSituation now) {
    final GlossMarkerDoc? doc = _doc;
    if (doc == null) return WorldShot.unreadable();
    final MarkerPicture picture = MarkerPicture(doc, now);
    final HuiIcon? icon = picture.icon;
    if (_nothing(doc, picture) case final String nothing) {
      return WorldShot(nothing: nothing, moves: now.text.moves);
    }
    if (doc.lifetimeTicks > 0 && now.tick >= doc.lifetimeTicks) {
      return WorldShot(
        caption: huiText('Hidden by "{setting}".', <String, Object?>{
          'setting': huiText('Lifetime'),
        }),
        moves: true,
      );
    }
    final String label = '${picture.key}/label';
    final WorldHandles handles = markerHandles(picture);
    return WorldShot(
      things: <StageThing>[...picture.things, ...handles.things],
      grips: handles.grips,
      words: <String, String>{
        if (doc.label.trim().isNotEmpty) label: picture.words,
      },
      presses: <String, void Function(WorldPress press)>{
        if (!now.asPlayer)
          label: (WorldPress _) =>
              now.openRow(now.part.root.join(const JsonPath('label'))),
      },
      caption: WorldShot.line(<String?>[
        huiText('{blocks} blocks away', <String, Object?>{
          'blocks': formatNumber(now.distance.roundToDouble()),
        }),
        _range(doc, now),
        _missingBlock(doc.beam),
      ]),
      moves:
          now.text.moves ||
          icon != null && iconMoves(icon) ||
          doc.lifetimeTicks > 0,
    );
  }

  /// The locator bar has the marker as well, unless the marker itself is
  /// hidden.
  HudState _screen(StageSituation now) {
    final GlossMarkerDoc? doc = _doc;
    if (!now.asPlayer) return const HudState();
    if (doc == null || !doc.waypoint) {
      return HudState(hotbar: HudHotbar.of(now.viewer));
    }
    final MarkerPicture picture = MarkerPicture(doc, now);
    final Eye eye = now.eye;
    final McVec3 at = McVec3(eye.place.x, eye.place.y, eye.place.z);
    final SeenWaypoint seen = picture.seenFrom(at);
    final WaypointDot dot = WaypointDot.of(
      seen,
      eye: at,
      yaw: eye.yaw,
      pitch: eye.pitch,
      fieldOfView: eye.fieldOfView,
    );
    return HudState(
      hotbar: HudHotbar.of(
        now.viewer,
        dots: <HudDot>[
          if (picture.isInRange && _nothing(doc, picture) == null)
            HudDot(
              dot.angle,
              sprite: WaypointLook.plain.spriteAt(dot.distance),
              color: seen.color,
              pitch: dot.pitch,
            ),
        ],
      ),
    );
  }

  static String? _nothing(GlossMarkerDoc doc, MarkerPicture picture) {
    final GameText text = picture.now.text;
    if (!text.shows(doc.extras['show'], viewer: picture.viewer)) {
      return WorldShot.hidden;
    }
    final Object? audience = switch (doc.extras['audience']) {
      {'when': final Object? condition} => condition,
      _ => null,
    };
    return text.shows(audience, viewer: picture.viewer)
        ? null
        : huiText('The viewer condition does not match this sample.');
  }

  static String? _range(GlossMarkerDoc doc, StageSituation now) =>
      now.distance < doc.hideWithin
      ? huiText('Hidden within {blocks} blocks', <String, Object?>{
          'blocks': formatNumber(doc.hideWithin),
        })
      : now.gone(doc.maxDistance);

  /// The server leaves the beam out when no block has the name.
  String? _missingBlock(GlossMarkerBeam beam) {
    final HuiCatalogs catalogs = context.session.catalogs;
    if (!beam.enabled || !catalogs.loaded) return null;
    return catalogs.material(MarkerPicture.blockOf(beam)) != null
        ? null
        : huiText('No entry is called "{name}"', <String, Object?>{
            'name': beam.material,
          });
  }
}
