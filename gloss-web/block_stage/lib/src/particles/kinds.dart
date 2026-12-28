import 'dart:math' as math;

import '../math/matrix4.dart';
import '../math/spring.dart';
import '../math/vector3.dart';
import 'kinds_drips.dart';
import 'kinds_places.dart';
import 'particle.dart';
import 'particle_kind.dart';

/// The type under its name with or without `minecraft:`. One that nobody knows
/// drifts like a plain particle and keeps its sprites and colour.
ParticleKind particleKind(String type) => _known(plainType(type)) ?? _plain;

bool knowsParticle(String type) => _known(plainType(type)) != null;

ParticleKind? _known(String name) =>
    _kinds[name] ?? placeKinds[name] ?? dripKinds[name];

String plainType(String type) {
  final String name = type.trim().toLowerCase();
  return name.startsWith('minecraft:') ? name.substring(10) : name;
}

final ParticleKind _plain = ParticleKind((
  Particle p,
  Vector3 v,
  ParticleLook look,
) {
  p
    ..scatter(v)
    ..ages = true;
  final int? colour = look.colour;
  if (colour != null) p.paintArgb(colour);
});

final Map<String, ParticleKind> _kinds = <String, ParticleKind>{
  'dust': const ParticleKind(_dust, longest: 41, scaled: true),
  'dust_color_transition': const ParticleKind(
    _dustTransition,
    step: _dustTransitionStep,
    longest: 41,
    scaled: true,
  ),
  'smoke': ParticleKind(_smoke(1)),
  'large_smoke': ParticleKind(_smoke(2.5), longest: 101),
  'white_smoke': ParticleKind(_smoke(1, colour: _ashWhite)),
  'ash': ParticleKind(
    _ash(rise: -0.1, dark: 0.5, life: 20, gravity: 0.1),
    longest: 101,
  ),
  'white_ash': ParticleKind(
    _ash(rise: -0.1, dark: 0, life: 20, gravity: 0.0125, colour: _ashWhite),
    longest: 101,
  ),
  'noxious_gas': const ParticleKind(_gas, step: _gasStep, longest: 37),
  'dust_plume': const ParticleKind(_plume, step: _plumeStep),
  'flame': ParticleKind(_flame(1), longest: 45),
  'small_flame': ParticleKind(_flame(0.5), longest: 45),
  'soul_fire_flame': ParticleKind(_flame(1), longest: 45),
  'copper_fire_flame': ParticleKind(_flame(1), longest: 45),
  'soul': ParticleKind(_soul(ParticleGlow.none), longest: 45),
  'sculk_soul': ParticleKind(_soul(ParticleGlow.block), longest: 45),
  'heart': ParticleKind(_heart(0), longest: 17),
  'angry_villager': ParticleKind(_heart(0.5), longest: 17),
  'note': const ParticleKind(_note, longest: 7),
  'crit': ParticleKind(_crit(1, 1), step: _critStep, longest: 22),
  'enchanted_hit': ParticleKind(_crit(0.3, 0.8), step: _critStep, longest: 22),
  'damage_indicator': const ParticleKind(_damage, step: _critStep, longest: 22),
  'end_rod': const ParticleKind(_endRod, step: _fadeStep, longest: 73),
  'totem_of_undying': const ParticleKind(_totem, step: _fadeStep, longest: 73),
  'firework': const ParticleKind(_spark, step: _fadeStep, longest: 61),
  'squid_ink': ParticleKind(_ink(0, 0, 0), step: _inkStep, longest: 32),
  'glow_squid_ink': ParticleKind(
    _ink(0.2, 0.8, 0.6),
    step: _inkStep,
    longest: 32,
  ),
  'glow': const ParticleKind(_glow, longest: 41),
  'wax_on': ParticleKind(_speck(0.91, 0.55, 0.08, 0.005, 0.01)),
  'wax_off': ParticleKind(_speck(1, 0.9, 1, 0.005, 0.01)),
  'scrape': const ParticleKind(_scrape),
  'electric_spark': const ParticleKind(_electric, longest: 5),
  'happy_villager': ParticleKind(_town(1), longest: 101),
  'egg_crack': ParticleKind(_town(1), longest: 101),
  'mycelium': ParticleKind(_town(null), longest: 101),
  'composter': const ParticleKind(_composter, longest: 9),
  'dolphin': const ParticleKind(_dolphin, longest: 51),
  'effect': const ParticleKind(_spell),
  'instant_effect': const ParticleKind(_spell),
  'entity_effect': const ParticleKind(_spell),
  'infested': const ParticleKind(_spell),
  'raid_omen': const ParticleKind(_spell),
  'trial_omen': const ParticleKind(_spell),
  'witch': const ParticleKind(_witch),
  'cloud': const ParticleKind(_cloud, longest: 67),
  'sneeze': const ParticleKind(_sneeze, longest: 67),
  'poof': ParticleKind(_poof(-0.1), longest: 83),
  'spit': ParticleKind(_poof(0.5), longest: 83),
  'snowflake': const ParticleKind(
    _snowflake,
    step: _snowflakeStep,
    longest: 83,
  ),
};

const double _ashRed = 0.7294118, _ashGreen = 0.69411767, _ashBlue = 0.7607843;
const (double, double, double) _ashWhite = (_ashRed, _ashGreen, _ashBlue);

double _powder(Particle p, double channel, double base) =>
    (p.random.nextDouble() * 0.2 + 0.8) * channel * base;

void _dustBody(Particle p, Vector3 v, ParticleLook look) {
  p
    ..scatter(v)
    ..slow(0.1)
    ..friction = 0.96
    ..creeps = true
    ..ages = true
    ..growth = ParticleGrowth.quick
    ..size *= 0.75 * look.scale
    ..life = math.max((p.livesFor(8) * look.scale).toInt(), 1);
}

void _dust(Particle p, Vector3 v, ParticleLook look) {
  _dustBody(p, v, look);
  final double base = p.random.nextDouble() * 0.4 + 0.6;
  p.paintArgb(look.colour ?? 0xFFFFFFFF);
  p.paint(
    _powder(p, p.red, base),
    _powder(p, p.green, base),
    _powder(p, p.blue, base),
  );
}

void _dustTransition(Particle p, Vector3 v, ParticleLook look) {
  _dust(p, v, look);
  // The step mixes from the colour it has towards these.
  final double base = p.random.nextDouble() * 0.4 + 0.6;
  final int to = look.toColour ?? look.colour ?? 0xFFFFFFFF;
  p
    ..a = _powder(p, ((to >> 16) & 0xFF) / 255, base)
    ..b = _powder(p, ((to >> 8) & 0xFF) / 255, base)
    ..c = _powder(p, (to & 0xFF) / 255, base);
}

void _dustTransitionStep(Particle p, SurfaceBelow? surface, ParticleSpawn _) {
  final double left = (p.life + 1 - p.age).toDouble();
  p
    ..red += (p.a - p.red) / left
    ..green += (p.b - p.green) / left
    ..blue += (p.c - p.blue) / left
    ..step(surface);
}

ParticleStart _smoke(double scale, {(double, double, double)? colour}) => _ash(
  rise: 0.1,
  dark: 0.3,
  life: 8,
  gravity: -0.1,
  scale: scale,
  solid: true,
  colour: colour,
);

ParticleStart _ash({
  required double rise,
  required double dark,
  required double life,
  required double gravity,
  double scale = 1,
  bool solid = false,
  (double, double, double)? colour,
}) => (Particle p, Vector3 v, ParticleLook look) {
  p
    ..scatter(Vector3.zero)
    ..slow(0.1, rise, 0.1)
    ..push(v)
    ..friction = 0.96
    ..gravity = gravity
    ..creeps = true
    ..solid = solid
    ..ages = true
    ..growth = ParticleGrowth.quick;
  final double grey = p.random.nextDouble() * dark;
  p.paint(colour?.$1 ?? grey, colour?.$2 ?? grey, colour?.$3 ?? grey);
  p
    ..size *= 0.75 * scale
    ..life = math.max(
      (life / (p.random.nextDouble() * 0.8 + 0.2) * scale).toInt(),
      1,
    );
};

void _gas(Particle p, Vector3 v, ParticleLook look) {
  _smoke(3)(p, v, look);
  p
    ..gravity = -0.02
    ..blends = true
    ..paint(1, 1, 1)
    ..life = (6 / (p.random.nextDouble() * 0.5 + 0.5) * 3).toInt();
}

void _gasStep(Particle p, SurfaceBelow? surface, ParticleSpawn _) {
  p.step(surface);
  final double half = p.life / 2;
  if (p.age > half) p.alpha = (p.life - (p.age - half)) / p.life;
}

void _plume(Particle p, Vector3 v, ParticleLook look) {
  p
    ..scatter(Vector3.zero)
    ..slow(0.7, 0.6, 0.7)
    ..push(v + const Vector3(0, 0.15, 0))
    ..friction = 0.96
    ..gravity = 0.5
    ..creeps = true
    ..solid = false
    ..ages = true
    ..growth = ParticleGrowth.quick
    ..size *= 0.75
    ..life = math.max(p.livesFor(7), 1);
  final double shift = p.random.nextDouble() * 0.2;
  p.paint(_ashRed - shift, _ashGreen - shift, _ashBlue - shift);
}

void _plumeStep(Particle p, SurfaceBelow? surface, ParticleSpawn _) {
  p
    ..gravity *= 0.88
    ..friction *= 0.92
    ..step(surface);
}

void _rising(Particle p, Vector3 v) {
  double shake() => (p.random.nextDouble() - p.random.nextDouble()) * 0.05;
  p
    ..scatter(v)
    ..slow(0.01)
    ..push(v)
    ..friction = 0.96
    ..x += shake()
    ..y += shake()
    ..z += shake()
    ..life = p.livesFor(8) + 4
    ..remember();
}

ParticleStart _flame(double scale) =>
    (Particle p, Vector3 v, ParticleLook look) {
      _rising(p, v);
      p
        ..solid = false
        ..size *= scale
        ..glow = ParticleGlow.withAge
        ..growth = ParticleGrowth.toHalf;
    };

ParticleStart _soul(ParticleGlow glow) =>
    (Particle p, Vector3 v, ParticleLook look) {
      _rising(p, v);
      p
        ..size *= 1.5
        ..ages = true
        ..blends = true
        ..glow = glow;
    };

ParticleStart _heart(double above) =>
    (Particle p, Vector3 v, ParticleLook look) {
      p
        ..scatter(Vector3.zero)
        ..slow(0.01)
        ..vy += 0.1
        ..y += above
        ..friction = 0.86
        ..creeps = true
        ..solid = false
        ..size *= 1.5
        ..life = 16
        ..growth = ParticleGrowth.quick
        ..remember();
    };

void _note(Particle p, Vector3 v, ParticleLook look) {
  double wave(double shift) =>
      math.max(0, math.sin((v.x + shift) * 2 * math.pi) * 0.65 + 0.35);
  p
    ..scatter(Vector3.zero)
    ..slow(0.01)
    ..vy += 0.2
    ..friction = 0.66
    ..creeps = true
    ..size *= 1.5
    ..life = 6
    ..growth = ParticleGrowth.quick
    ..paint(wave(0), wave(1 / 3), wave(2 / 3));
}

ParticleStart _crit(double red, double green) =>
    (Particle p, Vector3 v, ParticleLook look) {
      p
        ..scatter(Vector3.zero)
        ..slow(0.1)
        ..push(v * 0.4)
        ..friction = 0.7
        ..gravity = 0.5
        ..solid = false
        ..size *= 0.75
        ..growth = ParticleGrowth.quick;
      final double grey = p.random.nextDouble() * 0.3 + 0.6;
      p
        ..paint(grey, grey, grey)
        ..life = math.max(p.livesFor(6, 0.8, 0.6), 1);
      _critStep(p, null, (String type, ParticleBirth birth) {});
      p
        ..red *= red
        ..green *= green;
    };

void _damage(Particle p, Vector3 v, ParticleLook look) {
  _crit(1, 1)(p, v + Vector3.up, look);
  p.life = 20;
}

void _critStep(Particle p, SurfaceBelow? surface, ParticleSpawn _) => p
  ..step(surface)
  ..green *= 0.96
  ..blue *= 0.9;

void _glitter(Particle p, Vector3 v, double gravity) {
  p
    ..setSpeed(v)
    ..friction = 0.91
    ..gravity = gravity
    ..size *= 0.75
    ..ages = true
    ..blends = true
    ..glow = ParticleGlow.full;
}

void _endRod(Particle p, Vector3 v, ParticleLook look) {
  _glitter(p, v, 0.0125);
  p
    ..solid = false
    ..life = 60 + p.random.nextInt(12)
    ..a = 0xF2 / 255
    ..b = 0xDE / 255
    ..c = 0xC9 / 255
    ..d = 1;
}

void _totem(Particle p, Vector3 v, ParticleLook look) {
  _glitter(p, v, 1.25);
  p
    ..friction = 0.6
    ..life = 60 + p.random.nextInt(12);
  if (p.random.nextInt(4) == 0) {
    p.paint(p.between(0.6, 0.8), p.between(0.6, 0.9), p.between(0, 0.2));
  } else {
    p.paint(p.between(0.1, 0.3), p.between(0.4, 0.7), p.between(0, 0.2));
  }
}

void _spark(Particle p, Vector3 v, ParticleLook look) {
  _glitter(p, v, 0.1);
  p
    ..life = 48 + p.random.nextInt(12)
    ..alpha = 0.99;
  final int? colour = look.colour;
  if (colour != null) p.paintArgb(colour);
}

/// Fades out over the second half of its life, towards a colour if [Particle.d]
/// is set.
void _fadeStep(Particle p, SurfaceBelow? surface, ParticleSpawn _) {
  p.step(surface);
  if (p.age <= p.life ~/ 2) return;
  p.alpha = 1 - (p.age - p.life ~/ 2) / p.life;
  if (p.d == 0) return;
  p
    ..red += (p.a - p.red) * 0.2
    ..green += (p.b - p.green) * 0.2
    ..blue += (p.c - p.blue) * 0.2;
}

ParticleStart _ink(double red, double green, double blue) =>
    (Particle p, Vector3 v, ParticleLook look) {
      _glitter(p, v, 0);
      p
        ..friction = 0.92
        ..solid = false
        ..size = 0.5
        ..paint(red, green, blue)
        ..life = p.livesFor(6);
    };

void _inkStep(Particle p, SurfaceBelow? surface, ParticleSpawn spawn) {
  _fadeStep(p, surface, spawn);
  p.vy -= 0.0074;
}

void _shine(Particle p, Vector3 v) {
  p
    ..scatter(v)
    ..friction = 0.96
    ..creeps = true
    ..solid = false
    ..size *= 0.75
    ..ages = true
    ..glow = ParticleGlow.withAge;
}

void _glow(Particle p, Vector3 v, ParticleLook look) {
  final double x = 0.5 - p.random.nextDouble(), z = 0.5 - p.random.nextDouble();
  _shine(p, Vector3(x, v.y, z));
  p.vy *= 0.2;
  if (v.x == 0 && v.z == 0) {
    p
      ..vx *= 0.1
      ..vz *= 0.1;
  }
  if (p.random.nextBool()) {
    p.paint(0.6, 1, 0.8);
  } else {
    p.paint(0.08, 0.4, 0.4);
  }
  p.life = p.livesFor(8);
}

ParticleStart _speck(double r, double g, double b, double side, double up) =>
    (Particle p, Vector3 v, ParticleLook look) {
      _shine(p, Vector3.zero);
      p
        ..paint(r, g, b)
        ..setSpeed(Vector3(v.x * side, v.y * up, v.z * side))
        ..life = p.random.nextInt(30) + 10;
    };

void _scrape(Particle p, Vector3 v, ParticleLook look) {
  _speck(1, 1, 1, 0.01, 0.01)(p, v, look);
  if (p.random.nextBool()) {
    p.paint(0.29, 0.58, 0.51);
  } else {
    p.paint(0.43, 0.77, 0.62);
  }
}

void _electric(Particle p, Vector3 v, ParticleLook look) {
  _speck(1, 0.9, 1, 0.25, 0.25)(p, v, look);
  p.life = p.random.nextInt(2) + 2;
}

ParticleStart _town(double? bright) =>
    (Particle p, Vector3 v, ParticleLook look) {
      final double grey = bright ?? p.random.nextDouble() * 0.1 + 0.2;
      p
        ..scatter(v)
        ..slow(0.02)
        ..friction = 0.99
        ..solid = false
        ..paint(grey, grey, grey)
        ..size *= p.random.nextDouble() * 0.6 + 0.5
        ..life = p.livesFor(20);
    };

void _composter(Particle p, Vector3 v, ParticleLook look) {
  _town(1)(p, v, look);
  p.life = 3 + p.random.nextInt(5);
}

void _dolphin(Particle p, Vector3 v, ParticleLook look) {
  _town(1)(p, v, look);
  p
    ..paint(0.3, 0.5, 1)
    ..blends = true
    ..alpha = 1 - p.random.nextDouble() * 0.7
    ..life = p.life ~/ 2;
}

void _spell(Particle p, Vector3 v, ParticleLook look) {
  p
    ..scatter(
      Vector3(0.5 - p.random.nextDouble(), v.y, 0.5 - p.random.nextDouble()),
    )
    ..friction = 0.96
    ..gravity = -0.1
    ..creeps = true
    ..solid = false
    ..blends = true
    ..ages = true
    ..vy *= 0.2
    ..size *= 0.75
    ..life = p.livesFor(8);
  if (v.x == 0 && v.z == 0) {
    p
      ..vx *= 0.1
      ..vz *= 0.1;
  }
  final int? colour = look.colour;
  if (colour != null) {
    p
      ..paintArgb(colour)
      ..alpha = (colour >>> 24) / 255;
  }
}

void _witch(Particle p, Vector3 v, ParticleLook look) {
  _spell(p, v, look);
  final double bright = p.between(0.35, 0.85);
  p.paint(bright, 0, bright);
}

void _cloud(Particle p, Vector3 v, ParticleLook look) {
  final double grey = 1 - p.random.nextDouble() * 0.3;
  p
    ..scatter(Vector3.zero)
    ..slow(0.1)
    ..push(v)
    ..friction = 0.96
    ..solid = false
    ..blends = true
    ..ages = true
    ..growth = ParticleGrowth.quick
    ..paint(grey, grey, grey)
    ..size *= 1.875
    ..life = math.max((p.livesFor(8, 0.8, 0.3) * 2.5).toInt(), 1);
}

void _sneeze(Particle p, Vector3 v, ParticleLook look) {
  _cloud(p, v, look);
  p
    ..paint(0.22, 1, 0.53)
    ..alpha = 0.4;
}

void _puff(Particle p, Vector3 v, double reach) {
  p
    ..vx = v.x + p.between(-0.05, 0.05)
    ..vy = v.y + p.between(-0.05, 0.05)
    ..vz = v.z + p.between(-0.05, 0.05)
    ..ages = true
    ..size = 0.1 * (p.random.nextDouble() * p.random.nextDouble() * reach + 1)
    ..life = p.livesFor(16) + 2;
}

ParticleStart _poof(double gravity) =>
    (Particle p, Vector3 v, ParticleLook look) {
      final double grey = p.random.nextDouble() * 0.3 + 0.7;
      _puff(p, v, 6);
      p
        ..gravity = gravity
        ..friction = 0.9
        ..paint(grey, grey, grey);
    };

void _snowflake(Particle p, Vector3 v, ParticleLook look) {
  _puff(p, v, 1);
  p
    ..gravity = 0.225
    ..friction = 1
    ..paint(0.923, 0.964, 0.999);
}

void _snowflakeStep(Particle p, SurfaceBelow? surface, ParticleSpawn _) => p
  ..step(surface)
  ..slow(0.95, 0.9, 0.95);

/// Degrees to radians for the kinds in the other file.
double radians(double degrees) => degrees * degree;

double fraction(Particle p) => clampDouble(p.age / p.life, 0, 1);
