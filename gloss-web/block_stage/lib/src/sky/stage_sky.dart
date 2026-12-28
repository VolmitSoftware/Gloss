import 'dart:math' as math;
import 'dart:typed_data';

import '../math/matrix4.dart';
import '../math/spring.dart';
import '../math/vector3.dart';
import 'timeline.dart';

/// Light from the sky and from blocks, each 0 to 15.
final class StageLight {
  const StageLight(this.sky, this.block);

  static const StageLight full = StageLight(15, 15);

  final double sky;
  final double block;

  /// More light from blocks, [amount] 0 to 1 of the whole range.
  StageLight glowing(double amount) =>
      StageLight(sky, math.min(15, block + clampDouble(amount, 0, 1) * 15));

  @override
  bool operator ==(Object other) =>
      other is StageLight && other.sky == sky && other.block == block;

  @override
  int get hashCode => Object.hash(sky, block);

  @override
  String toString() => 'sky $sky, block $block';
}

/// The time of day and what the biome makes of it. The defaults are plains
/// with the client's default options.
final class StageSky {
  const StageSky({
    this.dayTime = 6000,
    this.day = 0,
    this.clouds = true,
    this.cloudHeight = 128.33,
    this.cloudDrift = 51200,
    this.viewDistance = 192,
    this.brightness = 0.5,
    this.darkened = 0,
    this.nearFog = false,
    this.skyColour = 0xFF78A7FF,
    this.fogColour = 0xFFC0D8FF,
  });

  final double dayTime;

  /// Picks the moon: 0 is full, 4 is new.
  final int day;

  final bool clouds;

  /// Over the ground of the stage, which stands for y 64.
  final double cloudHeight;

  /// Ticks the clouds have drifted. The cloud map of the game has a visible
  /// seam at 0, so a stage starts half a map away from it.
  final double cloudDrift;

  /// Where the land ends in fog.
  final double viewDistance;

  /// The brightness option, 0 moody to 1 bright.
  final double brightness;

  /// How far a boss bar has darkened the world, 0 to 1. The client takes 20
  /// ticks to get there and 80 to come back.
  final double darkened;

  /// The fog of a boss bar: it ends after 96 blocks and hides the sky.
  final bool nearFog;

  final int skyColour;
  final int fogColour;

  StageSky copyWith({
    double? dayTime,
    int? day,
    bool? clouds,
    double? cloudDrift,
    double? viewDistance,
    double? brightness,
    double? darkened,
    bool? nearFog,
  }) => StageSky(
    dayTime: dayTime ?? this.dayTime,
    day: day ?? this.day,
    clouds: clouds ?? this.clouds,
    cloudHeight: cloudHeight,
    cloudDrift: cloudDrift ?? this.cloudDrift,
    viewDistance: viewDistance ?? this.viewDistance,
    brightness: brightness ?? this.brightness,
    darkened: darkened ?? this.darkened,
    nearFog: nearFog ?? this.nearFog,
    skyColour: skyColour,
    fogColour: fogColour,
  );

  SkyPicture seenAlong(Vector3 forward) => SkyPicture._(this, forward);
}

/// Colours and angles of one moment, looking one way.
final class SkyPicture {
  factory SkyPicture._(StageSky sky, Vector3 forward) {
    final double time = sky.dayTime;
    final double angle = sunAngleAt(time);
    final int zenith = multiplyColour(sky.skyColour, skyTint.at(time));
    final int band = duskBand.at(time);
    int fog = multiplyColour(sky.fogColour, fogTint.at(time));
    // The fog takes the colour of the band while the eye looks at it.
    final double sunX = math.sin(angle * degree) > 0 ? -1 : 1;
    final double toSun = math.max(0, forward.x * sunX) * (band >>> 24) / 255;
    if (toSun > 0) fog = blendColour(fog, band | 0xFF000000, toSun);
    final double depth = clampDouble(sky.viewDistance / 16 / 32, 0, 1);
    final double thin =
        1 - math.pow(lerpDouble(0.25, 1, depth), 0.25).toDouble();
    fog = blendColour(fog, zenith, thin);
    fog = blendColour(fog, multiplyColour(fog, _dark), sky.darkened);
    return SkyPicture._raw(
      hidden: sky.nearFog,
      zenith: sky.nearFog ? fog : zenith,
      fog: fog,
      band: sky.nearFog ? 0 : band,
      bandAtSunrise: math.sin(angle * degree) < 0,
      clouds: multiplyColour(0xFFFFFFFF, cloudTint.at(time)),
      sunAngle: angle,
      stars: starStrength.at(time),
      moonPhase: sky.day % 8,
      viewDistance: sky.viewDistance,
      lights: LightTable._(sky),
    );
  }

  const SkyPicture._raw({
    required this.hidden,
    required this.zenith,
    required this.fog,
    required this.band,
    required this.bandAtSunrise,
    required this.clouds,
    required this.sunAngle,
    required this.stars,
    required this.moonPhase,
    required this.viewDistance,
    required this.lights,
  });

  static const int _dark = 0xFFB39999;

  /// There is only fog where the sky would be.
  final bool hidden;

  final int zenith;
  final int fog;

  /// The glow over the horizon; its alpha says how strong it is.
  final int band;
  final bool bandAtSunrise;
  final int clouds;

  /// Degrees since noon; the moon is opposite.
  final double sunAngle;
  final double stars;
  final int moonPhase;
  final double viewDistance;
  final LightTable lights;

  /// Where the haze between here and the land's end is complete.
  double get hazeEnd => hidden ? 96 : 1024;

  double get fogEnd => viewDistance;
  double get fogStart => viewDistance - clampDouble(viewDistance / 10, 4, 64);
}

/// The client's light map: what 16 levels of sky and block light look like at
/// this time of day.
final class LightTable {
  LightTable._(StageSky sky)
    : _skyTint = skyLightTint.at(sky.dayTime),
      _skyStrength = skyLightStrength.at(sky.dayTime),
      _brightness = sky.brightness,
      _darkened = sky.darkened;

  static const List<double> _ambient = <double>[10 / 255, 10 / 255, 10 / 255];
  static const List<double> _torch = <double>[1, 216 / 255, 140 / 255];

  final int _skyTint;
  final double _skyStrength;
  final double _brightness;
  final double _darkened;

  static double _curve(double level) {
    final double l = clampDouble(level / 15, 0, 1);
    return l / (4 - 3 * l);
  }

  /// Red, green and blue, 0 to 1.
  (double, double, double) colourOf(StageLight light) {
    final double fromSky = _curve(light.sky) * _skyStrength;
    final double level = _curve(light.block);
    final double fromBlock = level * 1.4;
    final double white = 0.9 * (2 * level - 1) * (2 * level - 1);
    double channel(int index) {
      final double skyPart = ((_skyTint >> (16 - index * 8)) & 0xFF) / 255;
      final double blockPart = lerpDouble(_torch[index], 1, white);
      final double dark = lerpDouble(1, index == 0 ? 0.7 : 0.6, _darkened);
      return clampDouble(
        (_ambient[index] + skyPart * fromSky + blockPart * fromBlock) * dark,
        0,
        1,
      );
    }

    final double r = channel(0), g = channel(1), b = channel(2);
    final double most = math.max(r, math.max(g, b));
    final double lifted = 1 - math.pow(1 - most, 4).toDouble();
    final double gain = lerpDouble(1, lifted / most, _brightness);
    return (r * gain, g * gain, b * gain);
  }

  /// 16 by 16 pixels, block light to the right and sky light down.
  Uint8List get pixels {
    final Uint8List out = Uint8List(16 * 16 * 4);
    int at = 0;
    for (int sky = 0; sky < 16; sky++) {
      for (int block = 0; block < 16; block++) {
        final (double r, double g, double b) = colourOf(
          StageLight(sky.toDouble(), block.toDouble()),
        );
        out[at++] = (r * 255).round();
        out[at++] = (g * 255).round();
        out[at++] = (b * 255).round();
        out[at++] = 255;
      }
    }
    return out;
  }
}
