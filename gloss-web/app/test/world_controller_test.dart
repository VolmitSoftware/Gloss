/// What the controller of a world tells its listeners, what it keeps quiet
/// about, and where its camera stands.
library;

import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/stage/world_controller.dart';
import 'package:gloss_editor/stage/world_meadow.dart';
import 'package:test/test.dart';

Figure _figure(String key, [double x = 0]) => Figure(
  key,
  place: Matrix4.translation(Vector3(x, 0, 0)),
  parts: const <FigurePart>[],
);

(WorldController, int Function()) _heard() {
  final WorldController world = WorldController();
  int heard = 0;
  world.addListener(() => heard++);
  return (world, () => heard);
}

WorldHome _tall(double height, {Bounds3? beside, double? away}) => WorldHome(
  Bounds3(const Vector3(-.5, 0, -.5), Vector3(.5, height, .5)),
  beside: beside,
  away: away,
);

void main() {
  test('the same things a second time are no change', () {
    final (WorldController world, int Function() heard) = _heard();
    final Figure figure = _figure('one');
    world.show(<StageThing>[figure]);
    expect(heard(), 1);
    world.show(<StageThing>[figure]);
    expect(heard(), 1);
    world.show(<StageThing>[_figure('one', 1)]);
    expect(heard(), 2);
    world.show(<StageThing>[]);
    expect(heard(), 3);
    expect(world.stage['one'], isNull);
  });

  test('the block grid stays while the things go', () {
    final (WorldController world, int Function() heard) = _heard();
    world.grid = true;
    world.grid = true;
    expect(heard(), 1);
    world.show(<StageThing>[]);
    expect(world.grid, isTrue);
    world.grid = false;
    expect(world.stage.things, isEmpty);
  });

  test('the sky, the clock and WebGL tell of a change once', () {
    final (WorldController world, int Function() heard) = _heard();
    world.sky = const StageSky(dayTime: 18000);
    world.sky = const StageSky(dayTime: 18000);
    expect(heard(), 1);
    world.moves = true;
    world.moves = true;
    expect(heard(), 2);
    world.webGlAvailable = false;
    world.webGlAvailable = false;
    expect(heard(), 3);
  });

  group('the camera', () {
    WorldController open([Map<String, WorldView>? views]) =>
        WorldController(views: views)
          ..resize(900, 600)
          ..home = _tall(2);

    test('stands as far away as the subject needs', () {
      final WorldController world = open();
      final double near = world.orbit.goalDistance;
      world.home = _tall(4);
      expect(world.orbit.goalDistance, greaterThan(near * 1.5));
      expect(world.zoom, 1);
    });

    test('takes the figure beside it in while the subject stays large', () {
      final WorldController world = open()..home = _tall(2);
      final double alone = world.orbit.goalDistance;
      Bounds3 at(double x) => Bounds3(Vector3(x, 0, 0), Vector3(x + .6, 2, .6));
      world.home = _tall(2, beside: at(-2.5));
      expect(world.orbit.goalDistance, greaterThan(alone));
      world.home = _tall(2, beside: at(-40));
      expect(world.orbit.goalDistance, closeTo(alone, .001));
    });

    test('keeps what somebody turned until he asks for home', () {
      final WorldController world = open();
      final double yaw = world.orbit.goalYaw;
      world.turnBy(30, 0);
      world.home = _tall(4);
      expect(world.orbit.goalYaw, isNot(closeTo(yaw, 1)));
      world.resetCamera();
      expect(world.orbit.goalYaw, closeTo(yaw, .001));
    });

    test('goes near and far between its bounds', () {
      final WorldController world = open()..zoomBy(1000);
      expect(world.orbit.goalDistance, WorldController.closest);
      world.zoomBy(.00001);
      expect(world.orbit.goalDistance, closeTo(WorldController.furthest, .001));
      expect(world.zoom, lessThan(1));
    });

    test('a player stands as far away as he is asked to', () {
      final WorldController world = open()
        ..home = _tall(2, away: 40)
        ..asPlayer = true
        ..resetCamera();
      expect(world.walk.eye.place.z - MeadowPlace.spawn.z, 40);
    });
  });

  group('showDocument', () {
    WorldController open(Map<String, WorldView> views, String id) =>
        WorldController(views: views)
          ..resize(900, 600)
          ..home = _tall(2)
          ..showDocument(id);

    test('each document has a camera of its own', () {
      final WorldController world = open(<String, WorldView>{}, 'a')..zoomBy(2);
      final double near = world.orbit.goalDistance;
      world.showDocument('b');
      expect(world.orbit.goalDistance, isNot(closeTo(near, .01)));
      world.showDocument('a');
      expect(world.orbit.goalDistance, closeTo(near, .001));
    });

    test('a camera put back home is forgotten', () {
      final Map<String, WorldView> views = <String, WorldView>{};
      open(views, 'a')
        ..zoomBy(2)
        ..resetCamera()
        ..showDocument('b');
      expect(views, isEmpty);
    });

    test('cameras outlive the stage', () {
      final Map<String, WorldView> views = <String, WorldView>{};
      final WorldController first = open(views, 'a')..turnBy(25, 5);
      final double yaw = first.orbit.goalYaw;
      first.dispose();
      expect(open(views, 'a').orbit.goalYaw, closeTo(yaw, .001));
    });
  });
}
