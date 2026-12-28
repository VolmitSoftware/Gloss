import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../mc/scene/mc_math.dart';
import '../world/card_pose.dart';

/// The places of the pixels of a card that hangs before the eyes.
final class CardPlace {
  const CardPlace(this.pose, this.scale);

  final CardPose pose;

  /// What the server scaled it to. It may lag a little behind the pose.
  final double scale;

  /// Blocks of one pixel in the rearmost layer.
  double get pixel => scale * CardPose.pixel;

  /// A layer farther in front is nearer to the eyes, and as much smaller.
  double shrink(num layer) => CardPose.nearer(layer.toDouble());

  /// The scale of a text in [layer]: a pixel of its font is one of the card.
  double text(num layer) => pixel / fontPixel * shrink(layer);

  Vector3 get eye => _vector(pose.eye);
  Vector3 get anchor => _vector(pose.anchor);
  Vector3 get right => _vector(pose.right);
  Vector3 get up => _vector(pose.up);

  /// From the eyes to the card.
  Vector3 get away => anchor - eye;

  Vector3 at(num x, num y, num layer) =>
      eye + (away + right * (x * pixel) + up * (y * pixel)) * shrink(layer);

  /// The pixel of [layer] that [ray] goes through, null for a ray that runs
  /// beside it or away from it.
  (double, double)? pixelAt(Ray3 ray, num layer) {
    final double part = shrink(layer);
    final Vector3 middle = eye + away * part;
    final double down = ray.direction.dot(away);
    if (down.abs() < 1e-9) return null;
    final double far = (middle - ray.origin).dot(away) / down;
    if (far <= 0) return null;
    final Vector3 hit = ray.origin + ray.direction * far - middle;
    final double size = pixel * part;
    return (hit.dot(right) / size, hit.dot(up) / size);
  }

  /// The turn of the displays, which face the eyes.
  double get yaw => pose.yaw - 180;
  double get pitch => -pose.pitch;

  static Vector3 _vector(McVec3 v) => Vector3(v.x, v.y, v.z);
}

/// Carries a card after the eyes as `ContainerPreview` and the client do: the
/// server places it once in a tick, and the client glides there until the next.
///
/// ```dart
/// final CardPlace place = trail.follow(eye, middle, documentScale: .65,
///     ticks: playback.ticks, plays: playback.playing);
/// ```
final class CardTrail {
  _Look? _from;
  CardPose? _sent;
  double _scale = 1;
  int _tick = 0;
  double _since = 0, _seen = 0;

  /// The scale changes only by more than this part of it.
  static const double _scaleStep = .02;

  /// Whether the client has not reached the last place yet.
  bool glides(double ticks) => _from != null && ticks - _since < 1;

  /// Hangs it anew before the eyes the next time.
  void forget() => _sent = null;

  CardPlace follow(
    Eye eye,
    Vector3 target, {
    required double documentScale,
    required double ticks,
    required bool plays,
  }) {
    CardPose poseOf(_Look look) => CardPose(
      look.place,
      yaw: look.yaw,
      pitch: look.pitch,
      target: McVec3(target.x, target.y, target.z),
      documentScale: documentScale,
    );
    final CardPose now = poseOf(_Look.of(eye));
    final int tick = ticks.floor();
    final CardPose? sent = _sent;
    if (sent == null || ticks < _seen) {
      _hang(now, tick);
    } else if (!plays || tick != _tick) {
      _tick = tick;
      final double step = (now.scale - _scale).abs();
      if (step > _scale * _scaleStep) _scale = now.scale;
      if (now.movedFrom(sent)) {
        _from = _between(plays ? ticks : tick.toDouble());
        _since = tick.toDouble();
        _sent = now;
      }
      if (!plays) _from = null;
    }
    _seen = ticks;
    return CardPlace(poseOf(_between(ticks)), _scale);
  }

  void _hang(CardPose pose, int tick) {
    _sent = pose;
    _scale = pose.scale;
    _from = null;
    _tick = tick;
    _since = tick.toDouble();
  }

  /// What the client shows at [ticks].
  _Look _between(double ticks) {
    final _Look to = _Look(_sent!.eye, _sent!.yaw, _sent!.pitch);
    final _Look? from = _from;
    final double part = (ticks - _since).clamp(0, 1).toDouble();
    return from == null || part >= 1 ? to : from.towards(to, part);
  }
}

final class _Look {
  const _Look(this.place, this.yaw, this.pitch);

  _Look.of(Eye eye)
    : this(McVec3(eye.place.x, eye.place.y, eye.place.z), eye.yaw, eye.pitch);

  final McVec3 place;
  final double yaw, pitch;

  _Look towards(_Look to, double part) {
    final double turn = (to.yaw - yaw + 540) % 360 - 180;
    return _Look(
      place + (to.place - place) * part,
      yaw + turn * part,
      pitch + (to.pitch - pitch) * math.min(1, part),
    );
  }
}
