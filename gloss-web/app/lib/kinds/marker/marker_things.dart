import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../logic/gloss_show.dart';
import '../../logic/gloss_text.dart';
import '../../logic/scoreboard_selection.dart';
import '../../logic/world/edge_arrow.dart';
import '../../logic/world/marker_scale.dart';
import '../../logic/world/trail.dart';
import '../../logic/world/waypoints.dart';
import '../../mc/assets/mc_ids.dart';
import '../../mc/scene/mc_math.dart' show McVec3;
import '../../model/gloss_hologram_box.dart';
import '../../model/model.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_icon.dart';
import '../../stage/world_meadow.dart';
import '../../stage/world_text.dart';
import '../scoreboard/game_text.dart';
import 'marker_spec.dart';

/// A marker for the person of the sample.
final class MarkerPicture {
  MarkerPicture(this.doc, this.now, {this.key = 'marker', Vector3? anchor})
    : anchor = anchor ?? stand;

  /// Between the ground and the eyes, so that the label is what one looks at.
  static final Vector3 stand = MeadowPlace.spawn + const Vector3(0, 1.4, 0);

  final GlossMarkerDoc doc;
  final StageSituation now;
  final String key;
  final Vector3 anchor;

  late final Map<String, Object> _own = MarkerSpec.valuesOf(
    now.part,
    doc,
    distance: now.distance,
  );
  late final GlossConditionContext viewer = now.viewer.condition(more: _own);

  late final double scale = markerScale(
    doc.distanceScale,
    GlossShowScope(scope: viewer, nowMs: now.ms),
  );

  late final HuiIcon? icon = () {
    try {
      return HuiIcon.fromJsonOrNull(doc.extras['icon']);
    } on HuiFormatException {
      return null;
    }
  }();

  bool get _full => now.tier == DistanceTier.full;

  late final GlossLineRender _line = now.text.line(
    doc.label,
    samples: now.text.samplesWith(_own),
  );

  /// What the label says, without its colours.
  String get words => plainGlossLine(_line);

  late final List<List<TextRun>> _label = rowsOf(
    // The server sends it with `&` colours only.
    glossDisplayLines(_line),
  );

  /// Whether the viewer is as near as the marker allows, and not nearer.
  bool get isInRange =>
      now.distance >= doc.hideWithin &&
      now.distance <= doc.maxDistance &&
      now.tier != DistanceTier.culled;

  late final List<StageThing> things = !isInRange
      ? const <StageThing>[]
      : <StageThing>[
          if (doc.label.trim().isNotEmpty)
            ...textDisplay(
              '$key/label',
              place: anchor,
              rows: _label,
              style: doc.style,
              box: doc.box,
              pose: poseOf(scale),
            ),
          if (icon case final HuiIcon icon
              when now.tier != DistanceTier.minimal)
            ...iconThings(
              '$key/icon',
              icon,
              place: anchor + Vector3(0, .75 * scale, 0),
              yaw: now.eye.yaw + 180,
              scale: scale,
              now: now,
              images: now.part.workspace.images,
            ),
          if (_full && doc.beam.enabled) ?_beam(),
          if (_full && doc.trail.enabled) _trail(),
          if (_full && doc.edge.enabled && now.asPlayer) ?_arrow(),
        ];

  /// A block may have its state behind the name, as in `oak_log[axis=x]`.
  static String blockOf(GlossMarkerBeam beam) =>
      mcBlockId(beam.material.split('[').first);

  double get beamWidth => doc.beam.width.clamp(.02, 8);
  double get beamHeight => doc.beam.height.clamp(1, 384);

  /// Its middle is on the marker, so half of it goes into the ground.
  Figure? _beam() {
    final List<FigurePart> cube = now.models.block(blockOf(doc.beam));
    if (cube.isEmpty) return null;
    return now.memory.keep(
      '$key/beam',
      (cube, beamWidth, beamHeight, doc.beam.glowColor, anchor.y),
      () => Figure(
        '$key/beam',
        place: Matrix4.translation(anchor),
        parts: placedParts(
          cube,
          Matrix4.scale(beamWidth, beamHeight, beamWidth),
        ),
        glow: switch (argbOf(doc.beam.glowColor)) {
          null => null,
          final int argb => argb & 0xFFFFFF,
        },
        range: clientViewRange,
        pressable: false,
      ),
    );
  }

  StageThing? _arrow() {
    final String written = doc.edge.arrow;
    if (written.trim().isEmpty) return null;
    final Eye eye = now.eye;
    final Vector3 way = anchor - eye.place;
    final EdgeArrow arrow = EdgeArrow(
      eye.yaw,
      eye.pitch,
      McVec3(way.x, way.y, way.z),
      doc.edge.margin,
    );
    if (arrow.inside) return null;
    final McVec3 offset = arrow.offset(eye.yaw, eye.pitch);
    return textDisplay(
      '$key/edge',
      place: eye.place + Vector3(offset.x, offset.y, offset.z),
      rows: rowsOf(<GlossLineRender>[now.text.line(written)]),
      style: defaultHologramDisplayStyle(),
      pose: poseOf(
        1,
        turnZ: switch (arrow.side) {
          EdgeSide.right => 0,
          EdgeSide.up => 90,
          EdgeSide.left => 180,
          EdgeSide.down => 270,
        },
      ),
      pressable: false,
    ).last;
  }

  /// The eyes of the viewer.
  Vector3 get trailStart => now.asPlayer
      ? now.eye.place
      : now.stands ?? anchor + Vector3(0, .22, now.distance);

  /// From the eyes of the viewer to the marker, once for every two blocks he
  /// walks. In a view from outside he sets off again and again.
  StageThing _trail() {
    final GlossMarkerTrail trail = doc.trail;
    final bool walks = now.asPlayer || now.stands != null;
    final _Walk walk = now.memory.keep('$key/trail', (
      trail.particle,
      trail.color,
      trail.spacing,
      trail.maxPoints,
      anchor.x,
      anchor.y,
      anchor.z,
      walks,
      walks ? now.seed : now.distance,
    ), () => _Walk('$key/trail', trail, anchor));
    walk.at(trailStart, now.tick, walks: walks);
    return walk.source;
  }

  /// The middle of the label and the icon.
  Vector3 get middle =>
      anchor + Vector3(0, icon == null ? .15 * scale : .6 * scale, 0);

  /// What of it a locator bar shows: the direction to the middle of its block.
  SeenWaypoint seenFrom(McVec3 eye) => SeenWaypoint(
    key,
    McVec3(
      anchor.x.floorToDouble() + .5,
      anchor.y.floorToDouble() + .5,
      anchor.z.floorToDouble() + .5,
    ),
    eye: eye,
    color: switch (argbOf(doc.color)) {
      null => 0xFFFFFF,
      final int argb => argb & 0xFFFFFF,
    },
  );

  /// The label, the icon and the lower blocks of the beam.
  Bounds3 get bounds {
    final (:double width, :double height) = sizeOfRows(
      _label,
      now.models.font,
      doc.style,
      scale: scale,
    );
    final double top = icon == null ? height : math.max(height, 1.2 * scale);
    final double half = math.max(
      .25,
      math.max(width / 2, icon == null ? 0 : .45 * scale),
    );
    final Bounds3 marker = Bounds3(
      anchor + Vector3(-half, -.1, -.1),
      anchor + Vector3(half, math.max(.25, top), .1),
    );
    if (!doc.beam.enabled) return marker;
    return marker.union(
      Bounds3(
        Vector3(anchor.x - beamWidth / 2, 0, anchor.z - beamWidth / 2),
        Vector3(
          anchor.x + beamWidth / 2,
          math.min(6, anchor.y + beamHeight / 2),
          anchor.z + beamWidth / 2,
        ),
      ),
    );
  }
}

/// The trail of somebody who walks: where it was sampled, by the tick.
final class _Walk {
  _Walk(String key, this.trail, this.anchor) {
    source = ParticleSource(
      key,
      type: trail.particle,
      look: ParticleLook(
        colour: switch (argbOf(trail.color)) {
          null => null,
          final int argb => argb & 0xFFFFFF,
        },
      ),
      births: _births,
    );
  }

  final GlossMarkerTrail trail;
  final Vector3 anchor;
  late final ParticleSource source;
  final Map<int, List<ParticleBirth>> _walked = <int, List<ParticleBirth>>{};
  McVec3? _last;
  List<ParticleBirth>? _standing;

  /// The time in which the first points have gone out.
  static const int _again = 80;

  List<ParticleBirth> _births(int tick) =>
      _walked[tick] ??
      (tick % _again == 0 ? _standing : null) ??
      const <ParticleBirth>[];

  void at(Vector3 eye, double tick, {required bool walks}) {
    final McVec3 from = McVec3(eye.x, eye.y, eye.z);
    if (!walks) {
      _standing ??= _points(from);
      return;
    }
    if (!trailMoves(_last, from)) return;
    _last = from;
    _walked[tick.ceil() + 1] = _points(from);
  }

  List<ParticleBirth> _points(McVec3 from) => <ParticleBirth>[
    for (final McVec3 point in trailPoints(
      from,
      McVec3(anchor.x, anchor.y, anchor.z),
      trail.spacing,
      trail.maxPoints,
    ))
      ParticleBirth(Vector3(point.x, point.y, point.z)),
  ];
}
