import 'dart:math' as math;

import '../math/vector3.dart';
import 'kinds.dart';
import 'particle.dart';
import 'particle_kind.dart';

/// Types that follow a path of their own: towards a point, down from a block,
/// off a broken block, across the whole view.
final Map<String, ParticleKind> placeKinds = <String, ParticleKind>{
  'trail': const ParticleKind(_trail, step: _trailStep, timed: true),
  'portal': const ParticleKind(_portal, step: _portalStep, longest: 51),
  'reverse_portal': const ParticleKind(
    _reversePortal,
    step: _reversePortalStep,
    longest: 63,
  ),
  'enchant': const ParticleKind(_fly, step: _flyStep),
  'nautilus': const ParticleKind(_fly, step: _flyStep),
  'vault_connection': const ParticleKind(_vault, step: _vaultStep),
  'ominous_spawning': const ParticleKind(_omen, step: _omenStep, longest: 31),
  'block': ParticleKind(_crumb(0.6)),
  'item': const ParticleKind(_itemCrumb),
  'item_slime': const ParticleKind(_itemCrumb),
  'item_cobweb': const ParticleKind(_itemCrumb),
  'item_snowball': const ParticleKind(_itemCrumb),
  'sulfur_cube_goo': const ParticleKind(_itemCrumb),
  'block_crumble': const ParticleKind(_crumble, longest: 11),
  'dust_pillar': const ParticleKind(_pillar, longest: 41),
  'block_marker': const ParticleKind(_marker, longest: 81),
  'falling_dust': const ParticleKind(
    _fallingDust,
    step: _fallingDustStep,
    longest: 145,
  ),
  'lava': const ParticleKind(_lava, step: _lavaStep, longest: 122),
  'explosion': const ParticleKind(_explosion, step: _standStep, longest: 11),
  'explosion_emitter': ParticleKind(_hidden(8), step: _explode, longest: 20),
  'sonic_boom': const ParticleKind(_boom, step: _standStep, longest: 17),
  'gust': ParticleKind(_gust(1), step: _standStep, longest: 17),
  'small_gust': ParticleKind(_gust(0.15), step: _standStep, longest: 17),
  'gust_emitter_large': ParticleKind(
    _hidden(7),
    step: _blow(3, 1),
    longest: 25,
  ),
  'gust_emitter_small': ParticleKind(
    _hidden(3),
    step: _blow(1, 3),
    longest: 21,
  ),
  'sweep_attack': const ParticleKind(_sweep, step: _standStep, longest: 5),
  'flash': const ParticleKind(_flash, step: _flashStep, longest: 5),
  'splash': const ParticleKind(_splash, step: _dropStep, longest: 41),
  'rain': const ParticleKind(_drop, step: _dropStep, longest: 41),
  'fishing': const ParticleKind(_wake, longest: 41),
  'bubble': const ParticleKind(_bubble, longest: 41),
  'bubble_column_up': const ParticleKind(_bubbleColumn, longest: 201),
  'bubble_pop': const ParticleKind(_bubblePop, longest: 5),
  'campfire_cosy_smoke': ParticleKind(
    _campfire(80, 0.9),
    step: _campfireStep,
    longest: 131,
  ),
  'campfire_signal_smoke': ParticleKind(
    _campfire(280, 0.95),
    step: _campfireStep,
    longest: 331,
  ),
  'cherry_leaves': ParticleKind(
    _leaf(0.25, 2, 1, 0, flows: true),
    step: _leafStep,
    longest: 301,
  ),
  'pale_oak_leaves': ParticleKind(_swirling, step: _leafStep, longest: 301),
  'tinted_leaves': ParticleKind(_swirling, step: _leafStep, longest: 301),
  'red_poplar_leaves': ParticleKind(_swirling, step: _leafStep, longest: 301),
  'orange_poplar_leaves': ParticleKind(
    _swirling,
    step: _leafStep,
    longest: 301,
  ),
  'yellow_poplar_leaves': ParticleKind(
    _swirling,
    step: _leafStep,
    longest: 301,
  ),
  'firefly': const ParticleKind(_firefly, step: _fireflyStep, longest: 301),
  'dragon_breath': const ParticleKind(_breath, longest: 101),
  'underwater': ParticleKind(_hanging(0.4, 0.4, 0.7, 0, 0), longest: 81),
  'warped_spore': ParticleKind(_hanging(0.1, 0.1, 0.3, 0.19, 0), longest: 81),
  'crimson_spore': ParticleKind(_hanging(0.9, 0.4, 0.5, 0, 0), longest: 81),
  'spore_blossom_air': ParticleKind(
    _hanging(0.32, 0.5, 0.22, 0, 0.01),
    longest: 81,
  ),
  'sculk_charge': ParticleKind(_charge(1.5, 8, 12), longest: 21),
  'sculk_charge_pop': ParticleKind(_charge(1, 6, 4), longest: 11),
  'trial_spawner_detected_player': const ParticleKind(
    _detected,
    longest: 25,
    sprites: 'trial_spawner_detection',
  ),
  'trial_spawner_detected_player_ominous': const ParticleKind(
    _detected,
    longest: 25,
    sprites: 'trial_spawner_detection_ominous',
  ),
  'pause_mob_growth': ParticleKind(_vertical(-0.03), longest: 9),
  'reset_mob_growth': ParticleKind(_vertical(0.03), longest: 9),
};

void _trail(Particle p, Vector3 v, ParticleLook look) {
  double shade() => 0.875 + p.random.nextDouble() * 0.25;
  p.paintArgb(look.colour ?? 0xFFFFFFFF);
  p
    ..paint(
      math.min(1, p.red * shade()),
      math.min(1, p.green * shade()),
      math.min(1, p.blue * shade()),
    )
    ..size = 0.26
    ..glow = ParticleGlow.full
    ..life = look.duration;
  final Vector3 target = p.target ?? look.target ?? Vector3(p.x, p.y, p.z);
  p
    ..a = target.x
    ..b = target.y
    ..c = target.z;
}

void _trailStep(Particle p, SurfaceBelow? surface, ParticleSpawn _) {
  p.remember();
  if (p.age++ >= p.life) {
    p.dead = true;
    return;
  }
  final int left = p.life - p.age;
  if (left <= 0) return;
  p
    ..x += (p.a - p.x) / left
    ..y += (p.b - p.y) / left
    ..z += (p.c - p.z) / left;
}

void _portal(Particle p, Vector3 v, ParticleLook look) {
  final double bright = p.random.nextDouble() * 0.6 + 0.4;
  p
    ..setSpeed(v)
    ..size = 0.1 * (p.random.nextDouble() * 0.2 + 0.5)
    ..paint(bright * 0.9, bright * 0.3, bright)
    ..life = p.random.nextInt(10) + 40
    ..glow = ParticleGlow.atEnd
    ..growth = ParticleGrowth.inwards;
}

void _portalStep(Particle p, SurfaceBelow? surface, ParticleSpawn _) {
  p.remember();
  if (p.age++ >= p.life) {
    p.dead = true;
    return;
  }
  final double t = p.age / p.life;
  final double away = 1 - (-t + t * t * 2);
  p
    ..x = p.startX + p.vx * away
    ..y = p.startY + p.vy * away + (1 - t)
    ..z = p.startZ + p.vz * away;
}

void _reversePortal(Particle p, Vector3 v, ParticleLook look) {
  _portal(p, v, look);
  p
    ..size *= 1.5
    ..life = p.random.nextInt(2) + 60
    ..growth = ParticleGrowth.outwards;
}

void _reversePortalStep(Particle p, SurfaceBelow? surface, ParticleSpawn _) {
  p.remember();
  if (p.age++ >= p.life) {
    p.dead = true;
    return;
  }
  final double speed = p.age / p.life;
  p
    ..x += p.vx * speed
    ..y += p.vy * speed
    ..z += p.vz * speed;
}

void _fly(Particle p, Vector3 v, ParticleLook look) {
  final double bright = p.random.nextDouble() * 0.6 + 0.4;
  p
    ..setSpeed(v)
    ..x = p.startX + v.x
    ..y = p.startY + v.y
    ..z = p.startZ + v.z
    ..size = 0.1 * (p.random.nextDouble() * 0.5 + 0.2)
    ..paint(0.9 * bright, 0.9 * bright, bright)
    ..life = p.random.nextInt(10) + 30
    ..glow = ParticleGlow.atEnd
    ..remember();
}

void _flyStep(Particle p, SurfaceBelow? surface, ParticleSpawn _) {
  p.remember();
  if (p.age++ >= p.life) {
    p.dead = true;
    return;
  }
  final double t = p.age / p.life, left = 1 - t;
  p
    ..x = p.startX + p.vx * left
    ..y = p.startY + p.vy * left - t * t * t * t * 1.2
    ..z = p.startZ + p.vz * left;
}

void _vault(Particle p, Vector3 v, ParticleLook look) {
  _fly(p, v, look);
  p
    ..size *= 1.5
    ..alpha = 0
    ..blends = true
    ..glow = ParticleGlow.block;
}

void _vaultStep(Particle p, SurfaceBelow? surface, ParticleSpawn spawn) {
  _flyStep(p, surface, spawn);
  p.alpha = ((fraction(p) - 0.25) / 0.75).clamp(0, 1) * 0.6;
}

void _omen(Particle p, Vector3 v, ParticleLook look) {
  _fly(p, v, look);
  p
    ..size *= p.between(3, 5)
    ..life = p.random.nextInt(5) + 25
    ..glow = ParticleGlow.block
    ..paint(0.71, 0.89, 1);
}

void _omenStep(Particle p, SurfaceBelow? surface, ParticleSpawn _) {
  p.remember();
  if (p.age++ >= p.life) {
    p.dead = true;
    return;
  }
  final double left = 1 - p.age / p.life;
  p
    ..x = p.startX + p.vx * left
    ..y = p.startY + p.vy * left
    ..z = p.startZ + p.vz * left;
}

/// A crumb shows a quarter of its tile; [Particle.a] and [Particle.b] say which.
void _broken(Particle p) => p
  ..size /= 2
  ..gravity = 1
  ..a = p.random.nextDouble() * 3
  ..b = p.random.nextDouble() * 3;

ParticleStart _crumb(double bright) =>
    (Particle p, Vector3 v, ParticleLook look) {
      p
        ..scatter(v)
        ..paintArgb(look.colour ?? 0xFFFFFFFF)
        ..paint(p.red * bright, p.green * bright, p.blue * bright);
      _broken(p);
    };

void _itemCrumb(Particle p, Vector3 v, ParticleLook look) {
  p
    ..scatter(Vector3.zero)
    ..slow(0.1)
    ..push(v)
    ..paintArgb(look.colour ?? 0xFFFFFFFF);
  _broken(p);
}

void _crumble(Particle p, Vector3 v, ParticleLook look) {
  _crumb(0.6)(p, v, look);
  p
    ..setSpeed(Vector3.zero)
    ..life = p.random.nextInt(10) + 1;
}

void _pillar(Particle p, Vector3 v, ParticleLook look) {
  _crumb(0.6)(p, v, look);
  p
    ..setSpeed(
      Vector3(
        p.random.nextGaussian() / 30,
        v.y + p.random.nextGaussian() / 2,
        p.random.nextGaussian() / 30,
      ),
    )
    ..life = p.random.nextInt(20) + 20;
}

void _marker(Particle p, Vector3 v, ParticleLook look) => p
  ..life = 80
  ..solid = false
  ..size = 0.5
  ..a = -1;

void _fallingDust(Particle p, Vector3 v, ParticleLook look) => p
  ..paintArgb(look.colour ?? 0xFFFFFFFF)
  ..ages = true
  ..size *= 0.675
  ..growth = ParticleGrowth.quick
  ..life = math.max((p.livesFor(32) * 0.9).toInt(), 1)
  ..a = (p.random.nextDouble() - 0.5) * 0.1
  ..roll = p.random.nextDouble() * math.pi * 2
  ..lastRoll = p.roll;

void _fallingDustStep(Particle p, SurfaceBelow? surface, ParticleSpawn _) {
  p.remember();
  if (p.age++ >= p.life) {
    p.dead = true;
    return;
  }
  if (p.grounded) {
    p.lastRoll = p.roll = 0;
  } else {
    p.roll += math.pi * p.a * 2;
  }
  p.move(surface);
  p.vy = math.max(p.vy - 0.003, -0.14);
}

void _lava(Particle p, Vector3 v, ParticleLook look) => p
  ..scatter(Vector3.zero)
  ..slow(0.8)
  ..vy = p.random.nextDouble() * 0.4 + 0.05
  ..gravity = 0.75
  ..friction = 0.999
  ..size *= p.random.nextDouble() * 2 + 0.2
  ..life = p.livesFor(16)
  ..glow = ParticleGlow.block
  ..growth = ParticleGrowth.toNothing;

void _lavaStep(Particle p, SurfaceBelow? surface, ParticleSpawn spawn) {
  p.step(surface);
  if (p.dead || p.random.nextDouble() <= p.age / p.life) return;
  spawn(
    'smoke',
    ParticleBirth(Vector3(p.x, p.y, p.z), Vector3(p.vx, p.vy, p.vz)),
  );
}

void _standStep(Particle p, SurfaceBelow? surface, ParticleSpawn _) {
  p.remember();
  if (p.age++ >= p.life) p.dead = true;
}

void _burst(Particle p, double size, int life) {
  final double grey = p.random.nextDouble() * 0.6 + 0.4;
  p
    ..paint(grey, grey, grey)
    ..ages = true
    ..glow = ParticleGlow.full
    ..size = size
    ..life = life;
}

void _explosion(Particle p, Vector3 v, ParticleLook look) =>
    _burst(p, 2 * (1 - v.x * 0.5), 6 + p.random.nextInt(4));

void _boom(Particle p, Vector3 v, ParticleLook look) => _burst(p, 1.5, 16);

void _sweep(Particle p, Vector3 v, ParticleLook look) =>
    _burst(p, 1 - v.x * 0.5, 4);

ParticleStart _gust(double scale) =>
    (Particle p, Vector3 v, ParticleLook look) => p
      ..ages = true
      ..glow = ParticleGlow.full
      ..size = scale
      ..life = 12 + p.random.nextInt(4);

ParticleStart _hidden(int life) =>
    (Particle p, Vector3 v, ParticleLook look) => p
      ..alpha = 0
      ..life = life;

void _explode(Particle p, SurfaceBelow? surface, ParticleSpawn spawn) {
  if (p.age >= p.life) {
    p.dead = true;
    return;
  }
  for (int i = 0; i < 6; i++) {
    double off() => (p.random.nextDouble() - p.random.nextDouble()) * 4;
    spawn(
      'explosion',
      ParticleBirth(
        Vector3(p.x + off(), p.y + off(), p.z + off()),
        Vector3(p.age / p.life, 0, 0),
      ),
    );
  }
  p.age++;
}

ParticleStep _blow(double reach, int every) =>
    (Particle p, SurfaceBelow? surface, ParticleSpawn spawn) {
      if (p.age >= p.life) {
        p.dead = true;
        return;
      }
      if (p.age % every == 0) {
        for (int i = 0; i < 3; i++) {
          double off() =>
              (p.random.nextDouble() - p.random.nextDouble()) * reach;
          spawn(
            'gust',
            ParticleBirth(
              Vector3(p.x + off(), p.y + off(), p.z + off()),
              Vector3(p.age / p.life, 0, 0),
            ),
          );
        }
      }
      p.age++;
    };

void _flash(Particle p, Vector3 v, ParticleLook look) {
  p
    ..paintArgb(look.colour ?? 0xFFFFFFFF)
    ..blends = true
    ..glow = ParticleGlow.full
    ..size = 0
    ..life = 4;
}

void _flashStep(Particle p, SurfaceBelow? surface, ParticleSpawn spawn) {
  _standStep(p, surface, spawn);
  p
    ..size = 7.1 * math.max(0, math.sin((p.age - 0.5) * 0.25 * math.pi))
    ..alpha = 0.6 - (p.age - 0.5) * 0.125;
}

void _drop(Particle p, Vector3 v, ParticleLook look) => p
  ..scatter(Vector3.zero)
  ..slow(0.3)
  ..vy = p.random.nextDouble() * 0.2 + 0.1
  ..d = 0.06
  ..life = p.livesFor(8);

void _splash(Particle p, Vector3 v, ParticleLook look) {
  _drop(p, v, look);
  p.d = 0.04;
  if (v.y == 0 && (v.x != 0 || v.z != 0)) p.setSpeed(Vector3(v.x, 0.1, v.z));
}

void _dropStep(Particle p, SurfaceBelow? surface, ParticleSpawn _) {
  p.remember();
  if (p.age++ >= p.life) {
    p.dead = true;
    return;
  }
  p
    ..vy -= p.d
    ..move(surface)
    ..slow(0.98);
  if (!p.grounded) return;
  if (p.random.nextDouble() < 0.5) p.dead = true;
  p
    ..vx *= 0.7
    ..vz *= 0.7;
}

void _wake(Particle p, Vector3 v, ParticleLook look) => p
  ..setSpeed(v)
  ..ages = true
  ..life = p.livesFor(8);

void _swim(Particle p, Vector3 v) => p
  ..vx = v.x * 0.2 + p.between(-0.02, 0.02)
  ..vy = v.y * 0.2 + p.between(-0.02, 0.02)
  ..vz = v.z * 0.2 + p.between(-0.02, 0.02)
  ..friction = 0.85
  ..size *= p.random.nextDouble() * 0.6 + 0.2;

void _bubble(Particle p, Vector3 v, ParticleLook look) {
  _swim(p, v);
  p
    ..gravity = -0.05
    ..life = p.livesFor(8);
}

void _bubbleColumn(Particle p, Vector3 v, ParticleLook look) {
  _swim(p, v);
  p
    ..gravity = -0.125
    ..life = p.livesFor(40);
}

void _bubblePop(Particle p, Vector3 v, ParticleLook look) => p
  ..setSpeed(v)
  ..friction = 1
  ..gravity = 0.2
  ..ages = true
  ..life = 4;

ParticleStart _campfire(int life, double alpha) =>
    (Particle p, Vector3 v, ParticleLook look) => p
      ..setSpeed(v + Vector3(0, p.random.nextDouble() / 500, 0))
      ..size *= 3
      ..blends = true
      ..alpha = alpha
      ..life = p.random.nextInt(50) + life;

void _campfireStep(Particle p, SurfaceBelow? surface, ParticleSpawn _) {
  p.remember();
  if (p.age++ >= p.life || p.alpha <= 0) {
    p.dead = true;
    return;
  }
  double drift() =>
      p.random.nextDouble() / 5000 * (p.random.nextBool() ? 1 : -1);
  p
    ..vx += drift()
    ..vz += drift()
    ..vy -= 3e-6
    ..move(surface);
  if (p.age >= p.life - 60 && p.alpha > 0.01) p.alpha -= 0.015;
}

final ParticleStart _swirling = _leaf(0.07, 10, 2, 0.021, flows: false);

/// [Particle.a] and [Particle.b] are the wind, [Particle.c] the swirl and
/// [Particle.d] the turning speed.
ParticleStart _leaf(
  double fall,
  double wind,
  double scale,
  double speed, {
  required bool flows,
}) => (Particle p, Vector3 v, ParticleLook look) {
  final double roll = p.random.nextDouble();
  p
    ..life = 300
    ..gravity = fall * 1.2 * 0.0025
    ..size = scale * (p.random.nextBool() ? 0.05 : 0.075)
    ..vy = -speed
    ..a = flows ? math.cos(radians(roll * 60)) * wind : wind
    ..b = flows ? math.sin(radians(roll * 60)) * wind : wind
    ..c = flows ? 0 : radians(1000 + roll * 3000)
    ..d = radians(p.random.nextBool() ? -30 : 30);
  final int? colour = look.colour;
  if (colour != null) p.paintArgb(colour);
};

void _leafStep(Particle p, SurfaceBelow? surface, ParticleSpawn _) {
  p.remember();
  if (p.age++ >= p.life) {
    p.dead = true;
    return;
  }
  final double t = p.age / 300;
  final double push = p.c == 0 ? math.pow(t, 1.25).toDouble() : t;
  p
    ..vx += push * (p.c == 0 ? p.a : math.cos(t * p.c) * p.a) * 0.0025
    ..vz += push * (p.c == 0 ? p.b : math.sin(t * p.c) * p.b) * 0.0025
    ..vy -= p.gravity
    ..d += radians(p.d < 0 ? -5 : 5) / 20
    ..roll += p.d / 20
    ..move(surface);
  if (p.grounded) p.dead = true;
}

void _firefly(Particle p, Vector3 v, ParticleLook look) => p
  ..scatter(
    Vector3(
      0.5 - p.random.nextDouble(),
      p.random.nextBool() ? v.y : -v.y,
      0.5 - p.random.nextDouble(),
    ),
  )
  ..slow(0.8)
  ..friction = 0.96
  ..size *= 1.125
  ..alpha = 0
  ..blends = true
  ..glow = ParticleGlow.block
  ..life = 200 + p.random.nextInt(101);

void _fireflyStep(Particle p, SurfaceBelow? surface, ParticleSpawn _) {
  p.step(surface);
  final double t = fraction(p);
  p.alpha = t >= 0.7 ? (1 - t) / 0.3 : (t <= 0.5 ? t / 0.5 : 1);
  if (p.random.nextDouble() > 0.95 || p.age == 1) {
    p.setSpeed(
      Vector3(
        p.between(-0.05, 0.05),
        p.between(-0.05, 0.05),
        p.between(-0.05, 0.05),
      ),
    );
  }
}

void _breath(Particle p, Vector3 v, ParticleLook look) => p
  ..setSpeed(v)
  ..friction = 0.96
  ..solid = false
  ..ages = true
  ..growth = ParticleGrowth.quick
  ..paint(p.between(0.718, 0.875), 0, p.between(0.824, 0.976))
  ..size *= 0.75
  ..life = p.livesFor(20);

ParticleStart _hanging(
  double r,
  double g,
  double b,
  double fall,
  double gravity,
) =>
    (Particle p, Vector3 v, ParticleLook look) => p
      ..y -= 0.125
      ..vy = -p.random.nextDouble() * p.random.nextDouble() * fall
      ..friction = 1
      ..gravity = gravity
      ..solid = false
      ..paint(r, g, b)
      ..size *= p.random.nextDouble() * 0.6 + 0.6
      ..life = p.livesFor(16)
      ..remember();

ParticleStart _charge(double scale, int least, int more) =>
    (Particle p, Vector3 v, ParticleLook look) => p
      ..setSpeed(v)
      ..friction = 0.96
      ..solid = false
      ..ages = true
      ..blends = true
      ..glow = ParticleGlow.block
      ..size *= scale
      ..life = least + p.random.nextInt(more);

void _detected(Particle p, Vector3 v, ParticleLook look) => p
  ..scatter(Vector3.zero)
  ..slow(0, 0.9, 0)
  ..push(v)
  ..friction = 0.96
  ..gravity = -0.1
  ..creeps = true
  ..ages = true
  ..glow = ParticleGlow.block
  ..growth = ParticleGrowth.quick
  ..size *= 1.125
  ..life = math.max((8 / p.between(0.5, 1) * 1.5).toInt(), 1);

ParticleStart _vertical(double up) =>
    (Particle p, Vector3 v, ParticleLook look) => p
      ..setSpeed(v + Vector3(0, up, 0))
      ..size *= p.random.nextDouble() * 0.6 + 0.5
      ..life = 8;
