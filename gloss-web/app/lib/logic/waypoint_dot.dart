import 'dart:math' as math;

import '../mc/scene/mc_math.dart';
import '../model/gloss_glyph.dart';
import 'world/waypoints.dart';

/// Which picture the locator bar of the client takes at a distance:
/// `WaypointStyle.java`.
final class WaypointLook {
  const WaypointLook(
    this.near,
    this.far,
    this.sprites, {
    this.images = const <String, String>{},
  });

  factory WaypointLook.of(GlossWaypointStyleAsset style) => WaypointLook(
    // The client reads whole numbers.
    style.nearDistance.truncateToDouble(),
    style.farDistance.truncateToDouble(),
    <String>[for (final GlossWaypointSprite sprite in style.sprites) sprite.id],
    images: <String, String>{
      for (final GlossWaypointSprite sprite in style.sprites)
        sprite.id: sprite.image,
    },
  );

  static const List<String> _dots = <String>[
    'default_0',
    'default_1',
    'default_2',
    'default_3',
  ];

  /// `minecraft:default` and `minecraft:bowtie`.
  static const WaypointLook plain = WaypointLook(128, 332, _dots);
  static const WaypointLook bowtie = WaypointLook(64, 332, <String>[
    'bowtie',
    ..._dots,
  ]);

  /// In blocks.
  final double near, far;
  final List<String> sprites;

  /// The images of the workspace behind [sprites], empty for those of the
  /// client.
  final Map<String, String> images;

  String? imageOf(String sprite) => images[sprite];

  String spriteAt(double distance) {
    if (distance < near) return sprites.first;
    if (distance >= far) return sprites.last;
    if (sprites.length < 3) return sprites.last;
    if (sprites.length == 3) return sprites[1];
    final double way = (distance - near) / (far - near);
    // `Mth.lerpInt` between the second and the one before the last.
    return sprites[1 + (way * (sprites.length - 2)).floor()];
  }
}

/// Where a waypoint is on the locator bar: `TrackedWaypoint.java` of the
/// client.
final class WaypointDot {
  const WaypointDot(this.angle, this.pitch, this.distance);

  factory WaypointDot.of(
    SeenWaypoint waypoint, {
    required McVec3 eye,
    required double yaw,
    required double pitch,
    double fieldOfView = 70,
  }) {
    if (waypoint.direction case final double direction) {
      return WaypointDot(
        _between(yaw, direction / _degree),
        _beyond(math.tan(pitch * _degree) / _half(fieldOfView)),
        double.infinity,
      );
    }
    final McVec3 way = waypoint.place - eye;
    return WaypointDot(
      _between(yaw, math.atan2(-way.x, way.z) / _degree),
      _height(way, yaw, pitch, fieldOfView),
      way.length,
    );
  }

  static const double _degree = math.pi / 180;

  /// From the middle of the view, from -180 to 180.
  final double angle;

  /// 1 for a target over the view, -1 for one under it.
  final int pitch;

  /// In blocks. Infinite while only the direction is known.
  final double distance;

  static double _between(double from, double to) =>
      (to - from + 180) % 360 - 180;

  static double _half(double fieldOfView) =>
      math.tan(fieldOfView / 2 * _degree);

  static int _beyond(double y) => y < -1
      ? -1
      : y > 1
      ? 1
      : 0;

  static int _height(McVec3 way, double yaw, double pitch, double fieldOfView) {
    final double turn = yaw * _degree, down = pitch * _degree;
    final double level = way.z * math.cos(turn) - way.x * math.sin(turn);
    final double ahead = level * math.cos(down) - way.y * math.sin(down);
    final double up = level * math.sin(down) + way.y * math.cos(down);
    if (ahead == 0) return up.sign.toInt();
    final double y = up / ahead / _half(fieldOfView);
    if (ahead > 0) return _beyond(y);
    final int turned = _beyond(-y);
    return turned != 0 ? turned : y.sign.toInt();
  }
}
