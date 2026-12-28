import 'dart:math' as math;

import '../../mc/scene/mc_math.dart';
import '../java_numbers.dart';

/// Where the card of a container hangs for one pair of eyes, a port of
/// `PreviewPose`. Coordinates and angles are those of the world.
final class CardPose {
  const CardPose._({
    required this.eye,
    required this.yaw,
    required this.pitch,
    required this.anchor,
    required this.right,
    required this.up,
    required this.scale,
  });

  /// For eyes at [eye] that look at [yaw] and [pitch], on a container with its
  /// middle at [target].
  factory CardPose(
    McVec3 eye, {
    required double yaw,
    required double pitch,
    required McVec3 target,
    double documentScale = 1,
    double viewerScale = 1,
  }) {
    final double turn = yaw * math.pi / 180, tilt = pitch * math.pi / 180;
    final McVec3 look = McVec3(
      -math.cos(tilt) * math.sin(turn),
      -math.sin(tilt),
      math.cos(tilt) * math.cos(turn),
    ).normalized;
    final McVec3 aside = look.cross(McVec3.up);
    final McVec3 right = aside.dot(aside) <= 1e-6
        ? McVec3(math.cos(turn), 0, math.sin(turn))
        : aside.normalized;
    final double surface = math.max(0, (target - eye).length - _halfBlock);
    final double away = math.max(
      _nearest,
      math.min(_comfortable, surface - _margin),
    );
    return CardPose._(
      eye: eye,
      yaw: yaw,
      pitch: pitch,
      anchor: eye + look * away,
      right: right,
      up: right.cross(look).normalized,
      scale:
          documentScale *
          javaFloat(viewerScale) *
          math.max(_smallest, math.min(1, away / _comfortable)),
    );
  }

  static const double _comfortable = 1.5;
  static const double _halfBlock = 0.5;
  static const double _margin = 0.12;
  static const double _nearest = 0.12;
  static const double _smallest = 0.08;

  /// Blocks of one layout pixel at a [scale] of 1.
  static const double pixel = 1 / 160;

  final McVec3 eye;
  final double yaw;
  final double pitch;
  final McVec3 anchor;
  final McVec3 right;
  final McVec3 up;
  final double scale;

  /// The place of a layout pixel. A deeper one is nearer to the eyes and
  /// covers what is behind it, at the same size.
  McVec3 at(double x, double y, [double depth = 0]) {
    final double unit = pixel * scale;
    final McVec3 flat = anchor + right * (x * unit) + up * (y * unit);
    return eye + (flat - eye) * nearer(depth);
  }

  static double nearer(double depth) => math.max(0.5, 1 - depth * 0.04);

  /// Whether the eyes went far enough from [placed] for the card to follow.
  bool movedFrom(CardPose placed) {
    final McVec3 way = eye - placed.eye;
    final double turned = (javaFloat(yaw) - javaFloat(placed.yaw))
        .remainder(360)
        .abs();
    return way.dot(way) >= _step * _step ||
        math.min(turned, 360 - turned) >= _turn ||
        (javaFloat(pitch) - javaFloat(placed.pitch)).abs() >= _turn;
  }

  static const double _step = 0.02;
  static const double _turn = 0.5;
}
