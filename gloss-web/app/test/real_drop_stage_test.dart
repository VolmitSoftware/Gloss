/// The drop stage's timeline: one dropped stack from throw to settle.
library;

import 'dart:convert';
import 'dart:io';

import 'package:gloss_editor/config/gloss_templates.dart';
import 'package:gloss_editor/config/showcase_flavor.dart';
import 'package:gloss_editor/logic/drops/drop_engine.dart';
import 'package:gloss_editor/logic/drops/drop_life.dart';
import 'package:gloss_editor/logic/real_drop_model.dart';
import 'package:gloss_editor/logic/real_drop_stage.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:test/test.dart';

ShowcaseDrop _drop(String material) =>
    showcaseDrops.firstWhere((ShowcaseDrop drop) => drop.material == material);

void main() {
  test('every sample stack names a material the sprite catalog ships', () {
    final Map<String, dynamic> catalog = jsonDecode(
      File('../web/web/assets/catalog/items.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final Set<String> textured = <String>{
      for (final dynamic entry in catalog['materials'] as List<dynamic>)
        if ((entry as Map<String, dynamic>)['texture'] is String)
          entry['key'] as String,
    };
    for (final ShowcaseDrop drop in showcaseDrops) {
      expect(
        drop.material,
        drop.material.toLowerCase(),
        reason: 'registry keys are lower case',
      );
      expect(
        textured,
        contains(drop.material),
        reason:
            '${drop.material} has no sprite, so the stage would draw the '
            'missing-texture tile for it',
      );
      expect(drop.amount, greaterThan(0));
      expect(drop.amount, lessThanOrEqualTo(3));
      expect(drop.amount, lessThanOrEqualTo(drop.maxStackSize));
    }
  });

  test('the sample table covers all three model families', () {
    final Set<DropModelKind> kinds = <DropModelKind>{
      for (final ShowcaseDrop drop in showcaseDrops)
        realDropModelKind(drop.registryName, block: drop.block),
    };
    expect(kinds, hasLength(DropModelKind.values.length));
  });

  DropStageTimeline throwOf(
    String material, {
    GlossRealDropSettingsDoc? doc,
    bool water = false,
    double ledge = 0,
    int roll = 0,
  }) => DropStageTimeline(
    doc ?? buildDefaultGlossRealDrops(),
    _drop(material),
    environment: DropStageEnvironment(water: water, ledge: ledge),
    roll: roll,
  );

  test('from a ledge a stack falls further and still comes to rest', () {
    final DropStageTimeline stage = throwOf('cobblestone', ledge: 1);
    expect(stage.frameAt(0).carrierY, dropThrowHeight + 1);
    expect(stage.frameAt(stage.cycleMs - 50).carrierY, 0);
    expect(
      stage.frameAt(stage.cycleMs - 50).carrierZ,
      greaterThan(throwOf('cobblestone').frameAt(5000).carrierZ),
    );
  });

  test('each roll is another throw, and the same one every time', () {
    List<double> rest(int roll) {
      final DropStageTimeline stage = throwOf('cobblestone', roll: roll);
      final DropStageFrame frame = stage.frameAt(stage.cycleMs - 50);
      return <double>[frame.carrierZ, ...frame.visuals.first.rotation.m];
    }

    expect(rest(2), rest(2));
    expect(rest(2), isNot(rest(3)));
    // A hand throws up to a tenth of a block per tick higher or lower.
    for (int roll = 1; roll < 40; roll++) {
      expect(rest(roll).first, inInclusiveRange(2, 5));
    }
  });

  test('a stack flies from the player to the place of rest', () {
    final DropStageTimeline stage = throwOf('cobblestone');
    expect(stage.frameAt(0).carrierZ, 0);
    expect(stage.frameAt(0).carrierY, dropThrowHeight);
    expect(
      stage.frameAt(stage.cycleMs - 50).carrierZ,
      closeTo(dropStageThrowBlocks, .05),
    );
    double before = 0;
    for (int ms = 0; ms < stage.cycleMs; ms += 23) {
      final double forward = stage.frameAt(ms).carrierZ;
      expect(forward, greaterThanOrEqualTo(before), reason: 'at $ms ms');
      before = forward;
    }
  });

  test('a stack rolls and settles where it lands, without a bounce', () {
    final DropStageTimeline stage = throwOf('cherry_log');
    final List<DropAnimationPhase> phases = <DropAnimationPhase>[];
    for (int ms = 0; ms < stage.cycleMs; ms += 25) {
      final DropStageFrame frame = stage.frameAt(ms);
      if (phases.isEmpty || phases.last != frame.phase) phases.add(frame.phase);
      expect(frame.bounces, 0);
    }
    expect(phases, <DropAnimationPhase>[
      DropAnimationPhase.airborne,
      DropAnimationPhase.rolling,
      DropAnimationPhase.settling,
      DropAnimationPhase.settled,
    ]);

    final DropStageFrame rest = stage.frameAt(stage.cycleMs - 50);
    expect(rest.grounded, isTrue);
    expect(rest.carrierY, 0);
    expect(
      rest.visuals.first.rotation.m,
      stage.frameAt(stage.cycleMs - 100).visuals.first.rotation.m,
    );
    expect(
      stage.frameAt(300).visuals.first.rotation.m,
      isNot(stage.frameAt(400).visuals.first.rotation.m),
    );
  });

  test('a block at rest lies flat on one of its sides', () {
    final DropStageTimeline stage = throwOf('cobblestone');
    final DropStageFrame rest = stage.frameAt(stage.cycleMs - 50);
    final DropRotation rotation = rest.visuals.first.rotation;
    expect(
      rotation.difference(realDropFaceAlignedRotation(rotation)),
      lessThan(1e-6),
    );
    expect(rest.visuals.first.y, closeTo(rest.modelScale * 0.5, 1e-6));
  });

  test('a throw is the same every time', () {
    final DropStageTimeline first = throwOf('feather');
    final DropStageTimeline second = throwOf('feather');
    for (final int ms in <int>[0, 250, 900, 1800, 3300]) {
      final DropStageFrame frame = first.frameAt(ms);
      for (final DropStageFrame other in <DropStageFrame>[
        second.frameAt(ms),
        first.frameAt(ms + first.cycleMs),
      ]) {
        expect(other.visuals.first.rotation.m, frame.visuals.first.rotation.m);
        expect(other.carrierY, frame.carrierY);
        expect(other.carrierZ, frame.carrierZ);
      }
    }
  });

  test('the client moves the model between two polls', () {
    final GlossRealDropSettingsDoc doc = buildDefaultGlossRealDrops();
    doc.presentation.limits.updateIntervalTicks = 10;
    final DropStageTimeline stage = throwOf('cobblestone', doc: doc);
    // The item falls the first ten ticks, and is seen at its start until the
    // server tells where it went.
    expect(stage.frameAt(450).carrierY, dropThrowHeight);
    final double told = stage.frameAt(500).poll.y;
    expect(told, lessThan(dropThrowHeight));
    expect(stage.frameAt(500).carrierY, dropThrowHeight);
    expect(
      stage.frameAt(750).carrierY,
      closeTo((dropThrowHeight + told) / 2, 1e-9),
    );
    // A pose begins with its second tick.
    final DropStageVisual start = stage.frameAt(450).visuals.first;
    final DropStageVisual end = stage.frameAt(950).visuals.first;
    expect(
      start.rotation.difference(stage.frameAt(500).visuals.first.rotation) /
          start.rotation.difference(end.rotation),
      closeTo(.1, 1e-3),
    );
  });

  test('the document decides how many displays a stack grows', () {
    final GlossRealDropSettingsDoc doc = buildDefaultGlossRealDrops();
    expect(
      DropStageTimeline(doc, _drop('sea_lantern')).frameAt(0).visuals.length,
      2,
    );
    expect(DropStageTimeline(doc, _drop('cake')).frameAt(0).visuals.length, 1);

    doc.presentation.limits.maxVisualsPerStack = 5;
    expect(
      DropStageTimeline(doc, _drop('sea_lantern')).frameAt(0).visuals.length,
      2,
    );
    doc.presentation.limits.maxVisualsPerStack = 1;
    expect(
      DropStageTimeline(doc, _drop('sea_lantern')).frameAt(0).visuals.length,
      1,
    );
  });

  test('without the tumble a stack flies without turning', () {
    final GlossRealDropSettingsDoc doc = buildDefaultGlossRealDrops();
    doc.presentation.motion.tumble = false;
    expect(
      throwOf('cherry_log', doc: doc).frameAt(400).visuals.first.rotation.m,
      DropRotation.identity.m,
    );
  });

  test('a single item still renders its count, as the server does', () {
    final GlossRealDropSettingsDoc doc = buildDefaultGlossRealDrops();
    expect(
      DropStageTimeline(doc, _drop('cobblestone')).label,
      '&71x ${_drop('cobblestone').displayName}',
    );
  });

  test('multi-item labels use the shipped format and item names', () {
    final GlossRealDropSettingsDoc doc = buildDefaultGlossRealDrops();
    expect(
      DropStageTimeline(doc, _drop('cookie')).label,
      '&73x ${_drop('cookie').displayName}',
    );
    expect(
      DropStageTimeline(doc, _drop('diamond_pickaxe')).label,
      '&71x ${_drop('diamond_pickaxe').displayName}',
    );
  });

  test('the selected presentation decides the label text', () {
    final GlossRealDropSettingsDoc doc = buildDefaultGlossRealDrops();
    doc.presentation.labels.useItemDisplayNames = false;
    doc.presentation.labels.format = '{type} &8({count})';
    doc.presentation.labels.names['cobblestone '] = '&fCobble';
    expect(
      DropStageTimeline(doc, _drop('cobblestone')).label,
      '&fCobble &8(1)',
    );
    expect(DropStageTimeline(doc, _drop('oak_slab')).label, 'Oak Slab &8(2)');
  });

  test(
    'item display names replace the type by default with an explicit opt-out',
    () {
      final GlossRealDropSettingsDoc doc = buildDefaultGlossRealDrops();
      final ShowcaseDrop drop = _drop('diamond_pickaxe');
      doc.presentation.labels.names['DIAMOND_PICKAXE'] = 'Pick';
      final DropStageTimeline renamed = DropStageTimeline(doc, drop);
      expect(renamed.label, '&71x ${drop.displayName}');
      doc.presentation.labels.useItemDisplayNames = false;
      final DropStageTimeline material = DropStageTimeline(doc, drop);
      expect(material.label, '&71x Pick');
    },
  );

  test('the scale family and ground clearance follow the material', () {
    final GlossRealDropSettingsDoc doc = buildDefaultGlossRealDrops();
    final DropStageFrame cube = DropStageTimeline(
      doc,
      _drop('cherry_log'),
    ).frameAt(0);
    final DropStageFrame flat = DropStageTimeline(
      doc,
      _drop('feather'),
    ).frameAt(0);
    final DropStageFrame thin = DropStageTimeline(
      doc,
      _drop('oak_slab'),
    ).frameAt(0);
    expect(cube.modelScale, doc.presentation.scale.defaultScale);
    expect(flat.modelScale, doc.presentation.scale.flatItems);
    expect(thin.modelScale, doc.presentation.scale.thinBlocks);

    // Every placed block model lifts by its rotated model bounds.
    final DropStageTimeline cubeStage = DropStageTimeline(
      doc,
      _drop('cherry_log'),
    );
    expect(
      cubeStage.frameAt(cubeStage.cycleMs - 200).visuals.first.y,
      greaterThan(0),
    );
    final DropStageTimeline slabStage = DropStageTimeline(
      doc,
      _drop('oak_slab'),
    );
    expect(
      slabStage.frameAt(slabStage.cycleMs - 200).visuals.first.y,
      closeTo(0.225, 1e-9),
    );
  });

  test('every sample stack plays a whole cycle without a bad number', () {
    final GlossRealDropSettingsDoc doc = buildDefaultGlossRealDrops();
    for (final ShowcaseDrop drop in showcaseDrops) {
      final DropStageTimeline stage = DropStageTimeline(doc, drop);
      expect(stage.cycleMs, greaterThan(1000), reason: drop.material);
      for (int ms = 0; ms < stage.cycleMs; ms += 137) {
        final DropStageFrame frame = stage.frameAt(ms);
        expect(frame.carrierY.isFinite, isTrue, reason: '${drop.material} $ms');
        expect(frame.carrierY, greaterThanOrEqualTo(0));
        expect(frame.visuals, isNotEmpty);
        expect(frame.carrierZ.isFinite, isTrue, reason: '${drop.material} $ms');
        expect(frame.carrierZ, greaterThanOrEqualTo(0));
        for (final DropStageVisual visual in frame.visuals) {
          expect(visual.scale, greaterThan(0));
          expect(visual.y.isFinite, isTrue);
          expect(
            visual.rotation.m.every((double value) => value.isFinite),
            isTrue,
            reason: '${drop.material} $ms',
          );
        }
      }
    }
  });

  group('the script layer rides on top of the presentation', () {
    /// A document with the script switched on and one field set. Everything
    /// else in the block stays neutral, which is what makes the assertions
    /// below about that one field.
    GlossRealDropSettingsDoc scripted(
      void Function(GlossRealDropScript s) set,
    ) {
      final GlossRealDropSettingsDoc doc = buildDefaultGlossRealDrops();
      final GlossRealDropScript script = doc.presentation.script!
        ..enabled = true;
      set(script);
      return doc;
    }

    /// The moment mid-flight every assertion here reads, chosen once so a
    /// scripted frame and its unscripted twin are the same instant.
    const int midFlight = 400;

    test('off, the stage is exactly what it was before the block existed', () {
      final GlossRealDropSettingsDoc doc = buildDefaultGlossRealDrops();
      final DropStageTimeline stage = DropStageTimeline(
        doc,
        _drop('cobblestone'),
      );
      expect(stage.scriptActive, isFalse);
      final DropStageFrame frame = stage.frameAt(midFlight);
      expect(frame.scriptFailures, isEmpty);
      for (final DropStageVisual visual in frame.visuals) {
        expect(visual.scaleX, 1);
        expect(visual.scaleY, 1);
        expect(visual.scaleZ, 1);
        expect(visual.glowArgb, 0);
        expect(visual.visible, isTrue);
      }
    });

    test('offset adds to the model offset rather than replacing it', () {
      final DropStageTimeline plain = DropStageTimeline(
        buildDefaultGlossRealDrops(),
        _drop('cobblestone'),
      );
      final DropStageTimeline lifted = DropStageTimeline(
        scripted((GlossRealDropScript s) => s.offset.y = '0.5'),
        _drop('cobblestone'),
      );
      final List<DropStageVisual> before = plain.frameAt(midFlight).visuals;
      final List<DropStageVisual> after = lifted.frameAt(midFlight).visuals;
      expect(after, hasLength(before.length));
      for (int index = 0; index < before.length; index++) {
        expect(after[index].y, closeTo(before[index].y + 0.5, 1e-9));
        expect(after[index].x, closeTo(before[index].x, 1e-9));
      }
    });

    test('index reaches the script, so a stack can fan out', () {
      final DropStageTimeline stage = DropStageTimeline(
        scripted((GlossRealDropScript s) => s.offset.x = 'index * 0.25'),
        _drop('sea_lantern'),
      );
      final List<DropStageVisual> visuals = stage.frameAt(midFlight).visuals;
      expect(visuals.length, greaterThan(1));
      final DropStageTimeline plain = DropStageTimeline(
        buildDefaultGlossRealDrops(),
        _drop('sea_lantern'),
      );
      final List<DropStageVisual> before = plain.frameAt(midFlight).visuals;
      for (int index = 0; index < visuals.length; index++) {
        expect(
          visuals[index].x,
          closeTo(before[index].x + index * 0.25, 1e-9),
          reason: 'display $index',
        );
      }
    });

    test('scale multiplies the family, per axis, and leaves it readable', () {
      final DropStageTimeline stage = DropStageTimeline(
        scripted((GlossRealDropScript s) {
          s.scale.x = '2';
          s.scale.y = '0.5';
        }),
        _drop('cobblestone'),
      );
      final DropStageVisual visual = stage.frameAt(midFlight).visuals.first;
      expect(visual.scale, stage.modelScale, reason: 'the family is untouched');
      expect(visual.scaleX, 2);
      expect(visual.scaleY, 0.5);
      expect(visual.scaleZ, 1);
    });

    test('rotation composes onto the pose instead of replacing it', () {
      final DropStageTimeline plain = DropStageTimeline(
        buildDefaultGlossRealDrops(),
        _drop('cobblestone'),
      );
      final DropStageTimeline turned = DropStageTimeline(
        scripted((GlossRealDropScript s) => s.rotation.y = '90'),
        _drop('cobblestone'),
      );
      expect(
        turned.frameAt(midFlight).visuals.first.rotation.cssMatrix3d(),
        isNot(plain.frameAt(midFlight).visuals.first.rotation.cssMatrix3d()),
      );
      // Still tumbling underneath: two moments differ from each other, which
      // they would not if the script had overwritten the pose with a constant.
      expect(
        turned.frameAt(300).visuals.first.rotation.cssMatrix3d(),
        isNot(turned.frameAt(600).visuals.first.rotation.cssMatrix3d()),
      );
    });

    test('a scripted tilt is corrected for, not left sinking into the floor', () {
      final DropStageTimeline flat = DropStageTimeline(
        buildDefaultGlossRealDrops(),
        _drop('cobblestone'),
      );
      final DropStageTimeline tilted = DropStageTimeline(
        scripted((GlossRealDropScript s) => s.rotation.z = '45'),
        _drop('cobblestone'),
      );
      final int settledMs = flat.cycleMs - 200;
      expect(flat.frameAt(settledMs).settled, isTrue);
      expect(
        tilted.frameAt(settledMs).visuals.first.y,
        greaterThan(flat.frameAt(settledMs).visuals.first.y),
        reason:
            'a cube stood on its corner is taller, so the clearance recomputed '
            'from the final pose has to lift it further',
      );
    });

    test('glow and visible reach the display', () {
      final DropStageTimeline glowing = DropStageTimeline(
        scripted((GlossRealDropScript s) => s.glow = '#FFAA55'),
        _drop('sea_lantern'),
      );
      expect(glowing.frameAt(midFlight).visuals.first.glowArgb, 0xFFFFAA55);

      final DropStageTimeline hidden = DropStageTimeline(
        scripted((GlossRealDropScript s) => s.visible = 'index > 0'),
        _drop('sea_lantern'),
      );
      final List<DropStageVisual> visuals = hidden.frameAt(midFlight).visuals;
      expect(visuals.first.visible, isFalse);
      expect(visuals.last.visible, isTrue);
    });

    test('a material test picks out the stack it names', () {
      final GlossRealDropSettingsDoc doc = scripted(
        (GlossRealDropScript s) =>
            s.glow = "materialMatches('*_PICKAXE') ? #FFCC66 : 0",
      );
      expect(
        DropStageTimeline(
          doc,
          _drop('diamond_pickaxe'),
        ).frameAt(midFlight).visuals.first.glowArgb,
        0xFFFFCC66,
      );
      expect(
        DropStageTimeline(
          doc,
          _drop('cobblestone'),
        ).frameAt(midFlight).visuals.first.glowArgb,
        0,
      );
    });

    test('a script the server would refuse never reaches the stage', () {
      final DropStageTimeline stage = DropStageTimeline(
        scripted((GlossRealDropScript s) => s.offset.y = 'sin(t'),
        _drop('cobblestone'),
      );
      expect(stage.scriptActive, isFalse);
      final DropStageFrame frame = stage.frameAt(midFlight);
      expect(frame.scriptFailures, isEmpty);
      expect(frame.visuals.first.scaleX, 1);
    });
  });

  group('what a script can read', () {
    test('inWater is true once the stack is in the water', () {
      final GlossRealDropSettingsDoc doc = buildDefaultGlossRealDrops();
      doc.presentation.script!
        ..enabled = true
        ..glow = 'inWater ? #3A8CBE : 0';
      for (final bool water in <bool>[false, true]) {
        final DropStageTimeline stage = throwOf(
          'cobblestone',
          doc: doc,
          water: water,
        );
        expect(stage.frameAt(0).visuals.first.glowArgb, 0);
        expect(
          stage.frameAt(1500).visuals.first.glowArgb,
          water ? 0xFF3A8CBE : 0,
        );
      }
    });

    test('random stays the same for one stack', () {
      final double random = throwOf('feather').random;
      expect(throwOf('feather').random, random);
      expect(random, inInclusiveRange(0, 1));
      expect(throwOf('cobblestone').random, isNot(random));
    });
  });

  group('physics', () {
    GlossRealDropSettingsDoc physical(
      void Function(GlossRealDropPhysics p) set,
    ) {
      final GlossRealDropSettingsDoc doc = buildDefaultGlossRealDrops();
      set(doc.presentation.physics!..enabled = true);
      return doc;
    }

    int landing(DropStageTimeline stage) {
      for (int ms = 0; ms < stage.cycleMs; ms += 50) {
        if (stage.frameAt(ms).grounded) return ms;
      }
      return stage.cycleMs;
    }

    test('gravity changes when a stack lands', () {
      final int normal = landing(throwOf('cobblestone'));
      int withGravity(double times) => landing(
        throwOf(
          'cobblestone',
          doc: physical(
            (GlossRealDropPhysics p) => p.gravityMultiplier = times,
          ),
        ),
      );
      expect(withGravity(3), lessThan(normal));
      expect(withGravity(.25), greaterThan(normal));
    });

    test('without gravity a stack never settles', () {
      final DropStageTimeline stage = throwOf(
        'cobblestone',
        doc: physical((GlossRealDropPhysics p) => p.gravityMultiplier = 0),
      );
      for (int ms = 0; ms < stage.cycleMs; ms += 211) {
        final DropStageFrame frame = stage.frameAt(ms);
        expect(frame.settled, isFalse, reason: '$ms ms');
        expect(frame.grounded, isFalse, reason: '$ms ms');
      }
    });

    test('a stack bounces only with a bounce', () {
      int bounces(double bounce) {
        final DropStageTimeline stage = throwOf(
          'cobblestone',
          doc: physical((GlossRealDropPhysics p) => p.bounce = bounce),
        );
        return stage.frameAt(stage.cycleMs - 50).bounces;
      }

      expect(bounces(0), 0);
      expect(bounces(.8), greaterThan(1));
    });

    test('a stack floats up in water', () {
      final DropStageTimeline stage = throwOf(
        'cobblestone',
        doc: physical((GlossRealDropPhysics p) {
          p
            ..waterBuoyancy = 0.35
            ..waterDrag = 0.12;
        }),
        water: true,
      );
      for (int ms = stage.cycleMs ~/ 2; ms < stage.cycleMs; ms += 50) {
        expect(stage.frameAt(ms).carrierY, greaterThan(.5));
        expect(stage.frameAt(ms).settled, isFalse);
      }
    });

    test('full drag in water stops a stack where it goes in', () {
      final DropStageTimeline stage = throwOf(
        'cobblestone',
        doc: physical((GlossRealDropPhysics p) => p.waterDrag = 1),
        water: true,
      );
      final double at = stage.frameAt(1500).carrierZ;
      expect(at, lessThan(dropStageThrowBlocks));
      expect(stage.frameAt(stage.cycleMs - 50).carrierZ, closeTo(at, .05));
    });
  });
}
