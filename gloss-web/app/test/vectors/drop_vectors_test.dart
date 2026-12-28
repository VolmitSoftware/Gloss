@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:gloss_editor/logic/drops/drop_engine.dart';
import 'package:gloss_editor/logic/drops/drop_limits.dart';
import 'package:gloss_editor/logic/drops/drop_seed.dart';
import 'package:gloss_editor/logic/drops/item_flight.dart';
import 'package:gloss_editor/logic/real_drop_animation.dart';
import 'package:gloss_editor/logic/real_drop_block_geometry.dart';
import 'package:gloss_editor/logic/real_drop_context.dart';
import 'package:gloss_editor/logic/real_drop_model.dart';
import 'package:gloss_editor/logic/real_drop_script.dart';
import 'package:gloss_editor/logic/real_drop_selection.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:test/test.dart';

import '../support/gloss_repository.dart';
import 'cases.dart';

DropModelKind _kind(VectorCase row) =>
    DropModelKind.values.byName((row['kind']! as String).toLowerCase());

GlossRealDropPresentation _look(String json) =>
    realDropAsRead(GlossRealDropPresentation.fromJson(jsonDecode(json), r'$'));

List<double> _angles(DropAngles angles) => <double>[
  angles.x,
  angles.y,
  angles.z,
];

DropRotation _rotation(Object? rows) => DropRotation(numbers(rows));

void main() {
  vectors('drop-stack', (VectorCase row) {
    if (row['amount'] case final Object amount) {
      expect(
        realDropVisualCount(
          whole(amount),
          whole(row['stackSize']),
          whole(row['maximum']),
        ),
        row['models'],
      );
      return;
    }
    final ({double x, double y, double z}) offset = realDropOffset(
      whole(row['index']),
      number(row['spread']),
    );
    expect(<double>[
      offset.x,
      offset.y,
      offset.z,
    ], nearAll(_xyz(row['offset'])));
  });

  vectors('drop-spin', (VectorCase row) {
    final DropDraw draw = DropSeed.uuid(row['item']! as String)
        .spin(whole(row['bounce']));
    expect(
      _angles(
        realDropSpin(
          _look(row['style']! as String).motion,
          draw.units,
          draw.negative,
        ),
      ),
      nearAll(_xyz(row['spin'])),
    );
  });

  vectors('drop-landing', (VectorCase row) {
    final DropSeed seed = DropSeed.uuid(row['item']! as String);
    final GlossRealDropLanding landing = _look(row['style']! as String).landing;
    final DropModelKind kind = _kind(row);
    expect(
      _angles(realDropLanding(kind, landing, seed.landing)),
      nearAll(_xyz(row['angles'])),
    );
    final DropRotation rotation = realDropLandingRotation(
      kind,
      landing,
      seed.landing,
      face: seed.face,
    );
    expect(rotation.m, nearAll(row['rotation']));
    expect(realDropBaseRotation(kind).m, nearAll(row['base']));
    expect(realDropIndexedRotation(rotation, 1).m, nearAll(row['second']));
  });

  vectors('drop-ground', (VectorCase row) {
    final GlossRealDropPresentation look = _look(row['style']! as String);
    final DropRotation rotation = _rotation(row['rotation']);
    final List<double> step = numbers(row['step']);
    final double scale = realDropScale(DropModelKind.block, look.scale);
    final ({DropRotation rotation, bool aligned}) rolled =
        realDropGroundedBlockRotation(
          rotation,
          look.landing,
          deltaX: step[0],
          deltaZ: step[1],
          sideways: DropPollInput(
            ticks: 1,
            supported: true,
            velocityX: step[0],
            velocityZ: step[1],
          ).sideways,
          scale: scale,
          roll: look.motion.groundRollMultiplier,
        );
    expect(rolled.rotation.m, nearAll(row['rolled']));
    expect(rolled.aligned, row['aligned']);
    expect(realDropBroadFaceAlignedRotation(rotation).m, nearAll(row['broad']));
    expect(
      rotation.verticalHalfExtentCuboid(scale, scale, scale),
      near(row['halfHeight']),
    );
  });

  vectors('drop-geometry', (VectorCase row) {
    final String material = row['material']! as String;
    final DropModelKind kind = realDropModelKind(
      material,
      block: row['block']! as bool,
    );
    expect(kind, _kind(row));
    expect(realDropAuthoredYOffset(material), near(row['airborne']));
    final VectorCase geometry = objectOf(row['geometry']);
    final List<double> size = numbers(row['size']);
    final RealDropBlockGeometry block = realDropBlockGeometry(material);
    expect(
      <double>[block.width / 2, block.height / 2, block.depth / 2],
      nearAll(<Object?>[
        geometry['halfX'],
        geometry['halfY'],
        geometry['halfZ'],
      ]),
    );
    expect(<Object?>[
      geometry['centerX'],
      geometry['centerY'],
      geometry['centerZ'],
    ], nearAll(<double>[.5, block.height / 2, .5]));
    expect(
      _rotation(row['rotation']).verticalHalfExtentCuboid(
        block.width * size[0],
        block.height * size[1],
        block.depth * size[2],
      ),
      near(row['halfHeight']),
    );
  });

  vectors('drop-physics', (VectorCase row) {
    final List<double> speed = numbers(row['velocity']);
    final double last = number(row['lastVelocityY']);
    final bool onGround = row['onGround']! as bool;
    final ItemFlight item = ItemFlight(
      x: 0,
      y: 0,
      z: 0,
      vx: speed[0],
      vy: speed[1],
      vz: speed[2],
    )..onGround = onGround;
    final bool bounced = dropPhysicsStep(
      GlossRealDropPhysics.fromJson(jsonDecode(row['physics']! as String)),
      item,
      wasOnGround: row['wasOnGround']! as bool,
      lastVelocityY: last,
      inWater: row['inWater']! as bool,
      ticks: whole(row['ticks']),
    );
    expect(<double>[item.vx, item.vy, item.vz], nearAll(_xyz(row['after'])));
    expect(bounced, row['bounced']);
    expect(
      dropRebounded(
        onGround: onGround,
        lastVelocityY: last,
        velocityY: item.vy,
      ),
      row['rebounded'],
    );
  });

  vectors('item-flight', (VectorCase row) {
    final List<double> speed = numbers(row['speed']);
    final ItemFlight item = ItemFlight(
      x: 0,
      y: number(row['height']),
      z: 0,
      vx: speed[0],
      vy: speed[1],
      vz: speed[2],
      waterLevel: number(row['waterHeight']),
    );
    int tick = 0;
    for (final Object? wanted in row['path']! as List<Object?>) {
      item.tick();
      tick++;
      expect(
        <double>[
          item.x,
          item.y,
          item.z,
          item.vx,
          item.vy,
          item.vz,
          item.onGround ? 1 : 0,
        ],
        nearAll(wanted),
        reason: 'tick $tick',
      );
    }
  });

  vectors('drop-engine', (VectorCase row) {
    final GlossRealDropPresentation look = _look(row['style']! as String);
    final DropModelKind kind = _kind(row);
    final DropSeed seed = DropSeed.uuid(row['item']! as String);
    final DropDraw draw = seed.spin(0);
    final DropEngine engine = DropEngine(
      look,
      kind,
      spin: realDropSpin(look.motion, draw.units, draw.negative),
      landing: realDropLandingRotation(
        kind,
        look.landing,
        seed.landing,
        face: seed.face,
      ),
    );
    int index = 0;
    for (final Object? poll in row['polls']! as List<Object?>) {
      final List<Object?> parts = poll! as List<Object?>;
      final List<Object?> input = parts[0]! as List<Object?>;
      final List<Object?> wanted = parts[1]! as List<Object?>;
      engine.advance(
        DropPollInput.of(
          ticks: whole(input[0]),
          onGround: input[1]! as bool,
          wasSupported: input[2]! as bool,
          inWater: input[3]! as bool,
          bounced: input[4]! as bool,
          movedX: number(input[5]),
          movedZ: number(input[6]),
          velocityX: number(input[7]),
          velocityY: number(input[8]),
          velocityZ: number(input[9]),
          lastVelocityY: number(input[10]),
        ),
      );
      final String at = 'poll ${index++}';
      expect(engine.phase.name.toUpperCase(), wanted[0], reason: at);
      expect(engine.phaseTicks, wanted[1], reason: at);
      expect(engine.impactSpeed, near(wanted[2]), reason: at);
      expect(engine.settled, wanted[3], reason: at);
      expect(engine.pollDelay, wanted[4], reason: at);
      expect(engine.interpolation, wanted[5], reason: at);
      expect(engine.rotation.m, nearAll(parts[2]), reason: at);
    }
  });

  final RealDropAnimationPlan clips = RealDropAnimationPlan(
    decodeGlossRealDropSettingsDoc(
      readGlossText(
        File(
          glossRepositoryFilePath(
            'src/main/resources/examples/real-drops/exaggerated-animation.json',
          ),
        ),
      ),
    ).presentation.animation,
  );
  vectors('drop-clips', (VectorCase row) {
    final RealDropAnimationSample sample = clips.sample(
      row['material']! as String,
      <RealDropActiveAnimationClip>[
        RealDropActiveAnimationClip(
          GlossRealDropAnimationTrigger.parse(row['trigger']! as String),
          number(row['tick']),
        ),
      ],
    );
    final VectorCase wanted = objectOf(row['sample']);
    expect(sample.profileId, wanted['profileId']);
    expect(sample.visible, wanted['visible']);
    expect(sample.physics, wanted['physics']);
    expect(sample.lightLevel, wanted['lightLevel']);
    _expectPose(wanted, sample.glowArgb, <double>[
      ...<double>[sample.offsetX, sample.offsetY, sample.offsetZ],
      ...<double>[sample.rotationX, sample.rotationY, sample.rotationZ],
      ...<double>[sample.scaleX, sample.scaleY, sample.scaleZ],
    ]);
  });

  vectors('drop-script', (VectorCase row) {
    final RealDropScriptPlan plan = RealDropScriptPlan.compile(
      _look('{"script":${row['script']}}').script!,
    );
    expect(plan.isValid, isTrue);
    final VectorCase given = objectOf(row['context']);
    final RealDropScriptSample sample = plan.sample(
      RealDropScriptContext(
        t: number(given['t']),
        age: whole(given['age']),
        index: whole(given['index']),
        count: whole(given['count']),
        amount: whole(given['amount']),
        onGround: given['onGround']! as bool,
        settled: given['settled']! as bool,
        phase: given['phase']! as String,
        stateTime: number(given['stateTime']),
        impactSpeed: number(given['impactSpeed']),
        inWater: given['inWater']! as bool,
        inLava: given['inLava']! as bool,
        bounces: whole(given['bounces']),
        velocityX: number(given['velocityX']),
        velocityY: number(given['velocityY']),
        velocityZ: number(given['velocityZ']),
        height: number(given['height']),
        blockLight: whole(given['blockLight']),
        skyLight: whole(given['skyLight']),
        random: number(given['random']),
        material: given['material']! as String,
        kind: _kind(given),
      ),
    );
    final VectorCase wanted = objectOf(row['sample']);
    expect(sample.visible, wanted['visible']);
    _expectPose(wanted, sample.glowArgb, <double>[
      ...<double>[sample.offsetX, sample.offsetY, sample.offsetZ],
      ...<double>[sample.rotationX, sample.rotationY, sample.rotationZ],
      ...<double>[sample.scaleX, sample.scaleY, sample.scaleZ],
    ]);
  });

  vectors('drop-looks', (VectorCase row) {
    expect(
      glossResolveRealDropVariantId(
            GlossRealDropSettingsDoc.fromJson(row['document']),
            viewer(number(row['health'])),
          ) ??
          '',
      row['look'],
    );
  });
}

void _expectPose(VectorCase wanted, int glow, List<double> pose) {
  expect(glow, whole(wanted['glowArgb']).toUnsigned(32));
  expect(
    pose,
    nearAll(<Object?>[
      for (final String part in <String>['offset', 'rotation', 'scale'])
        for (final String axis in <String>['X', 'Y', 'Z']) wanted['$part$axis'],
    ]),
  );
}

List<Object?> _xyz(Object? value) => value is List<Object?>
    ? value
    : <Object?>[
        for (final String axis in 'xyz'.split('')) objectOf(value)[axis],
      ];
