/// Chat bubbles over a player: how they wrap, stack, fly and shine.
library;

import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/stage/hud/hud_pack.dart';
import 'package:gloss_editor/stage/world_stage_view.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'world_reading.dart';

/// The stage stands, in the middle of the talk.
Future<ScreenDriver> _open({double width = 1440, bool touch = false}) async {
  final ScreenDriver screen = await openKind(
    WorkspaceDocKind.bubbleStyle,
    width: width,
    touch: touch,
    stands: true,
  );
  await screen.settle();
  return screen;
}

/// The last sentence of the talk starts here, in ticks.
const double _last = 72;

extension on ScreenDriver {
  Iterable<String> get _keys => things
      .map((StageThing thing) => thing.key)
      .where(RegExp(r'^bubble-\d+$').hasMatch);

  /// What the bubbles say, from the oldest one, which is on top.
  List<List<String>> get bubbles => <List<String>>[
    for (final String key in _keys) lines(key),
  ];

  /// The letters of [bubble] that the shine lies on.
  String lit(int bubble) => <String>[
    for (final List<TextRun> row in written('bubble-$bubble')!.rows)
      for (final TextRun run in row)
        if (run.colour == 0xFFFFFFFF) run.text,
  ].join();
}

void main() {
  test('a talk of three stands over the player', () async {
    final ScreenDriver screen = await _open();
    expect(screen.bubbles, hasLength(3));
    expect(screen.bubbles.first.first, startsWith('Magic_Psycho: '));
    expect(screen.bubbles.last.first, startsWith('Cyberpwn: '));
    // The oldest is on top, and the newest begins over the eyes.
    final List<double> heights = <double>[
      for (int one = 0; one < 3; one++) screen.written('bubble-$one')!.place.y,
    ];
    expect(heights[0], greaterThan(heights[1]));
    expect(heights[1], greaterThan(heights[2]));
    expect(heights[2], greaterThan(1.62));
    expect(screen.session.playback.marks, hasLength(3));
    screen.page.mustBeSound();
  });

  test('wrap, stack and overflow', () async {
    final ScreenDriver screen = await _open();
    final int rows = screen.bubbles.first.length;
    await screen.edit('Word wrap', '16');
    expect(screen.value('wordWrapChars'), 16);
    expect(screen.bubbles.first.length, greaterThan(rows));

    final double before = screen.written('bubble-0')!.place.y;
    await screen.edit('Stack distance', '0.5');
    expect(screen.written('bubble-0')!.place.y, greaterThan(before));

    await screen.edit('Bubbles per sender', '1');
    expect(screen.bubbles, hasLength(1));
    expect(screen.thing('bubble-2'), isNotNull);
    await screen.press('Reject new');
    expect(screen.value('overflow'), 'reject-new');
    expect(screen.thing('bubble-0'), isNotNull);

    await screen.edit('Lifetime', '1000');
    await screen.seek(30);
    expect(screen.bubbles, isEmpty);
    await screen.seek(40);
    expect(screen.thing('bubble-1'), isNotNull);
  });

  test('prefix and format', () async {
    final ScreenDriver screen = await _open();
    await screen.edit('Format', '[chat] {message}');
    expect(screen.bubbles.last.first, startsWith('[chat] Cyberpwn'));
    await screen.edit('Prefix', '&e* ');
    expect(screen.bubbles.last.first, startsWith('* [chat]'));
    expect(screen.written('bubble-2')!.rows.first.first.colour, 0xFFFFFF55);
  });

  test('ways to fly, and one of its own', () async {
    final ScreenDriver screen = await _open();
    WorldText first() => screen.written('bubble-0')!;
    await screen.seek(90);
    expect(first().opacity, 1);

    await screen.choose('Start from', 'Fade away');
    expect(screen.value('motion.opacity'), '1 - smoothstep(0.65, 1, t)');
    expect(first().opacity, lessThan(.5));

    await screen.choose('Start from', 'Arc + fall');
    // By then it has turned most of its half turn.
    final Vector3 right = first().transform!.axisX;
    expect(
      (math.atan2(right.y, right.x) * 180 / math.pi).abs(),
      greaterThan(90),
    );

    await screen.choose('Start from', 'Static');
    final double still = first().place.y;
    await screen.edit('Translation Y', '2');
    expect(first().place.y, closeTo(still + 2, 1e-6));
    screen.expectText('Custom');
  });

  test('the shine runs over the newest without building anything', () async {
    final ScreenDriver screen = await _open();
    // They build the stage when they come.
    await screen.until(() => screen.session.catalogs.loaded);
    // 400 ms after a message it sets off.
    await screen.seek(_last + 7);
    expect(screen.lit(2), isEmpty);
    await screen.seek(_last + 10);
    expect(screen.lit(2), hasLength(3));

    screen.forgetBuilds();
    final Set<String> seen = <String>{};
    for (double tick = _last + 10; tick < _last + 40; tick++) {
      screen.page.run(() => screen.session.playback.seek(tick));
      seen.add(screen.lit(2));
    }
    // The server sends the text every other tick.
    expect(seen.length, greaterThan(6));
    expect(screen.builds(WorldStageView), 0);
  });

  test('its width, and the way back to Gloss', () async {
    final ScreenDriver screen = await _open();
    await screen.seek(_last + 16);
    await screen.pressGroup('Shimmer');
    await screen.edit('Band width', '5');
    expect(screen.lit(2), hasLength(5));
    await screen.press('At spawn');
    expect(screen.lit(2), isEmpty);
    await screen.press('Original Gloss');
    expect(screen.value('shimmer.width'), 3);
    expect(screen.lit(2), hasLength(3));
  });

  test('a press lets him say the next sentence', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    // The talk is over, so another one begins with it.
    await screen.pressOn('player');
    expect(screen.session.playback.marks, hasLength(1));
    await screen.pressOn('player');
    expect(screen.session.playback.marks, hasLength(2));
    await screen.seek(8);
    expect(screen.bubbles, hasLength(2));
  });

  test('he says what is typed into the chat', () async {
    final ScreenDriver screen = await _open();
    // In front of him the lines would cover what they are about.
    expect(screen.chat, isEmpty);
    await screen.until(() => HudPack.of(screen.session.host).font != null);
    await screen.settle();
    await screen.type('Message', 'Hello there');
    await screen.key('Enter');
    await screen.seek(4);
    expect(screen.bubbles, <List<String>>[
      <String>['Hello there'],
    ]);
    await screen.press('Player');
    await screen.settle();
    expect(screen.chat, '<Builder> Hello there');
  });

  test('reads its text as often as the file says', () async {
    final ScreenDriver screen = await _open();
    await screen.write('format', '{{ time.ticks % 40 }}');
    await screen.write('refresh', <String, Object?>{'contentTicks': 40});
    for (final double tick in const <double>[3, 9, 22]) {
      await screen.seek(tick);
      expect(screen.lines('bubble-0').last, '0', reason: '$tick');
    }
  });

  test('sent over the ground, the bubble goes along or stays', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    Vector3 feet() => screen.figure('player')!.place.translation;
    final Vector3 home = feet();
    await screen.pressIn(home + const Vector3(1.2, 0, .4));
    await screen.seek(3);
    final Vector3 before = screen.written('bubble-0')!.place;
    expect((feet() - home).length, inInclusiveRange(.5, .8));
    await screen.seek(20);
    expect((feet() - home).length, closeTo(1.26, .05));
    final Vector3 after = screen.written('bubble-0')!.place;
    final bool follows = screen.value('followPlayer')! as bool;
    expect((after - before).x > .3, follows);
    await screen.write('followPlayer', !follows);
    expect((screen.written('bubble-0')!.place - before).x > .3, isNot(follows));
  });

  test('its place and the stack are pulled', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    expect(screen.all('bubble/'), isEmpty);
    await screen.pressGroup('Text');
    await screen.pressGroup('Text');
    await screen.pull('bubble/offset', y: -30);
    expect(
      (screen.value('offset')! as List<Object?>)[1]! as num,
      greaterThan(.3),
    );
    await screen.pressGroup('Stack');
    await screen.pressGroup('Stack');
    await screen.write('stackDistance', .26);
    await screen.pull('bubble/stack', y: -30);
    expect(screen.value('stackDistance')! as num, greaterThan(.26));

    await screen.pressOn('bubble-2');
    expect('${screen.session.ui.reveal?.path.text}', 'format');
  });

  test('from behind it is his own, which he does not see', () async {
    final ScreenDriver screen = await _open();
    expect(screen.lines('name'), <String>['Builder']);
    await screen.press('View');
    await screen.press('From behind');
    expect(screen.bubbles, isEmpty);
    expect(screen.shows('Not seen by the sender'), isTrue);
    await screen.write('hideOwn', false);
    expect(screen.bubbles, hasLength(3));
  });

  test('a box, a hidden document and a select rule', () async {
    final ScreenDriver screen = await _open();
    await screen.write('box', <String, Object?>{
      'enabled': true,
      'padding': 4,
      'borderWidth': 1,
      'backgroundArgb': '#FF112233',
      'borderArgb': '#FFAABBCC',
    });
    expect((screen.all('bubble-2/box-').first as WorldText).plate, 0xFF112233);

    await screen.write('show', false);
    expect(screen.bubbles, isEmpty);
    screen.expectText('The show condition is false for this sample.');

    await screen.pressGroup('Selection');
    expect(screen.control('Priority'), isNull);
    await screen.press('Select rule');
    expect(screen.value('select.when'), "viewer.world == 'world'");
    await screen.edit('Priority', '7');
    expect(screen.value('select.priority'), 7);
    await screen.press('Select rule');
    expect(screen.value('select'), isNull);
  });

  test('on a phone', () async {
    final ScreenDriver screen = await _open(width: 390, touch: true);
    expect(screen.bubbles, hasLength(3));
    screen.page.mustBeSound();
  });
}
