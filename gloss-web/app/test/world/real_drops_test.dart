import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/kinds/real_drops/real_drops_spec.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/stage/playback.dart';
import 'package:gloss_editor/stage/world_meadow.dart';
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
    WorkspaceDocKind.realDrops,
    width: width,
    touch: touch,
    mode: mode,
    // The tests move the clock themselves, from the first picture on.
    stands: true,
  );
  await screen.settle();
  return screen;
}

const String _animation = 'presentation.animation';
const String _clip = '$_animation.profiles[0].clips[0]';

/// How far from the thrower the stack is, who looks to the east.
double _along(ScreenDriver screen) => screen.written('drop-label')!.place.x;

Vector3 _feet(ScreenDriver screen) =>
    screen.figure('player')!.place.apply(Vector3.zero);

extension on ScreenDriver {
  void throwAgain() => page.run(session.playback.roll);
}

void main() {
  test('a stack is thrown, lands and rests', () async {
    final ScreenDriver screen = await _open();
    await screen.own(RealDropsSpec.item, 'cobblestone');
    expect(screen.lines('drop-label'), <String>['64x Cobblestone']);
    final double thrown = _along(screen);
    await screen.seek(20);
    final double flown = _along(screen);
    expect(flown, greaterThan(thrown));
    await screen.seek(80);
    final double rests = _along(screen);
    await screen.seek(84);
    expect(_along(screen), rests);

    screen.throwAgain();
    await screen.seek(0);
    expect(_along(screen), lessThan(rests));
    screen.page.mustBeSound();
  });

  test('a press on the thrower throws the next one', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    await screen.seek(60);
    String kind() => screen.lines('drop-label').single.split('x ').last;
    final String before = kind();
    await screen.pressOn('player');
    expect(kind(), isNot(before));
    expect(screen.session.playback.tick, lessThan(5));
  });

  test('another roll keeps the item that comes in turn', () async {
    final ScreenDriver screen = await _open();
    final String before = screen.lines('drop-label').single;
    for (int roll = 0; roll < 4; roll++) {
      screen.throwAgain();
      await screen.settle();
      expect(screen.lines('drop-label').single, before);
    }
  });

  test('without an item three kinds come in turn', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    String kind() => screen.lines('drop-label').single.split('x ').last;
    final Set<String> seen = <String>{};
    for (int thrown = 0; thrown < 6; thrown++) {
      seen.add(kind());
      await screen.pressOn('player');
    }
    expect(seen, hasLength(3));

    await screen.press('Next item');
    final String first = kind();
    await screen.press('Next item');
    expect(kind(), isNot(first));
  });

  test('the size of a stack and its limit set the models', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    await screen.own(RealDropsSpec.item, 'cobblestone');
    int models() => screen.things
        .where((StageThing it) => RegExp(r'^drop-\d$').hasMatch(it.key))
        .length;
    expect(models(), 3);
    await screen.edit('Models per stack', '5');
    expect(models(), 5);
    await screen.edit('Models per stack', '9');
    expect(screen.value('presentation.limits.maxVisualsPerStack'), 5);
    await screen.own(RealDropsSpec.amount, 1.0);
    expect(models(), 1);
    expect(screen.lines('drop-label'), <String>['1x Cobblestone']);
    // One pearl stack is sixteen, whatever the sample says.
    await screen.own(RealDropsSpec.amount, 64.0);
    await screen.own(RealDropsSpec.item, 'ender_pearl');
    expect(screen.lines('drop-label'), <String>['16x Ender Pearl']);
  });

  test('names come from the label, the names and the item', () async {
    final ScreenDriver screen = await _open();
    await screen.own(RealDropsSpec.item, 'cobblestone');
    await screen.write('presentation.labels.names', <String, Object?>{
      'COBBLESTONE': 'Rubble',
    });
    expect(screen.lines('drop-label'), <String>['64x Rubble']);
    await screen.own(RealDropsSpec.customName, 'My stone');
    expect(screen.lines('drop-label').single, isNot(contains('My stone')));
    await screen.pressGroup('Labels');
    await screen.press('Use item display names');
    expect(screen.lines('drop-label'), <String>['64x My stone']);

    await screen.edit('Format', '{type}');
    expect(screen.lines('drop-label'), <String>['My stone']);
    await screen.press('Enabled');
    expect(screen.written('drop-label'), isNull);
  });

  test('a bundle says what is in it', () async {
    final ScreenDriver screen = await _open();
    await screen.own(RealDropsSpec.item, 'bundle');
    expect(screen.lines('drop-label').length, greaterThan(1));
    expect(screen.lines('drop-label').join('\n'), contains('40x Cobblestone'));
  });

  test('what hides the drop is said', () async {
    final ScreenDriver screen = await _open();
    await screen.own(RealDropsSpec.item, 'bedrock');
    expect(screen.shows('Hidden by "Material blacklist".'), isTrue);
    expect(screen.written('drop-label'), isNull);
    expect(screen.figure('player'), isNotNull);
    await screen.own(RealDropsSpec.item, 'cobblestone');
    expect(screen.written('drop-label'), isNotNull);

    await screen.write('presentation.filters.disabledWorlds', <Object?>[
      screen.session.sample.world.toUpperCase(),
    ]);
    expect(screen.shows('Hidden by "Disabled worlds".'), isTrue);
    await screen.undo();
    await screen.write('audience.when', false);
    expect(
      screen.shows('The viewer condition does not match this sample.'),
      isTrue,
    );
    await screen.undo();
    await screen.write('show', "drop.material == 'DIRT'");
    expect(
      screen.shows('The show condition is false for this sample.'),
      isTrue,
    );
  });

  test('a drop in water floats and can have a look of its own', () async {
    final ScreenDriver screen = await _open();
    await screen.write('variants', <Object?>[
      <String, Object?>{
        'id': 'wet',
        'priority': 0,
        'when': 'drop.inWater',
        'presentation': <String, Object?>{
          'labels': <String, Object?>{'format': 'Wet {type}'},
        },
      },
    ]);
    await screen.own(RealDropsSpec.item, 'cobblestone');
    expect(screen.lines('drop-label'), <String>['64x Cobblestone']);
    expect(_feet(screen), MeadowPlace.spawn);
    await screen.own(RealDropsSpec.water, true);
    expect(screen.lines('drop-label'), <String>['Wet Cobblestone']);
    expect(_feet(screen), MeadowPlace.shore);
    await screen.seek(110);
    // The surface is an eighth below the grass.
    expect(
      screen.written('drop-label')!.place.y,
      inInclusiveRange(MeadowPlace.shore.y - .3, MeadowPlace.shore.y + 1),
    );
  });

  test('a press on the pool throws into it, one on the grass not', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    await screen.press('Orbit');
    await screen.pressIn(MeadowPlace.pool + const Vector3(0, -.1, 0));
    expect(_feet(screen), MeadowPlace.shore);
    await screen.pressIn(MeadowPlace.shore + const Vector3(-1, 0, 1));
    expect(_feet(screen), MeadowPlace.spawn);
  });

  test('a look shows while it is open and by its condition', () async {
    final ScreenDriver screen = await _open();
    await screen.own(RealDropsSpec.item, 'cobblestone');
    await screen.addPart('looks');
    expect(screen.value('variants[0].when'), "drop.material == 'DIAMOND'");
    await screen.write('variants[0].presentation.labels', <String, Object?>{
      'format': 'Rare {type}',
    });
    expect(screen.lines('drop-label'), <String>['Rare Cobblestone']);

    await screen.openPart(PartRef.document);
    expect(screen.lines('drop-label'), <String>['64x Cobblestone']);
    await screen.own(RealDropsSpec.item, 'diamond');
    expect(screen.lines('drop-label'), <String>['Rare Diamond']);
    expect(screen.shows('variant, by its condition'), isTrue);
  });

  test('a press on the label shows its row, of the look that shows', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    await screen.own(RealDropsSpec.item, 'cobblestone');
    await screen.seek(80);
    await screen.pressOn('drop-label');
    expect(screen.session.ui.reveal?.path.text, 'presentation.labels.format');
    expect(screen.session.ui.part.isDocument, isTrue);

    await screen.addPart('looks');
    await screen.write('variants[0].when', "drop.material == 'COBBLESTONE'");
    await screen.write('variants[0].presentation.labels', <String, Object?>{
      'format': 'Rare {type}',
    });
    await screen.openPart(PartRef.document);
    await screen.seek(80);
    await screen.pressOn('drop-label');
    expect(
      screen.session.ui.reveal?.path.text,
      'variants[0].presentation.labels.format',
    );
    expect(screen.session.ui.part.group, 'looks');
  });

  test('the height of the label is dragged on it, in one step', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    await screen.own(RealDropsSpec.item, 'cobblestone');
    await screen.seek(80);
    expect(screen.thing('drop/label'), isNull);
    await screen.pressGroup('Labels');
    if (screen.thing('drop/label') == null) await screen.pressGroup('Labels');
    final double before = screen.written('drop-label')!.place.y;
    await screen.pull('drop/label', y: -60);
    expect(screen.written('drop-label')!.place.y, greaterThan(before + .1));
    await screen.undo();
    expect(screen.written('drop-label')!.place.y, closeTo(before, 1e-6));
  });

  test('float and release is a whole profile in one step', () async {
    final ScreenDriver screen = await _open();
    await screen.own(RealDropsSpec.item, 'cobblestone');
    await screen.addPart('profiles', add: 'Float and release');
    expect(screen.value('$_animation.enabled'), isTrue);
    expect(screen.value('$_animation.profiles[0].id'), 'hover-showcase');
    expect(screen.value('$_clip.tracks'), hasLength(7));
    // It hangs in the air where a plain drop has long landed.
    await screen.seek(30);
    final double hangs = screen.written('drop-label')!.place.y;
    await screen.undo();
    expect(screen.value('$_animation.profiles'), anyOf(isNull, isEmpty));
    await screen.seek(30);
    expect(screen.written('drop-label')!.place.y, lessThan(hangs));
  });

  test('the keyframes of the open profile are on the time line', () async {
    final ScreenDriver screen = await _open();
    await screen.own(RealDropsSpec.item, 'cobblestone');
    Iterable<PlayMark> marks() => screen.session.playback.marks.where(
      (PlayMark mark) => mark.words.startsWith('Keyframe'),
    );
    expect(marks(), isEmpty);
    await screen.addPart('profiles', add: 'Float and release');
    expect(marks(), isNotEmpty);
    expect(marks().first.tick, 0);
    await screen.openPart(PartRef.document);
    expect(marks(), isEmpty);
  });

  test('a clip about water throws into the pool while it is open', () async {
    final ScreenDriver screen = await _open();
    await screen.addPart('profiles', add: 'Profile');
    expect(_feet(screen), MeadowPlace.spawn);
    await screen.write('$_animation.profiles[0].clips', <Object?>[
      <String, Object?>{
        'trigger': 'FLOATING',
        'durationTicks': 20,
        'loop': true,
        'tracks': <Object?>[],
      },
    ]);
    expect(_feet(screen), MeadowPlace.shore);
    await screen.openPart(PartRef.document);
    expect(_feet(screen), MeadowPlace.spawn);
  });

  test('clips, tracks and keyframes open inside each other', () async {
    final ScreenDriver screen = await _open();
    await screen.addPart('profiles', add: 'Profile');
    expect(screen.value('$_animation.profiles[0]'), <String, Object?>{
      'id': 'profile',
      'priority': 0,
      'materials': <Object?>['*'],
      'clips': <Object?>[],
    });
    await screen.press('Add clip');
    await screen.edit('Duration', '40');
    await screen.press('Add track');
    expect(screen.value('$_clip.tracks[0]'), <String, Object?>{
      'target': 'OFFSET_X',
      'blend': 'ADD',
      'keyframes': <Object?>[
        <String, Object?>{'tick': 0, 'value': 0, 'easing': 'LINEAR'},
        <String, Object?>{'tick': 40, 'value': 0, 'easing': 'LINEAR'},
      ],
    });
    // Another target takes a blend along that it can have, in one step.
    await screen.choose('Target', 'Scale Y');
    expect(screen.value('$_clip.tracks[0].target'), 'SCALE_Y');
    expect(screen.value('$_clip.tracks[0].blend'), 'MULTIPLY');
    await screen.undo();
    expect(screen.value('$_clip.tracks[0].target'), 'OFFSET_X');
    expect(screen.value('$_clip.tracks[0].blend'), 'ADD');

    await screen.press('Add keyframe');
    expect(screen.value('$_clip.tracks[0].keyframes[2].tick'), 20);
    await screen.edit('Value', '1.5');
    expect(screen.value('$_clip.tracks[0].keyframes[2].value'), 1.5);
    screen.page.mustBeSound();
  });

  test('a property map takes its keyframes along to a new name', () async {
    final ScreenDriver screen = await _open();
    await screen.addPart('profiles', add: 'Profile');
    await screen.write('$_animation.profiles[0].clips', <Object?>[
      <String, Object?>{
        'trigger': 'SPAWN',
        'durationTicks': 20,
        'loop': false,
        'tracks': <Object?>[
          <String, Object?>{
            'target': 'GLOW',
            'blend': 'REPLACE',
            'keyframes': <Object?>[
              <String, Object?>{
                'tick': 0,
                'value': 0,
                'easing': 'LINEAR',
                'materialMap': 'properties',
              },
            ],
          },
        ],
      },
    ]);
    await screen.addPart('property-maps');
    expect(
      screen.value('$_animation.materialProperties.properties["*"]'),
      isNotNull,
    );
    await screen.edit('Name', 'ores');
    expect(screen.value('$_animation.materialProperties.properties'), isNull);
    expect(screen.value('$_animation.materialProperties.ores'), isNotNull);
    expect(screen.value('$_clip.tracks[0].keyframes[0].materialMap'), 'ores');
    await screen.undo();
    expect(
      screen.value('$_clip.tracks[0].keyframes[0].materialMap'),
      'properties',
    );
  });

  test('physics and script are in Advanced', () async {
    final ScreenDriver simple = await _open(mode: EditorMode.simple);
    expect(simple.shows('Density'), isTrue);
    expect(simple.shows('Physics'), isFalse);
    expect(simple.shows('Script'), isFalse);
    expect(simple.shows('Settled poll interval'), isFalse);
  });

  test('on a phone', () async {
    final ScreenDriver screen = await _open(width: 390, touch: true);
    await screen.press('Properties');
    await screen.edit('Default items', '.8');
    expect(screen.value('presentation.scale.defaultScale'), .8);
    screen.page.mustBeSound();
  });
}
