import 'package:block_stage/block_stage.dart';
import 'package:test/test.dart';

void main() {
  const Vector3 north = Vector3(0, 0, -1);
  SkyPicture at(double time, [Vector3 forward = north]) =>
      StageSky(dayTime: time).seenAlong(forward);

  test('noon has the colours of plains', () {
    final SkyPicture noon = at(6000);
    expect(noon.zenith, 0xFF78A7FF);
    expect(noon.clouds, 0xFFFFFFFF);
    expect(noon.stars, 0);
    expect(noon.band >>> 24, 0);
    expect(noon.sunAngle, closeTo(0, 1e-6));
  });

  test('midnight is black with stars and the moon on top', () {
    final SkyPicture night = at(18000);
    expect(night.zenith, 0xFF000000);
    expect(night.stars, 0.5);
    expect(night.sunAngle, closeTo(180, 1e-6));
  });

  test('a day closes without a step', () {
    for (final double edge in <double>[0, 133, 11867, 13670, 22330, 24000]) {
      final SkyPicture before = at(edge - 0.001), after = at(edge + 0.001);
      expect(before.zenith & 0xFF, closeTo(after.zenith & 0xFF, 1));
      final double turned = (after.sunAngle - before.sunAngle) % 360;
      expect(turned, lessThan(0.01));
    }
  });

  test('the fog glows only towards the setting sun', () {
    final int west = at(12700, const Vector3(-1, 0, 0)).fog;
    final int east = at(12700, const Vector3(1, 0, 0)).fog;
    expect((west >> 16) & 0xFF, greaterThan(((east >> 16) & 0xFF) + 40));
  });

  test('sunrise is the other way', () {
    final int west = at(23200, const Vector3(-1, 0, 0)).fog;
    final int east = at(23200, const Vector3(1, 0, 0)).fog;
    expect((east >> 16) & 0xFF, greaterThan(((west >> 16) & 0xFF) + 40));
  });

  group('light', () {
    test('full daylight leaves colours as they are', () {
      final (double r, double g, double b) = at(6000).lights
          .colourOf(const StageLight(15, 0));
      expect(r, closeTo(1, 0.01));
      expect(g, closeTo(1, 0.01));
      expect(b, closeTo(1, 0.01));
    });

    test('moonlight is blue and dark', () {
      final (double r, _, double b) = at(18000).lights
          .colourOf(const StageLight(15, 0));
      expect(b, greaterThan(r * 1.5));
      expect(b, inInclusiveRange(0.45, 0.56));
    });

    test('a torch at night is warm half way and white close up', () {
      final LightTable night = at(18000).lights;
      final (double r, _, double b) = night.colourOf(const StageLight(0, 9));
      expect(r, greaterThan(b * 1.2));
      final (double near, _, double nearBlue) = night.colourOf(
        const StageLight(15, 15),
      );
      expect(near, closeTo(1, 0.01));
      expect(nearBlue, closeTo(1, 0.01));
    });

    test('more light is never darker', () {
      final LightTable night = at(18000).lights;
      double last = 0;
      for (int level = 0; level < 16; level++) {
        final (double r, _, _) = night.colourOf(StageLight(4, level * 1.0));
        expect(r, greaterThanOrEqualTo(last));
        last = r;
      }
    });
  });

  test('a boss bar darkens the world and brings the fog near', () {
    final SkyPicture noon = const StageSky().seenAlong(Vector3.up);
    final SkyPicture dark = const StageSky(
      darkened: 1,
      nearFog: true,
    ).seenAlong(Vector3.up);
    expect(dark.lights.colourOf(const StageLight(15, 0)).$1, lessThan(0.95));
    expect(dark.fog & 0xFF, closeTo((noon.fog & 0xFF) * 0.6, 1));
    expect(dark.zenith, dark.fog);
    expect(dark.hazeEnd, 96);
  });
}
