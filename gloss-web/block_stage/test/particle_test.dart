import 'dart:convert';
import 'dart:io';

import 'package:block_stage/block_stage.dart';
import 'package:test/test.dart';

final ParticleSheet sheet = ParticleSheet.fromJson(
  jsonDecode(File('test/data/particles.json').readAsStringSync())
      as Map<String, Object?>,
);

ParticleField fieldOf(
  String type, {
  ParticleLook look = const ParticleLook(),
  List<ParticleBirth> Function(int tick)? births,
  int seed = 1,
  double? Function(double x, double z, double from)? surface,
}) => ParticleField(
  type: type,
  look: look,
  births:
      births ??
      (int tick) => tick == 0
          ? List<ParticleBirth>.filled(200, const ParticleBirth(Vector3.zero))
          : const <ParticleBirth>[],
  seed: seed,
  sheet: sheet,
  surface: surface,
);

List<DrawnParticle> at(ParticleField field, double time) =>
    field.at(time, (Vector3 place) => const StageLight(15, 0)).toList();

double mean(Iterable<double> values) {
  double sum = 0;
  int count = 0;
  for (final double value in values) {
    sum += value;
    count++;
  }
  return sum / count;
}

void main() {
  test('the moment alone decides what is there', () {
    List<ParticleBirth> births(int tick) => ParticleBirth.burst(
      Seeded.of(9, tick),
      Vector3.zero,
      count: 3,
      spread: const Vector3(1, 0, 1),
      speed: 0.02,
    );
    final ParticleField played = fieldOf('minecraft:dust', births: births);
    for (double time = 0; time < 120; time += 0.37) {
      at(played, time);
    }
    final List<DrawnParticle> after = at(played, 90.5);
    final List<DrawnParticle> straight = at(
      fieldOf('minecraft:dust', births: births),
      90.5,
    );
    expect(after, isNotEmpty);
    expect(after.length, straight.length);
    for (int i = 0; i < after.length; i++) {
      expect(after[i].place, straight[i].place);
      expect(after[i].colour, straight[i].colour);
    }
  });

  test('another seed gives other particles', () {
    final Vector3 a = at(fieldOf('dust', seed: 1), 5).first.place;
    final Vector3 b = at(fieldOf('dust', seed: 2), 5).first.place;
    expect(a, isNot(b));
  });

  test('dust has the colour and the size of the document', () {
    final List<DrawnParticle> small = at(
      fieldOf('dust', look: const ParticleLook(colour: 0xFFFF0000)),
      3,
    );
    final List<DrawnParticle> large = at(
      fieldOf('dust', look: const ParticleLook(colour: 0xFFFF0000, scale: 3)),
      3,
    );
    expect(
      small.every(
        (DrawnParticle p) =>
            (p.colour & 0xFFFF) == 0 && ((p.colour >> 16) & 0xFF) >= 122,
      ),
      isTrue,
    );
    double sizeOf(List<DrawnParticle> all) =>
        mean(all.map((DrawnParticle p) => p.size));
    expect(sizeOf(large) / sizeOf(small), closeTo(3, 0.3));
    // Half of 0.1 to 0.2 of the client, times 0.75.
    expect(sizeOf(small), closeTo(0.1125, 0.02));
  });

  test('a transition goes from one colour to the other', () {
    final ParticleField field = fieldOf(
      'dust_color_transition',
      look: const ParticleLook(
        colour: 0xFFFF0000,
        toColour: 0xFF0000FF,
        scale: 4,
      ),
    );
    double blue(double time) =>
        mean(at(field, time).map((DrawnParticle p) => (p.colour & 0xFF) * 1.0));
    expect(blue(1), lessThan(20));
    expect(blue(24), greaterThan(blue(8)));
  });

  test('a trail reaches its target in the time given', () {
    final ParticleField field = fieldOf(
      'trail',
      look: const ParticleLook(
        colour: 0xFF55FFFF,
        target: Vector3(4, 2, 0),
        duration: 20,
      ),
    );
    // A tick behind, as everything the client draws between two ticks.
    expect(at(field, 10).first.place.x, closeTo(4 * 9 / 19, 1e-9));
    expect(at(field, 20).first.place.x, closeTo(4, 1e-9));
    expect(at(field, 10).first.light, StageLight.full);
    expect(at(field, 21.5), isEmpty);
  });

  test('each trail can have a target of its own', () {
    final ParticleField field = ParticleField(
      type: 'trail',
      look: const ParticleLook(target: Vector3(9, 9, 9), duration: 40),
      seed: 1,
      sheet: sheet,
      births: (int tick) => tick != 0
          ? const <ParticleBirth>[]
          : const <ParticleBirth>[
              ParticleBirth.to(Vector3.zero, Vector3(4, 0, 0)),
              ParticleBirth.to(Vector3(0, 1, 0), Vector3(0, 1, -6)),
              ParticleBirth(Vector3(9, 0, 9)),
            ],
    );
    final List<Vector3> ends = <Vector3>[
      for (final DrawnParticle p in at(field, 40)) p.place,
    ];
    expect(ends[0].x, closeTo(4, 1e-9));
    expect(ends[1].z, closeTo(-6, 1e-9));
    expect(ends[2].y, closeTo(9, 1e-9));
    expect(at(field, 41.5), isEmpty);
  });

  test('flames shrink and shine more the older they get', () {
    final ParticleField field = fieldOf('flame');
    final List<DrawnParticle> young = at(field, 1), old = at(field, 10);
    expect(old.first.size, lessThan(young.first.size));
    expect(
      mean(old.map((DrawnParticle p) => p.light.block)),
      greaterThan(mean(young.map((DrawnParticle p) => p.light.block))),
    );
  });

  test('crumbs fall and lie on the ground', () {
    final ParticleField field = fieldOf(
      'block',
      look: const ParticleLook(tile: <double>[0, 0, 0.25, 0.25]),
      births: (int tick) => tick == 0
          ? List<ParticleBirth>.filled(
              50,
              const ParticleBirth(Vector3(0, 0.5, 0)),
            )
          : const <ParticleBirth>[],
      surface: (double x, double z, double from) => from >= 0 ? 0 : null,
    );
    for (double time = 0; time < 40; time++) {
      for (final DrawnParticle p in at(field, time)) {
        expect(p.place.y, greaterThanOrEqualTo(-1e-9));
        expect(p.uv[2] - p.uv[0], closeTo(0.0625, 1e-9));
      }
    }
  });

  test('lava throws smoke', () {
    final ParticleField field = fieldOf('lava');
    at(field, 12);
    expect(field.count, greaterThan(200));
  });

  test('a hanging drop falls and lands', () {
    final ParticleField field = fieldOf(
      'dripping_water',
      births: (int tick) => tick == 0
          ? const <ParticleBirth>[ParticleBirth(Vector3(0, 3, 0))]
          : const <ParticleBirth>[],
      surface: (double x, double z, double from) => 0,
    );
    expect(at(field, 30).single.place.y, greaterThan(2.9));
    expect(at(field, 48).single.place.y, lessThan(2.9));
    expect(at(field, 200), isEmpty);
  });

  test('every type of the client starts, moves and ends', () {
    for (final String type in sheet.types.keys) {
      final ParticleField field = fieldOf(
        type,
        births: (int tick) => tick == 0
            ? List<ParticleBirth>.filled(5, const ParticleBirth(Vector3.zero))
            : const <ParticleBirth>[],
        surface: (double x, double z, double from) => from >= -1 ? -1 : null,
      );
      for (double time = 0; time < 700; time += 7) {
        for (final DrawnParticle p in at(field, time)) {
          expect(p.place.length.isFinite, isTrue, reason: '$type at $time');
          expect(p.size, inInclusiveRange(0, 8), reason: type);
        }
      }
      expect(field.count, 0, reason: '$type never ends');
    }
  });

  test('all types of the registry have a behaviour of their own', () {
    const Set<String> plain = <String>{
      // Drawn from other things on the screen, or not by a document.
      'ambient_entity_effect', 'current_down', 'dripping_dripstone_lava',
      'freezing', 'geyser_base', 'geyser_plume', 'geyser_poof', 'shriek',
      'sulfur_bubbles', 'vibration', 'trial_spawner_detection',
      'trial_spawner_detection_ominous',
    };
    final List<String> unknown = <String>[
      for (final String type in sheet.types.keys)
        if (!knowsParticle(type) && !plain.contains(type)) type,
    ];
    expect(unknown, isEmpty);
  });

  test('a type nobody knows still has its colour', () {
    final List<DrawnParticle> drawn = at(
      fieldOf('mypack:sparkle', look: const ParticleLook(colour: 0xFF00FF00)),
      1,
    );
    expect(drawn.first.colour, 0xFF00FF00);
  });

  test('a packet spreads its particles as the client does', () {
    final List<ParticleBirth> births = ParticleBirth.burst(
      Seeded(4),
      const Vector3(0, 10, 0),
      count: 4000,
      spread: const Vector3(0.5, 0, 0),
      speed: 0.1,
    );
    double square(double value) => value * value;
    expect(
      mean(births.map((ParticleBirth b) => square(b.place.x))),
      closeTo(0.25, 0.03),
    );
    expect(births.every((ParticleBirth b) => b.place.y == 10), isTrue);
    expect(
      mean(births.map((ParticleBirth b) => square(b.speed.z))),
      closeTo(0.01, 0.002),
    );
  });
}
