import 'dart:math' as math;

import '../math/matrix4.dart';
import '../math/spring.dart';
import '../math/vector3.dart';
import 'eye.dart';

/// What the walker is asked to do, forwards and to the left from -1 to 1.
final class WalkInput {
  const WalkInput({
    this.forward = 0,
    this.left = 0,
    this.jump = false,
    this.sneak = false,
    this.sprint = false,
  });

  static const WalkInput none = WalkInput();

  final double forward;
  final double left;
  final bool jump;
  final bool sneak;
  final bool sprint;

  bool get idle => forward == 0 && left == 0 && !jump;
}

/// Walks in first person with the numbers of the client.
final class WalkRig implements CameraRig {
  WalkRig({
    required Vector3 feet,
    required this.solids,
    double yaw = 0,
    double pitch = 0,
    this.fieldOfView = 70,
    this.calm = false,
    this.bobs = true,
  }) : _feet = feet,
       _last = feet,
       _yaw = Spring(yaw),
       _pitch = Spring(pitch);

  /// The boxes that touch an area.
  final Iterable<Bounds3> Function(Bounds3 area) solids;

  final double fieldOfView;

  /// No gliding and no bobbing.
  bool calm;

  /// The view swings with the steps, as with the default options.
  bool bobs;

  WalkInput _input = WalkInput.none;
  bool _jumps = false;
  Vector3? _wanted;
  double _stop = 0, _nearest = 0;
  int _stuck = 0;

  WalkInput get input => _input;

  /// Asking for a step ends a walk to a point.
  set input(WalkInput value) {
    _input = value;
    // A press may be shorter than a tick.
    if (value.jump) _jumps = true;
    if (!value.idle) _wanted = null;
  }

  /// Where [walkTo] is on its way to.
  Vector3? get wanted => _wanted;

  /// Looks at [point] and walks there, up to [stop] blocks before it. It jumps
  /// over what is a block high and gives up where there is no way.
  void walkTo(Vector3 point, {double stop = 2.5}) {
    _wanted = point;
    _stop = stop;
    _nearest = double.infinity;
    _stuck = 0;
    final Eye look = Eye.towards(_feet + Vector3(0, _height, 0), point);
    final double turn = (look.yaw - _yaw.goal + 540) % 360 - 180;
    turnBy(turn, clampDouble(look.pitch, -30, 30) - _pitch.goal);
  }

  static const double _tick = 1 / 20;
  static const double _half = 0.3, _stepUp = 0.6;
  static const double _standing = 1.62, _sneaking = 1.27;

  Vector3 _feet;
  Vector3 _last;
  Vector3 _speed = Vector3.zero;
  final Spring _yaw;
  final Spring _pitch;
  double _over = 0;
  bool _grounded = false;
  double _height = _standing, _lastHeight = _standing;
  double _walked = 0, _lastWalked = 0;
  double _swing = 0, _lastSwing = 0;

  Vector3 get feet => _feet;
  bool get grounded => _grounded;
  bool get sneaks => input.sneak;

  void turnBy(double yaw, double pitch) {
    _yaw.goal += yaw;
    _pitch.goal = clampDouble(_pitch.goal + pitch, -90, 90);
  }

  void stand(Vector3 feet, {double? yaw, double? pitch}) {
    _wanted = null;
    _feet = _last = feet;
    _speed = Vector3.zero;
    if (yaw != null) _yaw.jump(yaw);
    if (pitch != null) _pitch.jump(pitch);
  }

  @override
  bool get rests =>
      input.idle &&
      _wanted == null &&
      _grounded &&
      _yaw.rests(0.01) &&
      _pitch.rests(0.01) &&
      _speed.x.abs() < 1e-3 &&
      _speed.z.abs() < 1e-3 &&
      (_height - _wantedHeight).abs() < 1e-3 &&
      _swing < 1e-3 &&
      _feet.distanceTo(_last) < 1e-3;

  double get _wantedHeight => input.sneak ? _sneaking : _standing;

  @override
  Eye get eye {
    final double t = _over / _tick;
    final Vector3 at = _last.lerp(_feet, t);
    final double height = lerpDouble(_lastHeight, _height, t);
    final Eye level = Eye(
      at + Vector3(0, height, 0),
      yaw: _yaw.value,
      pitch: _pitch.value,
      fieldOfView: fieldOfView,
    );
    final double swing = lerpDouble(_lastSwing, _swing, t);
    if (!bobs || calm || swing < 1e-4) return level;
    final double step = -lerpDouble(_lastWalked, _walked, t) * math.pi;
    final double side = math.sin(step) * swing * 0.5;
    final double lift = -(math.cos(step) * swing).abs();
    return Eye(
      level.place - level.right * side - level.up * lift,
      yaw: level.yaw,
      pitch: level.pitch + (math.cos(step - 0.2) * swing).abs() * 5,
      roll: math.sin(step) * swing * 3,
      fieldOfView: fieldOfView,
    );
  }

  @override
  void advance(double seconds) {
    if (calm) {
      _yaw.jump(_yaw.goal);
      _pitch.jump(_pitch.goal);
    } else {
      _yaw.advance(seconds, 0.01);
      _pitch.advance(seconds, 0.01);
    }
    // After a pause of the page it goes on from where it stood.
    _over += math.min(seconds, 0.25);
    while (_over >= _tick) {
      _over -= _tick;
      _step();
    }
  }

  void _step() {
    _last = _feet;
    _lastHeight = _height;
    _lastWalked = _walked;
    _lastSwing = _swing;
    _height += (_wantedHeight - _height) * 0.5;
    final double? heading = _headingToWanted();
    if ((input.jump || _jumps) && _grounded) {
      _speed = Vector3(_speed.x, 0.42, _speed.z);
      if (input.sprint) _speed += _towards(1, 0) * 0.2;
    }
    _jumps = false;
    double ahead = input.forward * 0.98, left = input.left * 0.98;
    if (heading != null) ahead = 0.98;
    if (input.sneak) {
      ahead *= 0.3;
      left *= 0.3;
    }
    final double length = math.sqrt(ahead * ahead + left * left);
    if (length > 1) {
      ahead /= length;
      left /= length;
    }
    final double gain = input.sprint && input.forward > 0 ? 1.3 : 1;
    _speed +=
        _towards(ahead, left, heading) * ((_grounded ? 0.1 : 0.02) * gain);
    final bool wasGrounded = _grounded;
    final Vector3 moved = _move(_speed);
    _grounded = _speed.y < 0 && moved.y > _speed.y + 1e-9;
    _feet += moved;
    if (moved.x != _speed.x) _speed = Vector3(0, _speed.y, _speed.z);
    if (moved.z != _speed.z) _speed = Vector3(_speed.x, _speed.y, 0);
    if (moved.y != _speed.y) _speed = Vector3(_speed.x, 0, _speed.z);
    final double drag = wasGrounded ? 0.6 * 0.91 : 0.91;
    _speed = Vector3(
      _tiny(_speed.x * drag),
      (_speed.y - 0.08) * 0.98,
      _tiny(_speed.z * drag),
    );
    final double run = math.sqrt(moved.x * moved.x + moved.z * moved.z);
    _walked += run * 0.6;
    _swing += ((_grounded ? math.min(0.1, run) : 0) - _swing) * 0.4;
  }

  static double _tiny(double value) => value.abs() < 0.003 ? 0 : value;

  /// Null when there is nowhere to go or it has arrived.
  double? _headingToWanted() {
    final Vector3? point = _wanted;
    if (point == null) return null;
    final double x = point.x - _feet.x, z = point.z - _feet.z;
    final double away = math.sqrt(x * x + z * z);
    if (away < _nearest - 0.02) {
      _nearest = away;
      _stuck = 0;
    } else {
      _stuck++;
    }
    if (_stuck == 4) _jumps = true;
    if (away <= _stop || _stuck > 20) {
      _wanted = null;
      return null;
    }
    return math.atan2(-x, z) / degree;
  }

  Vector3 _towards(double ahead, double left, [double? heading]) {
    final double yaw = (heading ?? _yaw.goal) * degree;
    final double s = math.sin(yaw), c = math.cos(yaw);
    return Vector3(left * c - ahead * s, 0, ahead * c + left * s);
  }

  Bounds3 _body(Vector3 at) => Bounds3(
    Vector3(at.x - _half, at.y, at.z - _half),
    Vector3(at.x + _half, at.y + (input.sneak ? 1.5 : 1.8), at.z + _half),
  );

  Vector3 _move(Vector3 by) {
    final Bounds3 body = _body(_feet);
    final Vector3 straight = _slide(body, by);
    final bool blocked = straight.x != by.x || straight.z != by.z;
    if (!blocked || !_grounded) return straight;
    final Vector3 up = _slide(body, const Vector3(0, _stepUp, 0));
    final Vector3 across = _slide(_shifted(body, up), Vector3(by.x, 0, by.z));
    final Vector3 down = _slide(
      _shifted(body, up + across),
      Vector3(0, -up.y, 0),
    );
    double square(Vector3 v) => v.x * v.x + v.z * v.z;
    return square(across) > square(straight) + 1e-9
        ? up + across + down
        : straight;
  }

  static Bounds3 _shifted(Bounds3 box, Vector3 by) =>
      Bounds3(box.min + by, box.max + by);

  Vector3 _slide(Bounds3 body, Vector3 by) {
    final Bounds3 area = body.union(_shifted(body, by));
    final List<Bounds3> walls = solids(area).toList();
    final double y = _along(body, walls, by.y, 1);
    Bounds3 at = _shifted(body, Vector3(0, y, 0));
    double x = 0, z = 0;
    void goX() {
      x = _along(at, walls, by.x, 0);
      at = _shifted(at, Vector3(x, 0, 0));
    }

    if (by.x.abs() >= by.z.abs()) goX();
    z = _along(at, walls, by.z, 2);
    at = _shifted(at, Vector3(0, 0, z));
    if (by.x.abs() < by.z.abs()) goX();
    return Vector3(x, y, z);
  }

  /// How far [body] gets along one axis before it touches a wall.
  static double _along(Bounds3 body, List<Bounds3> walls, double by, int axis) {
    if (by == 0) return 0;
    double low(Bounds3 box, int a) => switch (a) {
      0 => box.min.x,
      1 => box.min.y,
      _ => box.min.z,
    };
    double high(Bounds3 box, int a) => switch (a) {
      0 => box.max.x,
      1 => box.max.y,
      _ => box.max.z,
    };
    const double slack = 1e-7;
    double left = by;
    for (final Bounds3 wall in walls) {
      bool beside = false;
      for (int a = 0; a < 3; a++) {
        if (a == axis) continue;
        if (high(body, a) <= low(wall, a) + slack ||
            low(body, a) >= high(wall, a) - slack) {
          beside = true;
        }
      }
      if (beside) continue;
      if (by > 0 && low(wall, axis) >= high(body, axis) - slack) {
        left = math.min(left, low(wall, axis) - high(body, axis));
      } else if (by < 0 && high(wall, axis) <= low(body, axis) + slack) {
        left = math.max(left, high(wall, axis) - low(body, axis));
      }
    }
    return by > 0 ? math.max(0, left) : math.min(0, left);
  }
}
