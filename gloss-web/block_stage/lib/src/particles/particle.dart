import 'dart:math' as math;

import '../math/seeded.dart';
import '../math/spring.dart';
import '../math/vector3.dart';
import '../sky/stage_sky.dart';

/// Where a particle starts and the speed the server sends with it.
final class ParticleBirth {
  const ParticleBirth(this.place, [this.speed = Vector3.zero]) : target = null;

  /// For a `trail`, with a way of its own.
  const ParticleBirth.to(this.place, Vector3 this.target)
    : speed = Vector3.zero;

  final Vector3 place;
  final Vector3 speed;

  /// Goes before the [ParticleLook.target] of the whole source.
  final Vector3? target;

  /// What one particle packet does: [count] places spread around [at], each
  /// with a random speed. With a count of 0 the spread is a direction.
  static List<ParticleBirth> burst(
    Seeded random,
    Vector3 at, {
    required int count,
    Vector3 spread = Vector3.zero,
    double speed = 0,
  }) {
    if (count == 0) return <ParticleBirth>[ParticleBirth(at, spread * speed)];
    Vector3 gaussian() => Vector3(
      random.nextGaussian(),
      random.nextGaussian(),
      random.nextGaussian(),
    );
    return <ParticleBirth>[
      for (int i = 0; i < count; i++)
        () {
          final Vector3 off = gaussian();
          final Vector3 away = gaussian();
          return ParticleBirth(
            at + Vector3(off.x * spread.x, off.y * spread.y, off.z * spread.z),
            away * speed,
          );
        }(),
    ];
  }
}

/// What a document can say about a particle beside its type.
final class ParticleLook {
  const ParticleLook({
    this.colour,
    this.toColour,
    this.scale = 1,
    this.target,
    this.duration = 20,
    this.power = 1,
    this.tile,
    this.texture,
  });

  final int? colour;

  /// Where a `dust_color_transition` ends.
  final int? toColour;

  final double scale;

  /// Where a `trail` flies to, in [duration] ticks.
  final Vector3? target;
  final int duration;

  final double power;

  /// The tile a crumb is broken from: left, top, right and bottom, 0 to 1.
  final List<double>? tile;

  /// The sheet of [tile].
  final String? texture;
}

enum ParticleGlow {
  /// The light of the place it is in.
  none,

  /// Brighter the older it gets, as flames.
  withAge,

  /// Bright only at the end, as portal specks.
  atEnd,

  /// Full light from blocks.
  block,

  /// Full light.
  full,
}

enum ParticleGrowth {
  still,

  /// Reaches its size in the first thirtieth of its life.
  quick,

  /// Loses half its size, as flames.
  toHalf,

  /// Shrinks away, as lava.
  toNothing,

  /// Grows quickly, then slowly.
  inwards,

  /// Loses two thirds of its size.
  outwards,
}

/// One particle while it lives. Its numbers are those of the client.
final class Particle {
  Particle(this.random, ParticleBirth birth)
    : x = birth.place.x,
      y = birth.place.y,
      z = birth.place.z,
      target = birth.target {
    startX = lastX = x;
    startY = lastY = y;
    startZ = lastZ = z;
    size = 0.1 * (random.nextDouble() * 0.5 + 0.5) * 2;
    life = 4 ~/ (random.nextDouble() * 0.9 + 0.1);
  }

  final Seeded random;
  final Vector3? target;

  double x;
  double y;
  double z;
  late double lastX;
  late double lastY;
  late double lastZ;
  late double startX;
  late double startY;
  late double startZ;
  double vx = 0;
  double vy = 0;
  double vz = 0;
  double red = 1;
  double green = 1;
  double blue = 1;
  double alpha = 1;
  late double size;
  double roll = 0;
  double lastRoll = 0;
  double friction = 0.98;
  double gravity = 0;
  int age = 0;
  late int life;

  /// Stops at the ground.
  bool solid = true;

  /// Creeps outwards while something keeps it from rising.
  bool creeps = false;
  bool grounded = false;
  bool dead = false;

  /// Mixes with what is behind it instead of covering it.
  bool blends = false;

  /// Goes through its sprites while it ages; otherwise it keeps one of them.
  bool ages = false;

  ParticleGlow glow = ParticleGlow.none;
  ParticleGrowth growth = ParticleGrowth.still;

  /// Numbers a kind keeps for itself.
  double a = 0;
  double b = 0;
  double c = 0;
  double d = 0;

  /// A speed in a random direction on top of the one given, as most particles
  /// start with.
  void scatter(Vector3 given) {
    vx = given.x + (random.nextDouble() * 2 - 1) * 0.4;
    vy = given.y + (random.nextDouble() * 2 - 1) * 0.4;
    vz = given.z + (random.nextDouble() * 2 - 1) * 0.4;
    final double speed = (random.nextDouble() + random.nextDouble() + 1) * 0.15;
    final double length = math.sqrt(vx * vx + vy * vy + vz * vz);
    final double factor = speed * 0.4 / length;
    vx *= factor;
    vy = vy * factor + 0.1;
    vz *= factor;
  }

  void slow(double x, [double? y, double? z]) {
    vx *= x;
    vy *= y ?? x;
    vz *= z ?? x;
  }

  void push(Vector3 speed) {
    vx += speed.x;
    vy += speed.y;
    vz += speed.z;
  }

  void setSpeed(Vector3 speed) {
    vx = speed.x;
    vy = speed.y;
    vz = speed.z;
  }

  void paint(double red, double green, double blue) {
    this.red = red;
    this.green = green;
    this.blue = blue;
  }

  void paintArgb(int colour) => paint(
    ((colour >> 16) & 0xFF) / 255,
    ((colour >> 8) & 0xFF) / 255,
    (colour & 0xFF) / 255,
  );

  double between(double low, double high) =>
      low + random.nextDouble() * (high - low);

  /// A life that is short for most and long for few.
  int livesFor(double ticks, [double spread = 0.8, double least = 0.2]) =>
      ticks ~/ (random.nextDouble() * spread + least);

  void remember() {
    lastX = x;
    lastY = y;
    lastZ = z;
    lastRoll = roll;
  }

  /// One tick of the client's `Particle.tick`.
  void step(SurfaceBelow? surface) {
    remember();
    if (age++ >= life) {
      dead = true;
      return;
    }
    vy -= 0.04 * gravity;
    move(surface);
    if (creeps && y == lastY) {
      vx *= 1.1;
      vz *= 1.1;
    }
    slow(friction);
    if (grounded) {
      vx *= 0.7;
      vz *= 0.7;
    }
  }

  void move(SurfaceBelow? surface) {
    double fall = vy;
    grounded = false;
    if (solid && surface != null && vy < 0) {
      final double? ground = surface(x, z, y);
      if (ground != null && y + vy < ground) {
        fall = ground - y;
        grounded = true;
      }
    }
    x += vx;
    y += fall;
    z += vz;
    if (grounded) vy = 0;
  }

  double sizeAt(double partial) {
    final double part = (age + partial) / life;
    return switch (growth) {
      ParticleGrowth.still => size,
      ParticleGrowth.quick => size * clampDouble(part * 32, 0, 1),
      ParticleGrowth.toHalf => size * (1 - part * part * 0.5),
      ParticleGrowth.toNothing => size * (1 - part * part),
      ParticleGrowth.inwards => size * (1 - (1 - part) * (1 - part)),
      ParticleGrowth.outwards => size * (1 - part / 1.5),
    };
  }

  StageLight lightAt(double partial, StageLight place) {
    final double part = (age + partial) / life;
    return switch (glow) {
      ParticleGlow.none => place,
      ParticleGlow.withAge => place.glowing(part),
      ParticleGlow.atEnd => place.glowing(part * part * part * part),
      ParticleGlow.block => StageLight(place.sky, 15),
      ParticleGlow.full => StageLight.full,
    };
  }
}

/// The top of the solid ground at or below a height.
typedef SurfaceBelow = double? Function(double x, double z, double from);
