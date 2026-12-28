import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../logic/preview_sim.dart';
import '../../mc/assets/mc_model_resolver.dart';
import '../../mc/assets/mc_tint.dart';
import '../../mc/mesh/block_quads.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_icon.dart';
import '../../stage/world_pack.dart';

/// The block, cart or boat under a card, on the middle of its lower side at
/// [feet] and with its front to the south.
final class ContainerPlace {
  const ContainerPlace(this.name, this.feet, {this.isEntity = false});

  /// As the server names it: `FURNACE`.
  final String name;
  final Vector3 feet;
  final bool isEntity;

  String get id => name.toLowerCase();

  double get height => isEntity ? (id.endsWith('minecart') ? .7 : .5625) : 1;
  double get width => isEntity ? (id.endsWith('minecart') ? .98 : 1.375) : 1;

  /// What the card hangs before (`ContainerPreview.targetCenter`).
  Vector3 get middle =>
      feet + Vector3(0, isEntity ? math.max(.35, height * .5) : .5, 0);

  /// What a look has to meet. Around a cart it is a little larger than that.
  Bounds3 get box {
    final double more = isEntity ? .35 : 0;
    final double aside = width / 2 + more;
    return Bounds3(
      feet - Vector3(aside, more, aside),
      feet + Vector3(aside, height + more, aside),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ContainerPlace &&
      other.name == name &&
      other.isEntity == isEntity &&
      other.feet == feet;

  @override
  int get hashCode => Object.hash(name, isEntity, feet);
}

/// The container itself, as [sim] has it at the moment: lit, full of honey, or
/// with its lid up by [open]. A barrel has no lid: it [isOpen] or not.
List<StageThing> containerThings(
  String key,
  ContainerPlace place,
  PreviewSim sim,
  StageSituation now, {
  bool isOpen = false,
  double open = 0,
}) {
  final String model = _modelOf(place.id, sim, isOpen);
  final Bounds3 press = Bounds3(
    Vector3(-place.width / 2, 0, -place.width / 2),
    Vector3(place.width / 2, place.height, place.width / 2),
  );
  final List<StageThing> things = <StageThing>[
    now.memory.keep(
      key,
      (place, model, open, now.models, place.isEntity ? now.tick : 0),
      () => Figure(
        key,
        // The front of a cart and of a boat is a short side.
        place: Matrix4.placed(place.feet, yaw: place.isEntity ? 90 : 0),
        parts: place.isEntity
            ? creatureParts(place.id, now)
            : _blockParts(place.id, model, open, now),
        press: press,
        shadow: place.isEntity ? .7 : 0,
      ),
    ),
  ];
  for (final String type in _smokes(place.id, sim)) {
    things.add(
      now.memory.keep(
        '$key/$type',
        (place, now.seed),
        () => ParticleSource(
          '$key/$type',
          type: type,
          births: (int tick) => _births(place, type, now.seed, tick),
          seed: now.seed,
        ),
      ),
    );
  }
  return things;
}

String _modelOf(String id, PreviewSim sim, bool open) => switch (id) {
  'furnace' || 'smoker' || 'blast_furnace' when _isOn(sim, 'lit') => '${id}_on',
  'barrel' when open => 'barrel_open',
  'beehive' || 'bee_nest' when _isFull(sim) => '${id}_honey',
  'water_cauldron' || 'powder_snow_cauldron' =>
    '${id}_${switch (_number(sim, 'level')) {
      >= 3 => 'full',
      >= 2 => 'level2',
      _ => 'level1',
    }}',
  _ => id,
};

/// Through the sample, so that a pinned value shows on the block too.
bool _isOn(PreviewSim sim, String name) => sim.variable(name) == true;

double _number(PreviewSim sim, String name) => switch (sim.variable(name)) {
  final num value => value.toDouble(),
  _ => 0,
};

bool _isFull(PreviewSim sim) {
  final double most = _number(sim, 'maxHoney');
  return most > 0 && _number(sim, 'honey') >= most;
}

/// The front of a block model looks north.
final Matrix4 _toSouth =
    Matrix4.translation(const Vector3(0, .5, 0)) * Matrix4.rotationY(180);

List<FigurePart> _blockParts(
  String id,
  String model,
  double open,
  StageSituation now,
) {
  final List<FigurePart> body = now.models.body(id, open: open);
  if (body.isNotEmpty) return body;
  final WorldPackIndex? index = now.models.index;
  if (index == null) return const <FigurePart>[];
  final McResolvedModel? found = index.models.resolveModel('block/$model');
  if (found != null && found.elements.isNotEmpty) {
    return <FigurePart>[
      FigurePart(
        model,
        mesh: mcBlockMesh(
          mcBlockQuads(
            found,
            uv: index.manifest.blocks.uv,
            tint: (int? at) => at == null ? mcTintNone : mcTintWater,
          ),
        ),
        texture: WorldPackIndex.blocks,
        matrix: _toSouth,
      ),
    ];
  }
  final List<FigurePart> item = now.models.item(id);
  if (item.isNotEmpty) {
    return placedParts(item, Matrix4.translation(const Vector3(0, .5, 0)));
  }
  final String? picture = now.catalogs.textureFor(id.toUpperCase());
  return picture == null
      ? const <FigurePart>[]
      : placedParts(
          pictureParts(picture, 1, 1),
          Matrix4.translation(const Vector3(0, .5, 0)),
        );
}

/// What rises from it (`FurnaceBlock.animateTick` and its neighbours).
List<String> _smokes(String id, PreviewSim sim) => switch (id) {
  'furnace' when _isOn(sim, 'lit') => const <String>['smoke', 'flame'],
  'smoker' || 'blast_furnace' when _isOn(sim, 'lit') => const <String>['smoke'],
  'brewing_stand' => const <String>['smoke'],
  'ender_chest' => const <String>['portal'],
  'jukebox' when _isOn(sim, 'playing') => const <String>['note'],
  'furnace_minecart' when _isOn(sim, 'powered') => const <String>[
    'large_smoke',
  ],
  _ => const <String>[],
};

/// How often the client picks a block that near to animate it.
const double _picked = .15;

List<ParticleBirth> _births(
  ContainerPlace place,
  String type,
  int seed,
  int tick,
) {
  final Seeded random = Seeded.of(seed, tick);
  ParticleBirth at(double x, double y, double z, [Vector3? speed]) =>
      ParticleBirth(place.feet + Vector3(x, y, z), speed ?? Vector3.zero);
  if (type == 'note') {
    return tick % 20 != 0
        ? const <ParticleBirth>[]
        : <ParticleBirth>[
            at(0, 1.2, 0, Vector3(random.nextInt(25) / 24, 0, 0)),
          ];
  }
  if (type == 'large_smoke') {
    return random.nextInt(4) != 0
        ? const <ParticleBirth>[]
        : <ParticleBirth>[at(0, .8, 0)];
  }
  if (random.nextDouble() >= _picked) return const <ParticleBirth>[];
  final double a = random.nextDouble();
  final double b = random.nextDouble();
  final double c = random.nextDouble();
  return <ParticleBirth>[
    ...switch (place.id) {
      'furnace' => <ParticleBirth>[at(a * .6 - .3, b * 6 / 16, .52)],
      'blast_furnace' => <ParticleBirth>[at(a * .6 - .3, b * 9 / 16, .52)],
      'smoker' => <ParticleBirth>[at(0, 1.1, 0)],
      'brewing_stand' => <ParticleBirth>[
        at(a * .2 - .1, .7 + b * .3, c * .2 - .1),
      ],
      _ => <ParticleBirth>[for (int i = 0; i < 3; i++) _spark(random, at)],
    },
  ];
}

ParticleBirth _spark(
  Seeded random,
  ParticleBirth Function(double x, double y, double z, [Vector3? speed]) at,
) {
  final int x = random.nextInt(2) * 2 - 1, z = random.nextInt(2) * 2 - 1;
  return at(
    .25 * x,
    random.nextDouble(),
    .25 * z,
    Vector3(
      random.nextDouble() * x,
      (random.nextDouble() - .5) * .125,
      random.nextDouble() * z,
    ),
  );
}
