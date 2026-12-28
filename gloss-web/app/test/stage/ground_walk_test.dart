import 'package:block_stage/block_stage.dart' show Vector3;
import 'package:gloss_editor/stage/ground_walk.dart';
import 'package:test/test.dart';

void main() {
  const GroundWalk still = GroundWalk(Vector3(1, 0, 1));

  test('he stands until he is sent', () {
    final GroundStep step = still.at(40);
    expect(step.feet, const Vector3(1, 0, 1));
    expect(step.walk, isNull);
  });

  test('he goes there as fast as a player, and looks that way', () {
    final GroundWalk walk = still.sent(10, const Vector3(1, 0, 5));
    expect(walk.at(9).feet, const Vector3(1, 0, 1));
    expect(walk.at(20).feet.z, closeTo(1 + 10 * GroundWalk.speed, 1e-9));
    expect(walk.at(20).yaw, closeTo(0, 1e-9));
    expect(walk.at(20).walk!.speed, greaterThan(.8));
    expect(walk.ends, closeTo(10 + 4 / GroundWalk.speed, 1e-9));
    expect(walk.at(200).feet, const Vector3(1, 0, 5));
    // The legs come to rest.
    expect(walk.at(200).walk!.speed, closeTo(0, 1e-6));
  });

  test('sent on the way he turns where he is', () {
    final GroundWalk walk = still
        .sent(0, const Vector3(1, 0, 5))
        .sent(10, const Vector3(-3, 0, 1 + 10 * GroundWalk.speed));
    expect(walk.at(10).feet.z, closeTo(1 + 10 * GroundWalk.speed, 1e-9));
    // West is a quarter turn from south.
    expect(walk.at(20).yaw, closeTo(90, 1e-9));
    expect(walk.at(5).feet.z, closeTo(1 + 5 * GroundWalk.speed, 1e-9));
  });
}
