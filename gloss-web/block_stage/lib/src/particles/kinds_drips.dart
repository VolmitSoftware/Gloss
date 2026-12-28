import '../math/vector3.dart';
import 'particle.dart';
import 'particle_kind.dart';

/// Drops that hang, fall and land.
final Map<String, ParticleKind> dripKinds = <String, ParticleKind>{
  for (final MapEntry<String, _Drip> drip
      in _drips.entries) ...<String, ParticleKind>{
    if (drip.value.hangs)
      'dripping_${drip.key}': ParticleKind(
        _hang(drip.value),
        step: _hangStep('falling_${drip.key}', drip.value.cools),
        longest: 520,
      ),
    'falling_${drip.key}': ParticleKind(
      _fall(drip.value),
      step: _fallStep(drip.value.lands),
      longest: 420,
    ),
  },
  'landing_lava': ParticleKind(_land(_drips['lava']!, 16), longest: 81),
  'landing_honey': ParticleKind(_land(_drips['honey']!, 128), longest: 641),
  'landing_obsidian_tear': ParticleKind(
    _land(_drips['obsidian_tear']!, 28),
    longest: 141,
  ),
};

final class _Drip {
  const _Drip(
    this.red,
    this.green,
    this.blue, {
    this.glows = false,
    this.cools = false,
    this.hangs = true,
    this.gravity = 0.06,
    this.hangGravity = 0.0012,
    this.hangLife = 40,
    this.fallLife = 64,
    this.lands,
  });

  final double red;
  final double green;
  final double blue;
  final bool glows;
  final bool cools;
  final bool hangs;
  final double gravity;
  final double hangGravity;
  final int hangLife;
  final double fallLife;
  final String? lands;
}

const _Drip _water = _Drip(0.2, 0.3, 1, lands: 'splash');
const _Drip _molten = _Drip(
  1,
  0.2857143,
  0.083333336,
  glows: true,
  cools: true,
  lands: 'landing_lava',
);

const Map<String, _Drip> _drips = <String, _Drip>{
  'water': _water,
  'dripstone_water': _water,
  'lava': _molten,
  'dripstone_lava': _molten,
  'honey': _Drip(
    0.582,
    0.448,
    0.082,
    gravity: 0.01,
    hangGravity: 0.0006,
    hangLife: 100,
    lands: 'landing_honey',
  ),
  'obsidian_tear': _Drip(
    0.51171875,
    0.03125,
    0.890625,
    glows: true,
    gravity: 0.01,
    hangGravity: 0.0006,
    hangLife: 100,
    lands: 'landing_obsidian_tear',
  ),
  'nectar': _Drip(
    0.92,
    0.782,
    0.72,
    hangs: false,
    gravity: 0.007,
    fallLife: 16,
  ),
  'spore_blossom': _Drip(0.32, 0.5, 0.22, hangs: false, gravity: 0.005),
};

void _wet(Particle p, _Drip drip) => p
  ..paint(drip.red, drip.green, drip.blue)
  ..glow = drip.glows ? ParticleGlow.block : ParticleGlow.none;

ParticleStart _hang(_Drip drip) => (Particle p, Vector3 v, ParticleLook look) {
  _wet(p, drip);
  p
    ..d = drip.hangGravity
    ..life = drip.hangLife;
};

ParticleStep _hangStep(String falls, bool cools) =>
    (Particle p, SurfaceBelow? surface, ParticleSpawn spawn) {
      p.remember();
      if (cools) p.paint(1, 16 / (p.age + 16), 4 / (p.age + 8));
      if (p.age++ >= p.life) {
        p.dead = true;
        spawn(
          falls,
          ParticleBirth(Vector3(p.x, p.y, p.z), Vector3(p.vx, p.vy, p.vz)),
        );
        return;
      }
      p
        ..vy -= p.d
        ..move(surface)
        ..slow(0.0196);
    };

ParticleStart _fall(_Drip drip) => (Particle p, Vector3 v, ParticleLook look) {
  _wet(p, drip);
  p
    ..d = drip.gravity
    ..life = p.livesFor(drip.fallLife);
};

ParticleStep _fallStep(String? lands) =>
    (Particle p, SurfaceBelow? surface, ParticleSpawn spawn) {
      p.remember();
      if (p.age++ >= p.life) {
        p.dead = true;
        return;
      }
      p
        ..vy -= p.d
        ..move(surface);
      if (p.grounded) {
        p.dead = true;
        if (lands != null) spawn(lands, ParticleBirth(Vector3(p.x, p.y, p.z)));
      }
      p.slow(0.98);
    };

ParticleStart _land(_Drip drip, double life) =>
    (Particle p, Vector3 v, ParticleLook look) {
      _wet(p, drip);
      p
        ..gravity = 1.5
        ..life = p.livesFor(life);
    };
