import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/kinds/damage_indicators/damage_indicators_spec.dart';
import 'package:gloss_editor/kinds/entity_overlays/target.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'world_reading.dart';

Future<ScreenDriver> _open({
  double width = 1440,
  bool touch = false,
  EditorMode? mode,
}) async {
  final ScreenDriver screen = await openKind(
    WorkspaceDocKind.damageIndicators,
    width: width,
    touch: touch,
    mode: mode,
    // The tests move the clock themselves, from the first picture on.
    stands: true,
  );
  await screen.settle();
  return screen;
}

const PartRef _damage = PartRef('events', 'damage');
const PartRef _healing = PartRef('events', 'healing');

void main() {
  test('a hit turns the creature red and sends a number up', () async {
    final ScreenDriver screen = await _open();
    await screen.seek(3);
    expect(screen.lines('number-0'), <String>['7']);
    expect(screen.figure('target')!.hurt, isTrue);
    // It starts at the feet, as the plugin does, and not at the middle.
    final double before = screen.written('number-0')!.place.y;
    expect(before, inInclusiveRange(.6, 1));

    await screen.seek(20);
    expect(screen.written('number-0')!.place.y, greaterThan(before));
    expect(screen.figure('target')!.hurt, isFalse);
    // Late in its life it fades and has shrunk.
    await screen.seek(55);
    final WorldText late = screen.written('number-0')!;
    expect(late.opacity, lessThan(1));
    expect(late.transform!.axisX.length, lessThan(.9));
    screen.page.mustBeSound();
  });

  test('the format takes the cause and both names', () async {
    final ScreenDriver screen = await _open();
    await screen.write(
      'damage.presentation.format',
      '{amount} {cause}, {source} on {target}',
    );
    await screen.seek(3);
    expect(screen.lines('number-0'), <String>[
      '7 Entity Attack, Cyberpwn on Training Dummy',
    ]);
  });

  test('it rests where the number is well seen', () async {
    final ScreenDriver screen = await _open();
    // The run is over, and the picture is one of its middle.
    expect(screen.session.playback.playing, isFalse);
    expect(screen.lines('number-0'), <String>['7']);
    expect(screen.written('number-0')!.opacity, 1);
  });

  test('the stage plays the part that is open', () async {
    final ScreenDriver screen = await _open();
    expect(screen.shows('Damage'), isTrue);
    await screen.openPart(_healing);
    await screen.write('healing.presentation.format', '&a+{amount}');
    await screen.seek(3);
    expect(screen.lines('number-0'), <String>['+7']);
    expect(screen.figure('target')!.hurt, isFalse);

    await screen.addPart('looks', within: _healing);
    await screen.write('healing.variants[0].presentation.format', 'Big');
    expect(screen.lines('number-0'), <String>['Big']);
    expect(screen.value('damage.variants'), isEmpty);
    // Its condition asks for ten.
    await screen.openPart(_healing);
    expect(screen.lines('number-0'), <String>['+7']);
    await screen.own(DamageIndicatorsSpec.amount, 12.0);
    expect(screen.lines('number-0'), <String>['Big']);
  });

  test('path and spin are the ones of the file', () async {
    final ScreenDriver screen = await _open();
    await screen.openPart(_damage);
    await screen.edit('Spin', '90');
    await screen.edit('Horizontal speed', '0');
    await screen.edit('Vertical speed', '2');
    await screen.edit('Vertical acceleration', '0');
    await screen.write('damage.presentation.motion.endScale', 1);
    double turned() {
      final Vector3 right = screen.written('number-0')!.transform!.axisX;
      return math.atan2(right.y, right.x) * 180 / math.pi;
    }

    await screen.seek(10);
    final double before = screen.written('number-0')!.place.y;
    final double from = turned();
    await screen.seek(30);
    expect(screen.written('number-0')!.place.y, closeTo(before + 2, .001));
    expect((turned() - from).abs() % 360, closeTo(90, .001));

    await screen.edit('Horizontal speed', '17');
    expect(screen.value('damage.presentation.motion.horizontalSpeed'), 0);
  });

  test('another roll flies another way', () async {
    final ScreenDriver screen = await _open();
    Vector3 flown() => screen.written('number-0')!.place;
    await screen.seek(20);
    final Vector3 first = flown();
    screen.page.run(screen.session.playback.roll);
    await screen.seek(20);
    expect((flown() - first).length, greaterThan(.05));
    screen.page.run(screen.session.playback.again);
    expect(screen.session.playback.playing, isTrue);
  });

  test('a press on the creature hits it, the second button heals it', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    // The run goes by the clock of the machine. Two hits within two ticks
    // would be one number.
    Future<void> later() =>
        Future<void>.delayed(const Duration(milliseconds: 160));
    expect(screen.all('number-'), hasLength(1));
    await screen.pressOn('target');
    expect(screen.session.playback.playing, isTrue);
    await later();
    await screen.pressOn('target');
    await later();
    await screen.pressOn('target', second: true);
    // Healing is told from a potion, a hit from its red.
    expect(screen.all('spark-'), hasLength(1));
    await screen.seek(screen.session.playback.length! - 30);
    expect(
      <int>[
        for (int number = 0; number < 3; number++)
          screen.written('number-$number')!.rows.single.single.colour,
      ],
      <int>[0xFFFF5555, 0xFFFF5555, 0xFF55FF55],
    );
  });

  test('hits within the aggregation are one number', () async {
    final ScreenDriver screen = await _open();
    await screen.write('limits.aggregationTicks', 20);
    await screen.see();
    // The first starts a run, the second joins it.
    await screen.pressOn('target');
    await screen.pressOn('target');
    await screen.seek(21);
    expect(screen.all('number-'), hasLength(1));
    expect(screen.lines('number-0'), <String>['14']);
  });

  test('a critical hit has stars, a healing has hearts', () async {
    final ScreenDriver screen = await _open();
    expect(screen.all('spark-'), isEmpty);
    await screen.own(DamageIndicatorsSpec.critical, true);
    final ParticleSource stars = screen.all('spark-').single as ParticleSource;
    expect(stars.type, 'crit');
    expect(stars.births(0), isNotEmpty);
    expect(stars.births(9), isEmpty);
    await screen.openPart(_healing);
    expect((screen.all('spark-').single as ParticleSource).type, 'heart');
    await screen.see();
    await screen.own(targetRow, 'cow');
    expect(screen.figure('target')!.parts.first.texture, 'cow');
  });

  test('what hides the number is said', () async {
    final ScreenDriver screen = await _open();
    await screen.write('audience.when', "inGroup('viewer', 'vip')");
    expect(
      screen.shows('The viewer condition does not match this sample.'),
      isTrue,
    );
    await screen.undo();
    await screen.write('damage.when', 'event.amount > 10');
    expect(
      screen.shows('The event condition does not match this sample.'),
      isTrue,
    );
    await screen.own(DamageIndicatorsSpec.amount, 11.0);
    expect(screen.lines('number-0'), <String>['11']);
    await screen.write('show', false);
    expect(
      screen.shows('The show condition is false for this sample.'),
      isTrue,
    );
  });

  test('the open part has its way in the picture, to pull at', () async {
    final ScreenDriver screen = await _open();
    // Only while a part is open, and never while the run goes.
    expect(screen.all('way/'), isEmpty);
    await screen.openPart(_damage);
    await screen.write('damage.presentation.motion', <String, Object?>{
      'horizontalSpeed': 1,
      'verticalSpeed': 1,
      'verticalAcceleration': 0,
      'endScale': 1,
    });
    await screen.see();
    expect(screen.thing('way/path'), isNotNull);
    screen.page.run(screen.session.playback.again);
    expect(screen.all('way/'), isEmpty);
    await screen.seek(20);

    final List<Object?> before =
        screen.value('damage.presentation.offset')! as List<Object?>;
    await screen.pull('way/start', y: -40);
    final List<Object?> after =
        screen.value('damage.presentation.offset')! as List<Object?>;
    expect(after[1]! as num, greaterThan(before[1]! as num));
    expect(after, isNot(before));
    await screen.undo();
    expect(screen.value('damage.presentation.offset'), before);

    await screen.pull('way/speed', y: -40);
    expect(
      screen.value('damage.presentation.motion.verticalSpeed')! as num,
      greaterThan(1),
    );
    await screen.undo();
    await screen.pull('way/fall', y: 60);
    expect(
      screen.value('damage.presentation.motion.verticalAcceleration')! as num,
      lessThan(0),
    );
    await screen.pull('way/startScale', x: 30, y: -30);
    expect(
      screen.value('damage.presentation.transform.startScale')! as num,
      greaterThan(1),
    );
  });

  test('a look is pulled alone', () async {
    final ScreenDriver screen = await _open();
    await screen.openPart(_healing);
    await screen.addPart('looks', within: _healing);
    await screen.see();
    final Object? shared = screen.value('healing.presentation');
    await screen.pull('way/speed', y: -40);
    expect(screen.value('healing.presentation'), shared);
    expect(
      screen.value('healing.variants[0].presentation.motion'),
      isNot((shared! as Map<String, Object?>)['motion']),
    );
  });

  test('rare limits are in Advanced', () async {
    final ScreenDriver simple = await _open(mode: EditorMode.simple);
    expect(simple.shows('Maximum per second'), isTrue);
    expect(simple.shows('Maximum pending samples'), isFalse);
    expect(simple.shows('Aggregation ticks'), isFalse);
  });

  test('a limit changes alone and stays within its bounds', () async {
    final ScreenDriver screen = await _open();
    final Object? damage = screen.value('damage');
    await screen.edit('Aggregation ticks', '8');
    await screen.edit('Maximum pending samples', '48');
    await screen.type('Maximum pending samples', '99999');
    expect(screen.shows('At most'), isTrue);
    await screen.leave();
    expect(screen.value('limits.aggregationTicks'), 8);
    expect(screen.value('limits.maxPendingSamples'), 48);
    expect(screen.value('damage'), damage);
  });

  test('on a phone', () async {
    final ScreenDriver screen = await _open(width: 390, touch: true);
    await screen.openPart(_damage);
    await screen.press('Properties');
    await screen.edit('Text format', '&4-{amount}');
    expect(screen.value('damage.presentation.format'), '&4-{amount}');
    screen.page.mustBeSound();
  });
}
