import 'package:block_stage/block_stage.dart';
import 'package:test/test.dart';

import 'volumes.dart';

void main() {
  group('eye', () {
    test('looks where yaw and pitch say', () {
      const Eye south = Eye(Vector3.zero);
      expect(south.forward, const Vector3(0, 0, 1));
      expect(south.right.distanceTo(const Vector3(-1, 0, 0)), lessThan(1e-9));
      const Eye down = Eye(Vector3.zero, pitch: 90);
      expect(down.forward.distanceTo(const Vector3(0, -1, 0)), lessThan(1e-9));
    });

    test('towards finds the same angles', () {
      const Vector3 from = Vector3(3, 5, -2), to = Vector3(-4, 1, 9);
      final Eye eye = Eye.towards(from, to);
      expect(eye.forward.distanceTo((to - from).normalized), lessThan(1e-9));
    });

    test('a ray through a place meets what is drawn there', () {
      final Stage stage = Stage();
      const Eye eye = Eye(
        Vector3(1, 2, -6),
        yaw: 12,
        pitch: 9,
        shiftX: 0.2,
        shiftY: -0.1,
      );
      final StageFrame frame = StageFrame.of(
        stage,
        eye: eye,
        time: 0,
        width: 800,
        height: 500,
      );
      const Vector3 place = Vector3(0.4, 1.1, 3);
      final ScreenPoint point = frame.locate(place)!;
      final Ray3 ray = eye.rayThrough(point.x, point.y, 800, 500);
      final double along = (place - ray.origin).dot(ray.direction);
      expect(ray.at(along).distanceTo(place), lessThan(1e-6));
    });
  });

  group('orbit', () {
    test('glides and then rests', () {
      final OrbitRig rig = OrbitRig()..turnBy(90, 0);
      expect(rig.rests, isFalse);
      rig.advance(1 / 60);
      expect(rig.eye.yaw, inExclusiveRange(180, 200));
      for (int i = 0; i < 60; i++) {
        rig.advance(1 / 60);
      }
      expect(rig.eye.yaw, 270);
      expect(rig.rests, isTrue);
    });

    test('arrives at once for people who want less motion', () {
      final OrbitRig rig = OrbitRig(calm: true)
        ..turnBy(90, 0)
        ..advance(1 / 60);
      expect(rig.eye.yaw, 270);
      expect(rig.rests, isTrue);
    });

    test('turns the shorter way round', () {
      final OrbitRig rig = OrbitRig(yaw: 170)..flyTo(yaw: -170);
      expect(rig.goalYaw, 190);
    });

    test('a subject lies whole in the free part of the canvas', () {
      const Bounds3 body = Bounds3(
        Vector3(-0.5, 0, -0.5),
        Vector3(0.5, 2.4, 0.5),
      );
      const FreeRoom room = FreeRoom(
        1000,
        600,
        left: 40,
        top: 80,
        right: 360,
        bottom: 140,
      );
      final OrbitRig rig = OrbitRig(calm: true, pitch: 12)
        ..frame(body, room)
        ..advance(0);
      final StageFrame frame = StageFrame.of(
        Stage(),
        eye: rig.eye,
        time: 0,
        width: 1000,
        height: 600,
      );
      double left = 1e9, right = -1e9, top = 1e9, bottom = -1e9;
      for (final Vector3 corner in body.corners) {
        final ScreenPoint point = frame.locate(corner)!;
        if (point.x < left) left = point.x;
        if (point.x > right) right = point.x;
        if (point.y < top) top = point.y;
        if (point.y > bottom) bottom = point.y;
      }
      expect(left, greaterThan(40));
      expect(right, lessThan(640));
      expect(top, greaterThan(80));
      expect(bottom, lessThan(460));
      expect((left + right) / 2, closeTo(340, 12));
      expect((top + bottom) / 2, closeTo(270, 25));
      expect(bottom - top, greaterThan(280));
    });

    test('a long thin body does not push the eye away', () {
      final List<Vector3> bones = <Vector3>[
        for (int i = 0; i <= 10; i++) Vector3(i * 1.0, i * 0.3, i * -1.0),
      ];
      final OrbitRig byPoints = OrbitRig(yaw: 225, pitch: 0)
        ..framePoints(bones, const FreeRoom(800, 600));
      final OrbitRig byBox = OrbitRig(yaw: 225, pitch: 0)
        ..frame(Bounds3.around(bones), const FreeRoom(800, 600));
      expect(byPoints.goalDistance, lessThan(byBox.goalDistance));
    });

    test('the eye stays over the ground', () {
      final OrbitRig rig = OrbitRig(
        target: const Vector3(0, 1.5, 0),
        pitch: -60,
        floor: 1.1,
      );
      expect(rig.eye.place.y, closeTo(1.1, 1e-9));
    });

    test('a flat view keeps the size whatever the depth', () {
      final OrbitRig rig = OrbitRig(calm: true, pitch: 0, flat: true)
        ..frame(
          const Bounds3(Vector3(-1, 0, -4), Vector3(1, 2, 4)),
          const FreeRoom(600, 600),
        )
        ..advance(0);
      final StageFrame frame = _frameOf(rig);
      double sizeAt(double z) =>
          frame.locate(Vector3(0, 0, z))!.y - frame.locate(Vector3(0, 2, z))!.y;
      expect(sizeAt(-4), closeTo(600 / 1.15, 0.01));
      expect(sizeAt(4), closeTo(600 / 1.15, 0.01));
      final ScreenPoint point = frame.locate(const Vector3(0.7, 1.2, 3))!;
      final Ray3 ray = rig.eye.rayThrough(point.x, point.y, 600, 600);
      final double along = (3 - ray.origin.z) / ray.direction.z;
      expect(
        ray.at(along).distanceTo(const Vector3(0.7, 1.2, 3)),
        lessThan(1e-6),
      );
    });

    test('sliding moves the picture with the pointer', () {
      final OrbitRig rig = OrbitRig(calm: true, yaw: 180, pitch: 0);
      final StageFrame before = _frameOf(rig);
      final ScreenPoint start = before.locate(rig.target)!;
      final Vector3 held = rig.target;
      rig
        ..slideBy(0.1, 0.05)
        ..advance(0);
      final ScreenPoint after = _frameOf(rig).locate(held)!;
      expect(after.x - start.x, closeTo(60, 0.01));
      expect(after.y - start.y, closeTo(30, 0.01));
    });
  });

  group('walk', () {
    Ground land(Map<(int, int, int), StageBlock> more) => Ground(
      blocks: MapVolume(<(int, int, int), StageBlock>{
        ...floor(-8, 8),
        ...more,
      }),
      box: const BlockBox(-8, 0, -8, 8, 8, 8),
      plain: const GroundPlain(tile: wholeTile, y: 1),
    );

    WalkRig walker(Ground ground) => WalkRig(
      feet: const Vector3(0.5, 1, 0.5),
      solids: ground.solidsIn,
      bobs: false,
    );

    void run(WalkRig rig, double seconds) {
      for (double t = 0; t < seconds; t += 1 / 60) {
        rig.advance(1 / 60);
      }
    }

    test('goes 4.3 blocks a second at eye height 1.62', () {
      final WalkRig rig = walker(land(const <(int, int, int), StageBlock>{}));
      run(rig, 0.5);
      expect(rig.eye.place.y, closeTo(2.62, 1e-6));
      rig.input = const WalkInput(forward: 1);
      run(rig, 1);
      final double from = rig.feet.z;
      run(rig, 2);
      expect((rig.feet.z - from) / 2, closeTo(4.317, 0.1));
      expect(rig.feet.y, 1);
    });

    test('is slow and low while sneaking', () {
      final WalkRig rig = walker(land(const <(int, int, int), StageBlock>{}))
        ..input = const WalkInput(forward: 1, sneak: true);
      run(rig, 1);
      final double from = rig.feet.z;
      run(rig, 2);
      expect((rig.feet.z - from) / 2, closeTo(1.295, 0.05));
      expect(rig.eye.place.y, closeTo(2.27, 0.001));
    });

    test('stops at a wall', () {
      final WalkRig rig = walker(
        land(<(int, int, int), StageBlock>{
          for (int x = -8; x < 8; x++) ...<(int, int, int), StageBlock>{
            (x, 1, 3): stone,
            (x, 2, 3): stone,
          },
        }),
      )..input = const WalkInput(forward: 1);
      run(rig, 2);
      expect(rig.feet.z, closeTo(2.7, 1e-6));
    });

    test('steps onto a half block and not onto a whole one', () {
      const StageBlock slab = StageBlock(
        quads: <BlockQuad>[],
        boxes: <Bounds3>[Bounds3(Vector3.zero, Vector3(1, 0.5, 1))],
      );
      final WalkRig rig = walker(
        land(<(int, int, int), StageBlock>{
          for (int x = -8; x < 8; x++) (x, 1, 3): slab,
        }),
      )..input = const WalkInput(forward: 1);
      double highest = 0;
      for (int i = 0; i < 120; i++) {
        rig.advance(1 / 60);
        if (rig.feet.y > highest) highest = rig.feet.y;
      }
      expect(highest, closeTo(1.5, 1e-6));
      expect(rig.feet.z, greaterThan(4));
    });

    test('jumps a block and a quarter', () {
      final WalkRig rig = walker(land(const <(int, int, int), StageBlock>{}));
      run(rig, 0.2);
      rig.input = const WalkInput(jump: true);
      double highest = 0;
      for (int i = 0; i < 40; i++) {
        rig.advance(1 / 60);
        rig.input = WalkInput.none;
        if (rig.feet.y > highest) highest = rig.feet.y;
      }
      expect(highest - 1, closeTo(1.25, 0.01));
    });

    test('walks to a point, over a block in its way', () {
      final WalkRig rig = walker(
        land(<(int, int, int), StageBlock>{
          for (int x = -8; x < 8; x++) (x, 1, 3): stone,
        }),
      )..walkTo(const Vector3(1.5, 1, 7.5));
      run(rig, 5);
      expect(rig.wanted, isNull);
      expect(
        rig.feet.distanceTo(const Vector3(1.5, 1, 7.5)),
        inInclusiveRange(2, 2.6),
      );
      expect(rig.rests, isTrue);
    });

    test('gives up in front of a wall and stops when a key is pressed', () {
      final WalkRig rig = walker(
        land(<(int, int, int), StageBlock>{
          for (int x = -8; x < 8; x++)
            for (int y = 1; y < 4; y++) (x, y, 3): stone,
        }),
      )..walkTo(const Vector3(0.5, 1, 7.5));
      run(rig, 5);
      expect(rig.wanted, isNull);
      rig
        ..walkTo(const Vector3(0.5, 1, -7))
        ..input = const WalkInput(left: 1);
      expect(rig.wanted, isNull);
    });

    test('rests when nobody asks for anything', () {
      final WalkRig rig = walker(land(const <(int, int, int), StageBlock>{}))
        ..input = const WalkInput(forward: 1);
      run(rig, 1);
      expect(rig.rests, isFalse);
      rig.input = WalkInput.none;
      run(rig, 2);
      expect(rig.rests, isTrue);
    });
  });
}

StageFrame _frameOf(OrbitRig rig) =>
    StageFrame.of(Stage(), eye: rig.eye, time: 0, width: 600, height: 600);
