import 'dart:math' as math;
import 'dart:typed_data';

import '../math/seeded.dart';
import '../math/spring.dart';
import '../math/vector3.dart';
import '../sky/stage_sky.dart';
import 'kinds.dart';
import 'particle.dart';
import 'particle_kind.dart';

/// Where the sprites of the particle types lie in their sheet.
final class ParticleSheet {
  const ParticleSheet({
    required this.sprites,
    required this.types,
    this.texture = 'particles',
  });

  factory ParticleSheet.fromJson(
    Map<String, Object?> json, {
    String texture = 'particles',
  }) {
    final double width = (json['width']! as num).toDouble();
    final double height = (json['height']! as num).toDouble();
    return ParticleSheet(
      texture: texture,
      sprites: <String, List<double>>{
        for (final MapEntry<String, Object?> entry
            in (json['sprites']! as Map<String, Object?>).entries)
          entry.key: () {
            final List<num> r = (entry.value! as List<Object?>).cast<num>();
            return <double>[
              r[0] / width,
              r[1] / height,
              (r[0] + r[2]) / width,
              (r[1] + r[3]) / height,
            ];
          }(),
      },
      types: <String, List<String>>{
        for (final MapEntry<String, Object?> entry
            in (json['types']! as Map<String, Object?>).entries)
          entry.key: (entry.value! as List<Object?>).cast<String>(),
      },
    );
  }

  static const ParticleSheet empty = ParticleSheet(
    sprites: <String, List<double>>{},
    types: <String, List<String>>{},
  );

  final String texture;
  final Map<String, List<double>> sprites;
  final Map<String, List<String>> types;

  List<List<double>> of(String type) => <List<double>>[
    for (final String name
        in types[particleKind(type).sprites ?? plainType(type)] ??
            const <String>['generic_0'])
      ?sprites[name],
  ];
}

/// One particle as it is drawn.
final class DrawnParticle {
  const DrawnParticle({
    required this.place,
    required this.size,
    required this.colour,
    required this.light,
    required this.uv,
    required this.texture,
    required this.roll,
    required this.blends,
  });

  final Vector3 place;

  /// Half its width.
  final double size;
  final int colour;
  final StageLight light;
  final List<double> uv;
  final String texture;
  final double roll;
  final bool blends;
}

/// The particles of one source at any moment.
///
/// Each one has random numbers of its own, so the moment alone decides what is
/// there. Going on in time only takes the ticks between.
final class ParticleField {
  ParticleField({
    required this.type,
    required this.look,
    required this.births,
    required this.seed,
    required this.sheet,
    this.surface,
  }) : _longest = particleKind(type).longestFor(look);

  /// More than anybody can tell apart, and still quick.
  static const int most = 8192;

  final String type;
  final ParticleLook look;
  final List<ParticleBirth> Function(int tick) births;
  final int seed;
  final ParticleSheet sheet;
  final SurfaceBelow? surface;
  final int _longest;

  int? _tick;
  final List<_Living> _living = <_Living>[];
  final Map<String, List<List<double>>> _sprites =
      <String, List<List<double>>>{};

  int get count => _living.length;

  Iterable<DrawnParticle> at(
    double time,
    StageLight Function(Vector3 place) lightAt,
  ) sync* {
    final int tick = time.floor();
    final double partial = time - tick;
    _advanceTo(tick);
    for (final _Living living in _living) {
      final Particle p = living.particle;
      final double size = p.sizeAt(partial);
      final double alpha = clampDouble(p.alpha, 0, 1);
      if (size <= 0 || alpha <= 0) continue;
      final Vector3 place = Vector3(
        lerpDouble(p.lastX, p.x, partial),
        lerpDouble(p.lastY, p.y, partial),
        lerpDouble(p.lastZ, p.z, partial),
      );
      final (String texture, List<double> uv) = _spriteOf(living);
      yield DrawnParticle(
        place: place,
        size: size,
        colour:
            (alpha * 255).round() << 24 |
            _byte(p.red) << 16 |
            _byte(p.green) << 8 |
            _byte(p.blue),
        light: p.lightAt(partial, lightAt(place)),
        uv: uv,
        texture: texture,
        roll: lerpDouble(p.lastRoll, p.roll, partial),
        blends: p.blends,
      );
    }
  }

  static int _byte(double value) => (clampDouble(value, 0, 1) * 255).round();

  void _advanceTo(int tick) {
    final int? known = _tick;
    int from = known == null ? tick - _longest : known + 1;
    if (known == null || tick < known || tick - known > _longest) {
      _living.clear();
      from = tick - _longest;
    }
    for (int now = from; now <= tick; now++) {
      _step(now);
    }
    _tick = tick;
  }

  void _step(int now) {
    final int before = _living.length;
    for (int i = 0; i < before; i++) {
      final _Living living = _living[i];
      living.kind.step(living.particle, surface, (
        String type,
        ParticleBirth birth,
      ) {
        _bear(
          type,
          birth,
          Seeded.of(living.particle.random.nextBits(), living.particle.age),
        );
      });
    }
    _living.removeWhere((_Living living) => living.particle.dead);
    int index = 0;
    for (final ParticleBirth birth in births(now)) {
      _bear(type, birth, Seeded.of(seed, now, index++));
    }
  }

  void _bear(String type, ParticleBirth birth, Seeded random) {
    if (_living.length >= most) return;
    final ParticleKind kind = particleKind(type);
    final Particle particle = Particle(random, birth);
    kind.start(particle, birth.speed, look);
    _living.add(_Living(particle, kind, type, random.nextBits()));
  }

  (String, List<double>) _spriteOf(_Living living) {
    final Particle p = living.particle;
    final List<double>? tile = look.tile;
    if (tile != null && living.type == type) {
      if (p.a < 0) return (look.texture ?? 'blocks', tile);
      final double w = (tile[2] - tile[0]) / 4, h = (tile[3] - tile[1]) / 4;
      final double u = tile[0] + p.a * w, v = tile[1] + p.b * h;
      return (look.texture ?? 'blocks', <double>[u, v, u + w, v + h]);
    }
    final List<List<double>> sprites = _sprites[living.type] ??= sheet.of(
      living.type,
    );
    if (sprites.isEmpty) {
      return (sheet.texture, const <double>[0, 0, 0, 0]);
    }
    final int index = p.ages
        ? math.min(p.age * (sprites.length - 1) ~/ p.life, sprites.length - 1)
        : living.roll % sprites.length;
    return (sheet.texture, sprites[index]);
  }
}

final class _Living {
  const _Living(this.particle, this.kind, this.type, this.roll);

  final Particle particle;
  final ParticleKind kind;
  final String type;

  /// Picks the sprite of a type that has several to choose from.
  final int roll;
}

/// The particles that share a texture, packed for the graphics card.
final class ParticleBatch {
  ParticleBatch(this.texture, {required this.blends, this.distance = 0});

  static const int stride = 36;

  final String texture;
  final bool blends;

  /// Of the one furthest from the eye.
  final double distance;
  int count = 0;
  Uint8List _bytes = Uint8List(stride * 64);
  late ByteData _data = ByteData.sublistView(_bytes);

  Uint8List get bytes => Uint8List.sublistView(_bytes, 0, count * stride);

  void add(DrawnParticle p) {
    if ((count + 1) * stride > _bytes.length) {
      _bytes = Uint8List(_bytes.length * 2)..setAll(0, _bytes);
      _data = ByteData.sublistView(_bytes);
    }
    final int at = count++ * stride;
    int unit(double value) => (value * 65535).round();
    _data
      ..setFloat32(at, p.place.x, Endian.host)
      ..setFloat32(at + 4, p.place.y, Endian.host)
      ..setFloat32(at + 8, p.place.z, Endian.host)
      ..setFloat32(at + 12, p.size, Endian.host)
      ..setUint16(at + 16, unit(p.uv[0]), Endian.host)
      ..setUint16(at + 18, unit(p.uv[1]), Endian.host)
      ..setUint16(at + 20, unit(p.uv[2]), Endian.host)
      ..setUint16(at + 22, unit(p.uv[3]), Endian.host)
      ..setUint8(at + 24, (p.colour >> 16) & 0xFF)
      ..setUint8(at + 25, (p.colour >> 8) & 0xFF)
      ..setUint8(at + 26, p.colour & 0xFF)
      ..setUint8(at + 27, (p.colour >>> 24) & 0xFF)
      ..setFloat32(at + 28, p.roll, Endian.host)
      ..setUint8(at + 32, (p.light.sky * 16).round())
      ..setUint8(at + 33, (p.light.block * 16).round());
  }
}
