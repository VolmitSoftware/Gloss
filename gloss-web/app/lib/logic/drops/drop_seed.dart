import '../java_long.dart';

typedef DropDraw = ({
  ({double x, double y, double z}) units,
  ({bool x, bool y, bool z}) negative,
});

/// Everything the plugin draws from the id of a dropped item.
final class DropSeed {
  const DropSeed(this.most, this.least);

  factory DropSeed.uuid(String uuid) {
    final String digits = uuid.replaceAll('-', '');
    return DropSeed(
      JavaLong.hex(digits.substring(0, 16)),
      JavaLong.hex(digits.substring(16)),
    );
  }

  /// The id of an item that exists only on a stage.
  factory DropSeed.named(String name) {
    final JavaLong most = _mix(JavaLong.of(javaStringHash(name)));
    return DropSeed(most, _mix(most));
  }

  final JavaLong most;
  final JavaLong least;

  /// `RealDropModel.spin`, for the bounce with this number.
  DropDraw spin(int bounce) {
    final JavaLong x = _mix(most ^ least ^ JavaLong.of(bounce) * _bounceStep);
    final JavaLong y = _mix(x);
    final JavaLong z = _mix(y);
    return (
      units: (x: _unit(x), y: _unit(y), z: _unit(z)),
      negative: (x: x.lo.isOdd, y: y.lo.isOdd, z: z.lo.isOdd),
    );
  }

  /// `RealDropModel.landing`
  ({double yaw, double tiltX, double tiltZ}) get landing {
    final JavaLong yaw = _mix(most + least);
    final JavaLong tiltX = _mix(yaw);
    return (yaw: _unit(yaw), tiltX: _unit(tiltX), tiltZ: _unit(_mix(tiltX)));
  }

  /// What chance adds to a throw (`Player.drop`), each from -1 to 1. More
  /// throws are near the middle than near the ends.
  ({double up, double along}) get hand {
    final JavaLong up = _mix(most + _handStep);
    final JavaLong down = _mix(up);
    return (up: up.fraction - down.fraction, along: _unit(_mix(down)));
  }

  /// The side a cube comes to rest on.
  int get face => _mix(most ^ least).floorMod(6);

  /// `random` of a script.
  double get random => _mix(most ^ least).fraction;

  static const JavaLong _handStep = JavaLong(0, 1);
  static const JavaLong _bounceStep = JavaLong(0x9E3779B9, 0x7F4A7C15);

  static JavaLong _mix(JavaLong value) {
    JavaLong mixed =
        (value ^ (value >>> 30)) * const JavaLong(0xBF58476D, 0x1CE4E5B9);
    mixed = (mixed ^ (mixed >>> 27)) * const JavaLong(0x94D049BB, 0x133111EB);
    return mixed ^ (mixed >>> 31);
  }

  static double _unit(JavaLong value) => value.fraction * 2 - 1;
}
