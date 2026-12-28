import 'package:block_stage/block_stage.dart';
import 'package:test/test.dart';

import 'text_test.dart' show clientFont;
import 'particle_test.dart' show sheet;
import 'volumes.dart';

Mesh box(double w, double h, double d) {
  final MeshBuilder builder = MeshBuilder();
  for (final BlockQuad quad in cubeQuads(
    List<List<double>>.filled(6, wholeTile),
  )) {
    builder.quad(<double>[
      for (int i = 0; i < 12; i++)
        switch (i % 3) {
          0 => (quad.corners[i] - 0.5) * w,
          1 => quad.corners[i] * h,
          _ => (quad.corners[i] - 0.5) * d,
        },
    ], quad.uvs);
  }
  return builder.build();
}

final Mesh body = box(0.6, 1.4, 0.3);
final Mesh head = box(0.5, 0.5, 0.5);

Figure person(
  Vector3 at, {
  double? range,
  int? glow,
  double opacity = 1,
  double shadow = 0.5,
}) => Figure(
  'npc',
  place: Matrix4.placed(at),
  parts: <FigurePart>[
    FigurePart('body', mesh: body, texture: 'skin', matrix: Matrix4.identity()),
    FigurePart(
      'head',
      mesh: head,
      texture: 'skin',
      matrix: Matrix4.translation(const Vector3(0, 1.4, 0)),
    ),
  ],
  shadow: shadow,
  glow: glow,
  range: range,
  opacity: opacity,
);

Stage lit({double dayTime = 6000}) =>
    Stage(font: clientFont(), particles: sheet)
      ..sky = StageSky(dayTime: dayTime)
      ..ground = Ground(
        blocks: MapVolume(floor(-8, 8)),
        box: const BlockBox(-8, 0, -8, 8, 8, 8),
        plain: const GroundPlain(tile: wholeTile, y: 1),
      );

const Eye eye = Eye(Vector3(0.5, 2.2, -5));

StageFrame frameOf(Stage stage, {double time = 0, Eye from = eye}) =>
    StageFrame.of(stage, eye: from, time: time, width: 800, height: 600);

void main() {
  test('a figure is one call however many parts it has', () {
    final Stage stage = lit()..put(person(const Vector3(0.5, 1, 0.5)));
    final StageFrame frame = frameOf(stage);
    expect(frame.solids, hasLength(1));
    expect(frame.solids.single.meshes, hasLength(2));
    final Drawn npc = frame.find('npc')!;
    expect(npc.kind, DrawnKind.figure);
    expect(npc.size.y, closeTo(1.9, 1e-9));
    expect(npc.parts, <String>['body', 'head']);
    expect(npc.light, const StageLight(15, 0));
    expect(frame.shadows, isNotNull);
  });

  test('parts at the same distance stay in their order', () {
    // More than 32, where List.sort swaps equal ones.
    final Stage stage = lit()
      ..put(
        Figure(
          'npc',
          place: Matrix4.placed(const Vector3(0.5, 1, 0.5)),
          parts: <FigurePart>[
            for (int i = 0; i < 40; i++)
              FigurePart(
                '$i',
                mesh: body,
                texture: 'skin$i',
                matrix: Matrix4.identity(),
              ),
          ],
        ),
      );
    expect(
      <String>[for (final MeshDraw draw in frameOf(stage).solids) draw.texture],
      <String>[for (int i = 0; i < 40; i++) 'skin$i'],
    );
  });

  test('a figure without parts has its shadow and its press box', () {
    Figure bare({double shadow = 0, Bounds3? press}) => Figure(
      'bare',
      place: Matrix4.placed(const Vector3(0.5, 1, 0.5)),
      parts: const <FigurePart>[],
      shadow: shadow,
      press: press,
    );
    expect(frameOf(lit()..put(bare())).unseen, <String, Unseen>{
      'bare': Unseen.empty,
    });
    expect(frameOf(lit()..put(bare(shadow: 0.5))).shadows, isNotNull);
    final StageFrame frame = frameOf(
      lit()..put(
        bare(
          press: const Bounds3(Vector3(-0.5, 0, -0.5), Vector3(0.5, 1, 0.5)),
        ),
      ),
    );
    expect(frame.find('bare')!.size.y, closeTo(1, 1e-9));
    expect(frame.find('bare')!.corners, isNotNull);
  });

  test('what mixes is drawn from far to near', () {
    final Stage stage = lit()
      ..put(
        const WorldText(
          'near',
          place: Vector3(0.5, 2, 0),
          rows: hello,
          yaw: 180,
        ),
      )
      ..put(
        const WorldText(
          'far',
          place: Vector3(0.5, 2, 6),
          rows: hello,
          yaw: 180,
        ),
      );
    final StageFrame frame = frameOf(stage);
    expect(frame.mixed.first.distance, greaterThan(frame.mixed.last.distance));
  });

  test('a thing out of range or out of view costs no call', () {
    final Stage stage = lit()
      ..put(person(const Vector3(0.5, 1, 7), range: 8))
      ..put(const WorldText('behind', place: Vector3(0.5, 2, -9), rows: hello));
    final StageFrame frame = frameOf(stage);
    expect(frame.solids, isEmpty);
    expect(frame.mixed, isEmpty);
    expect(frame.unseen, <String, Unseen>{
      'npc': Unseen.tooFar,
      'behind': Unseen.outOfView,
    });
  });

  test('a fixed text is not there from behind, as in the client', () {
    const WorldText sign = WorldText(
      'sign',
      place: Vector3(0.5, 2, 0.5),
      rows: hello,
    );
    const Eye front = Eye(Vector3(0.5, 2, 5), yaw: 180);
    final StageFrame seen = frameOf(lit()..put(sign), from: front);
    expect(seen.find('sign'), isNotNull);
    expect(seen.pick(400, 300)?.key, 'sign');
    final StageFrame back = frameOf(lit()..put(sign));
    expect(back.unseen['sign'], Unseen.turnedAway);
    expect(back.mixed, isEmpty);
    expect(back.pick(400, 300)?.key, isNot('sign'));
  });

  test('a text faces the eye when its billboard says so', () {
    WorldText text(Billboard billboard) => WorldText(
      'line',
      place: const Vector3(4, 2, 3),
      rows: hello,
      billboard: billboard,
      yaw: 90,
    );
    const Eye above = Eye(Vector3(0.5, 6, -5), yaw: -20, pitch: 30);
    double lean(Billboard billboard) {
      final List<ScreenPoint> c = frameOf(
        lit()..put(text(billboard)),
        from: above,
      ).find('line')!.corners!;
      return (c[0].y - c[1].y).abs() + (c[0].x - c[3].x).abs();
    }

    expect(lean(Billboard.center), lessThan(0.01));
    expect(lean(Billboard.vertical), greaterThan(0.5));
  });

  test('a text says what it draws', () {
    final Stage stage = lit()
      ..put(
        const WorldText(
          'line',
          place: Vector3(0.5, 2, 3),
          rows: <List<TextRun>>[
            <TextRun>[TextRun('Hello ', colour: 0xFFFFAA00), TextRun('you')],
          ],
          opacity: 0.5,
          billboard: Billboard.center,
        ),
      );
    final Drawn line = frameOf(stage).find('line')!;
    expect(line.text, 'Hello you');
    expect(line.colour, 0xFFFFAA00);
    expect(line.opacity, 0.5);
    expect(line.plate, WorldText.defaultPlate);
    expect(line.size.x, closeTo((24 + 4 + 18 + 1) * 0.025, 1e-6));
    expect(line.size.y, closeTo(10 * 0.025, 1e-6));
  });

  test('letters are kept while only the place changes', () {
    final Stage stage = lit()
      ..put(
        const WorldText(
          'line',
          place: Vector3(0.5, 2, 3),
          rows: hello,
          yaw: 180,
        ),
      );
    final Mesh first = frameOf(stage).mixed.first.meshes.single;
    stage.put(
      const WorldText(
        'line',
        place: Vector3(0.5, 2.1, 3),
        rows: hello,
        yaw: 180,
      ),
    );
    expect(frameOf(stage).mixed.first.meshes.single, same(first));
    stage.put(
      const WorldText(
        'line',
        place: Vector3(0.5, 2, 3),
        rows: hello,
        yaw: 180,
        shadow: true,
      ),
    );
    expect(frameOf(stage).mixed.first.meshes.single, isNot(same(first)));
  });

  test('a name tag shows faintly through walls unless it sneaks', () {
    Stage named({required bool sneaks}) => lit()
      ..put(
        WorldText.nameTag(
          'name',
          place: const Vector3(0.5, 3, 3),
          rows: hello,
          sneaks: sneaks,
        ),
      );
    final StageFrame stands = frameOf(named(sneaks: false));
    expect(stands.through.single.ink, 0.5);
    expect(stands.through.single.plate, isTrue);
    expect(stands.mixed.single.plate, isFalse);
    final StageFrame sneaks = frameOf(named(sneaks: true));
    expect(sneaks.through, isEmpty);
    expect(sneaks.mixed.single.ink, 0.5);
    expect(sneaks.find('name')!.size.y, closeTo(0.25, 1e-9));
  });

  test('the box of a hologram comes before its letters', () {
    const Vector3 anchor = Vector3(0.5, 2, 3);
    final Stage stage = lit()
      ..put(
        const WorldText(
          'line',
          place: Vector3(0.5, 3, 3),
          rows: hello,
          yaw: 180,
          seeThrough: true,
          anchor: anchor,
          order: 1,
        ),
      )
      ..put(
        const WorldText(
          'box',
          place: Vector3(0.5, 1.9, 3),
          rows: hello,
          yaw: 180,
          seeThrough: true,
          anchor: anchor,
          plate: 0xB3000000,
        ),
      )
      ..put(
        const WorldText(
          'far',
          place: Vector3(0.5, 2, 9),
          rows: hello,
          yaw: 180,
          seeThrough: true,
          order: 5,
        ),
      );
    final StageFrame frame = frameOf(stage);
    expect(
      <double>[
        for (final MeshDraw d in frame.through) d.matrices[0].storage[13],
      ],
      <double>[2, 1.9, 3],
    );
    expect(frame.find('line')!.light, StageLight.full);
  });

  test('letters fainter than a tenth are gone, their plate is not', () {
    final Stage stage = lit()
      ..put(
        const WorldText(
          'line',
          place: Vector3(0.5, 2, 3),
          rows: hello,
          yaw: 180,
          opacity: 0.09,
        ),
      );
    expect(frameOf(stage).mixed.single.ink, 0);
    expect(frameOf(stage).mixed.single.plate, isTrue);
  });

  test('particles lie between the texts they fly between', () {
    WorldText text(String key, double z) =>
        WorldText(key, place: Vector3(0.5, 2, z), rows: hello, yaw: 180);
    final Stage stage = lit()
      ..put(text('near', 0))
      ..put(text('far', 6))
      ..put(
        ParticleSource(
          'rod',
          type: 'end_rod',
          births: (int tick) => tick == 0
              ? const <ParticleBirth>[
                  ParticleBirth(Vector3(0.5, 2, 3)),
                  ParticleBirth(Vector3(0.5, 2, 3.1)),
                  ParticleBirth(Vector3(0.5, 2, 9)),
                ]
              : const <ParticleBirth>[],
        ),
      );
    final StageFrame frame = frameOf(stage, time: 3);
    expect(
      <int>[for (final ParticleBatch batch in frame.particles) batch.count],
      <int>[1, 2],
    );
    expect(frame.particles[1].distance, lessThan(frame.mixed[0].distance));
    expect(frame.particles[1].distance, greaterThan(frame.mixed[1].distance));
  });

  test('a burning body has sheets of fire that face the eye', () {
    final Stage stage = lit()
      ..put(
        Figure(
          'npc',
          place: Matrix4.placed(const Vector3(0.5, 1, 0.5), yaw: 77),
          flames: const Flames(0.6, 1.8),
        ),
      );
    final StageFrame frame = frameOf(stage);
    final MeshDraw fire = frame.solids.single;
    expect(fire.texture, 'fire');
    expect(fire.meshes.single.quadCount, 5);
    expect(fire.light!.block, 15);
    expect(frame.find('npc')!.burns, isTrue);
    expect(
      fire.matrices.single.axisZ.distanceTo(const Vector3(0, 0, -1)),
      lessThan(1e-9),
    );
  });

  test('a figure turns to the eye when its billboard says so', () {
    final Stage stage = lit()
      ..put(
        Figure(
          'item',
          place: Matrix4.placed(const Vector3(2, 2, 3), yaw: 33),
          billboard: Billboard.center,
          parts: <FigurePart>[
            FigurePart(
              'item',
              mesh: body,
              texture: 'items',
              matrix: Matrix4.identity(),
            ),
          ],
        ),
      );
    const Eye above = Eye(Vector3(0.5, 6, -5), yaw: -20, pitch: 30);
    final Vector3 front = frameOf(
      stage,
      from: above,
    ).solids.single.matrices.single.axisZ;
    expect((front + above.forward).length, lessThan(1e-9));
  });

  test('a still stage never changes and a living one does', () {
    final Stage stage = lit()..put(person(const Vector3(0.5, 1, 0.5)));
    expect(frameOf(stage).changesIn, double.infinity);
    stage.put(
      ParticleSource(
        'dust',
        type: 'dust',
        births: (int tick) => const <ParticleBirth>[
          ParticleBirth(Vector3(0.5, 2, 1)),
        ],
        until: 20,
      ),
    );
    expect(frameOf(stage, time: 10).changesIn, 0);
    expect(frameOf(stage, time: 100).changesIn, double.infinity);
  });

  test('particles are counted and placed', () {
    final Stage stage = lit()
      ..put(
        ParticleSource(
          'rod',
          type: 'end_rod',
          births: (int tick) => tick == 0
              ? List<ParticleBirth>.filled(
                  7,
                  const ParticleBirth(Vector3(0.5, 2, 1)),
                )
              : const <ParticleBirth>[],
        ),
      );
    final StageFrame frame = frameOf(stage, time: 4);
    expect(frame.find('rod')!.count, 7);
    expect(frame.particles.single.count, 7);
    expect(frame.particles.single.blends, isTrue);
  });

  test('a beam has a solid core and a pale hull', () {
    final Stage stage = lit()
      ..put(
        const LightBeam(
          'beam',
          foot: Vector3(0.5, 1, 6),
          height: 40,
          colour: 0xFF55FF55,
        ),
      );
    final StageFrame frame = frameOf(stage);
    expect(frame.solids.single.texture, 'beam');
    expect(frame.mixed.single.tint >>> 24, 32);
    expect(frame.find('beam')!.size.y, 40);
  });

  group('picking', () {
    StageHit? at(Stage stage, Vector3 place) {
      final StageFrame frame = frameOf(stage);
      final ScreenPoint point = frame.locate(place)!;
      return frame.pick(point.x, point.y);
    }

    test('names the thing, the part and the distance', () {
      final Stage stage = lit()..put(person(const Vector3(0.5, 1, 0.5)));
      final StageHit hit = at(stage, const Vector3(0.5, 2.6, 0.25))!;
      expect(hit.key, 'npc');
      expect(hit.part, 'head');
      expect(hit.point.z, closeTo(0.25, 1e-6));
      expect(at(stage, const Vector3(0.5, 1.4, 0.35))!.part, 'body');
    });

    test('meets the press box of a figure where it has one', () {
      final Stage stage = lit()
        ..put(
          Figure(
            'npc',
            place: Matrix4.placed(const Vector3(0.5, 1, 0.5)),
            press: const Bounds3(Vector3(-1, 0, -1), Vector3(1, 2, 1)),
          ),
        );
      final StageHit hit = at(stage, const Vector3(1.3, 2.5, -0.5))!;
      expect(hit.key, 'npc');
      expect(hit.point.z, closeTo(-0.5, 1e-6));
    });

    test('names the row and the letter of a text', () {
      final Stage stage = lit()
        ..put(
          const WorldText(
            'line',
            place: Vector3(0.5, 2, 1),
            yaw: 180,
            rows: <List<TextRun>>[
              <TextRun>[TextRun('ABC')],
              <TextRun>[TextRun('DEF')],
            ],
          ),
        );
      // Turned to the north, so the text reads towards the west.
      final StageHit hit = at(stage, const Vector3(0.35, 2.1, 1))!;
      expect(hit.key, 'line');
      expect(hit.row, 1);
      expect(hit.column, 2);
    });

    test('meets the ground where nothing stands', () {
      final StageHit hit = at(lit(), const Vector3(3.5, 1, 2.5))!;
      expect(hit.key, '');
      expect(hit.block!.x, 3);
      expect(hit.block!.y, 0);
      expect(hit.block!.z, 2);
      expect(hit.block!.face, Face.up);
    });

    test('does not reach what is not pressable', () {
      final Stage stage = lit()
        ..put(
          const WorldText(
            'line',
            place: Vector3(0.5, 2, 1),
            yaw: 180,
            rows: hello,
            pressable: false,
          ),
        );
      expect(at(stage, const Vector3(0.5, 2.1, 1))!.key, isNot('line'));
    });
  });

  test('a full stage is worked out within a frame', () {
    final Stage stage = lit();
    for (int i = 0; i < 40; i++) {
      final Figure one = person(Vector3(i % 8 - 4, 1, i ~/ 8 * 1.0));
      stage.put(Figure('f$i', place: one.place, parts: one.parts, shadow: 0.5));
    }
    for (int i = 0; i < 150; i++) {
      stage.put(
        WorldText(
          't$i',
          place: Vector3(i % 10 - 5, 1.5 + i ~/ 10 * 0.2, 4),
          rows: hello,
          billboard: Billboard.center,
        ),
      );
    }
    frameOf(stage);
    final Stopwatch watch = Stopwatch()..start();
    for (int i = 0; i < 50; i++) {
      frameOf(stage, time: i * 1.0);
    }
    expect(watch.elapsedMicroseconds / 50, lessThan(8000));
  });
}

const List<List<TextRun>> hello = <List<TextRun>>[
  <TextRun>[TextRun('Hello')],
];
