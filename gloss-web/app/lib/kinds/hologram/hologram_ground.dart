import 'package:block_stage/block_stage.dart';

import '../../stage/world_meadow.dart';

/// Which place of the world the middle of the stage stands for.
///
/// It stays while the hologram moves a little, so that a drag moves the
/// hologram and not the meadow under it. Further away the meadow comes along.
final class HologramGround {
  HologramGround._(this.x, this.y, this.z);

  /// The ground is the first whole block that leaves one free under the
  /// lowest line.
  factory HologramGround.of(List<double> position, [HologramGround? before]) =>
      before != null && before._holds(position)
      ? before
      : HologramGround._(
          position[0],
          (position[1] - 1).floorToDouble(),
          position[2],
        );

  final double x, y, z;

  static const double _wide = 6, _high = 5;

  bool _holds(List<double> at) =>
      (at[0] - x).abs() <= _wide &&
      (at[2] - z).abs() <= _wide &&
      at[1] >= y &&
      at[1] - y <= _high;

  /// Where [position] is on the stage.
  Vector3 placeOf(List<double> position) =>
      MeadowPlace.spawn +
      Vector3(position[0] - x, position[1] - y, position[2] - z);

  List<double> positionOf(Vector3 place) {
    final Vector3 from = place - MeadowPlace.spawn;
    return <double>[from.x + x, from.y + y, from.z + z];
  }
}
