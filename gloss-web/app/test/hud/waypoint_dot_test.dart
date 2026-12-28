/// The dot of the locator bar stands where the client puts it.
library;

import 'package:gloss_editor/logic/waypoint_dot.dart';
import 'package:gloss_editor/logic/world/waypoints.dart';
import 'package:gloss_editor/mc/scene/mc_math.dart';
import 'package:gloss_editor/model/gloss_glyph.dart';
import 'package:test/test.dart';

const McVec3 _eye = McVec3(0, 65.62, 0);

WaypointDot _dot(
  McVec3 place, {
  double yaw = 0,
  double pitch = 0,
  double range = 0,
}) => WaypointDot.of(
  SeenWaypoint('spring', place, eye: _eye, range: range),
  eye: _eye,
  yaw: yaw,
  pitch: pitch,
);

void main() {
  test('the angle grows to the right of the view', () {
    // Yaw 0 looks to the south, and west is on the right hand then.
    for (final (McVec3 place, double yaw, double angle)
        in const <(McVec3, double, double)>[
          (McVec3(0, 65, 50), 0, 0),
          (McVec3(-50, 65, 50), 0, 45),
          (McVec3(50, 65, 50), 0, -45),
          (McVec3(50, 65, 50), -45, 0),
          (McVec3(0, 65, -50), 0, 180),
          (McVec3(-50, 65, -50), 180, -45),
          (McVec3(-50, 65, -50), -540, -45),
        ]) {
      expect(
        _dot(place, yaw: yaw).angle % 360,
        closeTo(angle % 360, 1e-4),
        reason: '$place from $yaw',
      );
    }
  });

  test('an arrow says that it is over or under the view', () {
    expect(_dot(const McVec3(0, 66, 50)).pitch, 0);
    expect(_dot(const McVec3(0, 66, 50), pitch: 40).pitch, 1);
    expect(_dot(const McVec3(0, 66, 50), pitch: -40).pitch, -1);
    expect(_dot(const McVec3(0, 160, 50)).pitch, 1);
    expect(
      _dot(const McVec3(0, 115.62, 10), pitch: 60).pitch,
      1,
      reason: 'behind the eye',
    );
  });

  group('beyond its range', () {
    test('it is infinitely far and has no height', () {
      final WaypointDot dot = _dot(const McVec3(0, 160, 50), range: 32);
      expect(dot.distance, double.infinity);
      expect(dot.pitch, 0);
      expect(_dot(const McVec3(0, 66, 500), range: 32, pitch: 40).pitch, 1);
    });

    test('the bar shows the direction that the server sends', () {
      expect(_dot(const McVec3(0, 65, 50), range: 32).angle, closeTo(0, 1e-4));
      // The server counts it the other way round than the client.
      final double near = _dot(const McVec3(-50, 65, 50)).angle;
      final double far = _dot(const McVec3(-50, 65, 50), range: 32).angle;
      expect(near, closeTo(45, 1e-4));
      expect(far, closeTo(-45, 1e-4));
    });
  });

  test('the picture depends on the distance', () {
    String at(WaypointLook look, double distance) => look.spriteAt(distance);
    const WaypointLook plain = WaypointLook.plain, bowtie = WaypointLook.bowtie;
    for (final (WaypointLook look, double distance, String sprite)
        in <(WaypointLook, double, String)>[
          (plain, 0, 'default_0'),
          (plain, 127.9, 'default_0'),
          (plain, 128, 'default_1'),
          (plain, 229, 'default_1'),
          (plain, 230, 'default_2'),
          (plain, 331, 'default_2'),
          (plain, 332, 'default_3'),
          (plain, double.infinity, 'default_3'),
          (bowtie, 63, 'bowtie'),
          (bowtie, 64, 'default_0'),
          (bowtie, 331, 'default_2'),
          (bowtie, 400, 'default_3'),
        ]) {
      expect(at(look, distance), sprite, reason: '$distance');
    }
    WaypointLook own(int count) => WaypointLook.of(
      GlossWaypointStyleAsset(
        nearDistance: 10,
        farDistance: 20,
        sprites: <GlossWaypointSprite>[
          for (int i = 0; i < count; i++)
            GlossWaypointSprite(id: '$i', image: '$i.png'),
        ],
      ),
    );
    expect(at(own(1), 15), '0');
    expect(at(own(2), 15), '1', reason: 'the last one from near on');
    expect(at(own(3), 15), '1');
    expect(own(3).imageOf('1'), '1.png');
  });
}
