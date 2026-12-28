@TestOn('vm')
library;

import 'dart:math' as math;

import 'package:gloss_editor/logic/world/distance_tier.dart';
import 'package:gloss_editor/logic/world/edge_arrow.dart';
import 'package:gloss_editor/logic/world/marker_scale.dart';
import 'package:gloss_editor/logic/world/sky.dart';
import 'package:gloss_editor/logic/world/trail.dart';
import 'package:gloss_editor/logic/world/waypoints.dart';
import 'package:gloss_editor/logic/world_choice.dart';
import 'package:gloss_editor/mc/scene/mc_math.dart';
import 'package:gloss_editor/logic/world/config_defaults.dart';
import 'package:test/test.dart';

import 'cases.dart';

McVec3 _point(Object? value) {
  final List<double> parts = numbers(value);
  return McVec3(parts[0], parts[1], parts[2]);
}

void main() {
  vectors('server-settings', (VectorCase row) {
    Object? setting(String module, String name) => objectOf(row[module])[name];
    expect(
      ConfigDefaults.bossBars,
      setting('surfaces', 'maxBossBarsPerViewer'),
    );
    expect(ConfigDefaults.markers, setting('markers', 'maxPerViewer'));
    expect(ConfigDefaults.waypoints, setting('waypoints', 'maxPerViewer'));
    expect(
      ConfigDefaults.particlesPerTick,
      setting('particles', 'samplesPerViewerPerTick'),
    );
    expect(
      ConfigDefaults.particlePoints,
      setting('particles', 'maxCachedSamplesPerLayer'),
    );
    expect(ConfigDefaults.damageNumbers, setting('indicators', 'maxActive'));
  });

  vectors('marker-edge', (VectorCase row) {
    final double yaw = number(row['yaw']);
    final double pitch = number(row['pitch']);
    final EdgeArrow arrow = EdgeArrow(
      yaw,
      pitch,
      _point(row['toMarker']),
      number(row['margin']),
    );
    expect(arrow.inside, row['inside']);
    expect(arrow.x, near(row['x']));
    expect(arrow.y, near(row['y']));
    expect(arrow.side.name.toUpperCase(), row['bearing']);
    expect(arrow.offset(yaw, pitch).toList(), nearAll(row['offset']));
  });

  vectors('marker-choice', (VectorCase row) {
    expect(
      markersShown(
        rowsOf(row['markers']),
        most: whole(row['maxPerViewer']),
        id: (VectorCase marker) => marker['id']! as String,
        distance: (VectorCase marker) => number(marker['distance']),
        hideWithin: (VectorCase marker) => number(marker['hideWithin']),
        maxDistance: (VectorCase marker) => number(marker['maxDistance']),
      ).map((VectorCase marker) => marker['id']),
      row['shown'],
    );
  });

  vectors('marker-scale', (VectorCase row) {
    expect(
      markerScale(
        row['distanceScale'] as String?,
        scopeOf(<String, Object?>{'marker.distance': row['distance']}),
      ),
      near(row['scale']),
    );
  });

  vectors('marker-trail', (VectorCase row) {
    final List<McVec3> points = trailPoints(
      _point(row['from']),
      _point(row['to']),
      number(row['spacing']),
      whole(row['maxPoints']),
    );
    final List<Object?> wanted = row['points']! as List<Object?>;
    expect(points, hasLength(wanted.length));
    for (int i = 0; i < points.length; i++) {
      expect(points[i].toList(), nearAll(wanted[i]));
    }
  });

  vectors('marker-trail-walk', (VectorCase row) {
    expect(
      trailMoves(
        row['from'] == null ? null : _point(row['from']),
        _point(row['to']),
      ),
      row['again'],
    );
  });

  vectors('marker-beam', (VectorCase row) {
    final BeamPlace beam = BeamPlace(_point(row['from']), _point(row['to']));
    expect(beam.middle.toList(), nearAll(row['middle']));
    expect(<double>[.25, .25, beam.length], nearAll(row['scale']));
    final double flat = math.cos(beam.pitch);
    expect(<double>[
      flat * math.sin(beam.yaw),
      -math.sin(beam.pitch),
      flat * math.cos(beam.yaw),
    ], nearAll(row['ahead']));
    expect(<double>[
      math.cos(beam.yaw),
      0,
      -math.sin(beam.yaw),
    ], nearAll(row['side']));
  });

  vectors('waypoint-choice', (VectorCase row) {
    final McVec3 eye = _point(row['eye']);
    final List<Object?> places = row['places']! as List<Object?>;
    final List<SeenWaypoint> shown = nearest(
      <SeenWaypoint>[
        for (int i = 0; i < places.length; i++)
          SeenWaypoint(
            'w${places.length - i}',
            _point(places[i]),
            eye: eye,
            range: number(row['range']),
          ),
      ],
      whole(row['maxPerViewer']),
      distance: (SeenWaypoint waypoint) => (waypoint.place - eye).length,
      id: (SeenWaypoint waypoint) => waypoint.id,
    );
    // The plugin only sorts when there are too many.
    final Map<String, Object?> wanted = <String, Object?>{
      for (final Object? one in row['shown']! as List<Object?>)
        (one! as List<Object?>)[0]! as String: (one as List<Object?>)[1],
    };
    expect(<String>{
      for (final SeenWaypoint waypoint in shown) waypoint.id,
    }, wanted.keys.toSet());
    for (final SeenWaypoint waypoint in shown) {
      expect(
        waypoint.direction,
        wanted[waypoint.id] == null ? isNull : near(wanted[waypoint.id]),
      );
    }
  });

  vectors('waypoint-changes', (VectorCase row) {
    List<SeenWaypoint> known = <SeenWaypoint>[];
    for (final Object? step in row['steps']! as List<Object?>) {
      final List<Object?> parts = step! as List<Object?>;
      final List<double> walk = numbers(parts[0]);
      final McVec3 eye = McVec3(walk[0], 65.62, walk[1]);
      final (
        List<(WaypointChange, String)> changes,
        List<SeenWaypoint> now,
      ) = waypointChanges(known, <SeenWaypoint>[
        if (walk[0] >= 0)
          SeenWaypoint(
            'home',
            const McVec3(0, 64, 10),
            eye: eye,
            range: number(row['range']),
          ),
        SeenWaypoint('pet', McVec3(walk[0] * .5, 64, 0), eye: eye),
      ]);
      known = now;
      expect(
        <List<String>>[
          for (final (WaypointChange change, String id) in changes)
            <String>[change.name.toUpperCase(), id],
        ],
        parts[1],
        reason: 'at $walk',
      );
    }
  });

  vectors('waypoint-style', (VectorCase row) {
    expect(
      waypointStyleShown(
        row['style']! as String,
        fallback: row['fallback']! as String,
        packLoaded: row['loaded']! as bool,
      ),
      row['shown'],
    );
  });

  vectors('sky-fade', (VectorCase row) {
    expect(
      skyTimeAt(
        whole(row['from']),
        whole(row['to']),
        whole(row['fadeTicks']),
        whole(row['elapsedTicks']),
      ),
      row['time'],
    );
  });

  vectors('sky-owners', (VectorCase row) {
    final SkyClaims sky = SkyClaims();
    for (final Object? step in row['steps']! as List<Object?>) {
      final List<Object?> parts = step! as List<Object?>;
      final String purpose = parts[1]! as String;
      if (parts[0] == 'release') {
        sky.release(purpose);
        continue;
      }
      sky.push(
        SkyClaim(
          purpose,
          time: parts[2] as int?,
          weather: parts[3] as String?,
          fadeTicks: whole(parts[4]),
        ),
      );
    }
    final SkyClaim? shown = sky.shown;
    if (row['sky'] == null) {
      expect(shown, isNull);
      return;
    }
    final VectorCase wanted = objectOf(row['sky']);
    expect(shown!.purpose, wanted['purpose']);
    expect(shown.time, wanted['time']);
    expect(shown.weather, wanted['weather']);
    expect(shown.fadeTicks, wanted['fadeTicks']);
  });

  vectors('glow-choice', (VectorCase row) {
    final GlowClaim? shown = glowShown(<GlowClaim>[
      for (final VectorCase claim in rowsOf(row['claims']))
        GlowClaim(
          claim['purpose']! as String,
          priority: whole(claim['priority']),
          color: claim['color'] as String?,
          expiresAtMs: whole(claim['expiresAtMs']),
        ),
    ], whole(row['nowMs']));
    expect(shown?.purpose, row['shown']);
    expect(shown?.color, row['color']);
  });

  vectors('distance-tiers', (VectorCase row) {
    expect(
      DistanceTier.of(number(row['distance'])).name.toUpperCase(),
      row['tier'],
    );
  });
}
