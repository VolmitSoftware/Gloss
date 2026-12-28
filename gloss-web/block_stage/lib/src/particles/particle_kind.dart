import '../math/vector3.dart';
import 'particle.dart';

typedef ParticleStart = void Function(
  Particle p,
  Vector3 speed,
  ParticleLook look,
);

/// Runs one tick and may give birth to others through [ParticleSpawn].
typedef ParticleStep = void Function(
  Particle p,
  SurfaceBelow? surface,
  ParticleSpawn spawn,
);

typedef ParticleSpawn = void Function(String type, ParticleBirth birth);

/// How the particles of one type start and move.
final class ParticleKind {
  const ParticleKind(
    this.start, {
    this.step = _plainStep,
    this.longest = 41,
    this.sprites,
    this.scaled = false,
    this.timed = false,
  });

  final ParticleStart start;
  final ParticleStep step;

  /// Ticks after which none is left, children included.
  final int longest;

  /// The list it takes its sprites from when that has another name.
  final String? sprites;

  /// Lives longer the larger the document makes it.
  final bool scaled;

  /// Lives as long as the document says.
  final bool timed;

  int longestFor(ParticleLook look) => timed
      ? look.duration + 1
      : scaled && look.scale > 1
      ? (longest * look.scale).ceil()
      : longest;

  static void _plainStep(
    Particle p,
    SurfaceBelow? surface,
    ParticleSpawn spawn,
  ) => p.step(surface);
}
