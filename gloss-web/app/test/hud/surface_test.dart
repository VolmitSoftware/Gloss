/// Action bar, boss bar and title in one document: each keeps what the others
/// had, and events bring them up.
library;

import 'package:block_stage/block_stage.dart' show StageSky;
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/stage/hud/hud_view.dart';
import 'package:gloss_editor/stage/hud/hud_world.dart';
import 'package:gloss_editor/stage/playback.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'hud_screen.dart';

Map<String, Object?> _surface({
  String surface = 'actionbar',
  Map<String, Object?> presentation = const <String, Object?>{
    'text': 'Bar text',
    'slots': <Object?>['left'],
  },
  List<Object?> looks = const <Object?>[],
  Map<String, Object?> more = const <String, Object?>{},
  String when = 'true',
}) => <String, Object?>{
  'schemaVersion': 1,
  'revision': 1,
  'surface': surface,
  'select': <String, Object?>{'priority': 0, 'when': when},
  'presentation': presentation,
  'variants': looks,
  'show': true,
  ...more,
};

Future<ScreenDriver> _open(
  Map<String, Object?> document, {
  double width = 1440,
}) => openHud(WorkspaceDocKind.surface, document, width: width);

const PartRef _first = PartRef('events', '0');

void main() {
  for (final double width in <double>[1440, 390]) {
    test(
      'the three surfaces keep the values of each other at $width',
      () async {
        final ScreenDriver screen = await _open(_surface(), width: width);
        Future<void> surface(String name) async {
          await screen.openPart(PartRef.document);
          await screen.choose('Type', name);
          await screen.openPart(defaultLook);
        }

        await surface('Boss bar');
        await screen.edit('Title', 'Boss title');
        await screen.edit('Progress', 'viewer.healthPercent / 200');
        await screen.press('Boss music');
        await surface('Title card');
        expect(screen.control('Progress'), isNull);
        await screen.edit('Subtitle', 'Second');
        await screen.edit('Fade in', '20');
        await surface('Action bar');
        expect(screen.control('Subtitle'), isNull);
        expect(screen.file('presentation'), <String, Object?>{
          'text': 'Bar text',
          'slots': <Object?>['left'],
          'title': 'Boss title',
          'progress': 'viewer.healthPercent / 200',
          'flags': <Object?>['play_boss_music'],
          'subtitle': 'Second',
          'fadeInTicks': 20,
        });
        await screen.showDesign();
        screen
          ..expectText('Bar text')
          ..expectNothingWrong();
        expect(screen.shows('Boss title'), isFalse);

        await screen.openPart(PartRef.document);
        await screen.choose('Type', 'Boss bar');
        await screen.showDesign();
        screen.expectText('Boss title');
        expect(screen.page.outline, contains('Progress 45%'));
      },
    );
  }

  test('a title stands complete until it is played', () async {
    final ScreenDriver screen = await _open(
      _surface(
        surface: 'title',
        presentation: <String, Object?>{'title': 'Hello', 'subtitle': 'You'},
      ),
    );
    screen
      ..expectText('Hello')
      ..expectText('You');
    final Playback clock = screen.session.playback;
    expect((clock.length, clock.tick, clock.playing), (80, 30, false));
    expect(clock.marks.map((PlayMark mark) => mark.tick), <double>[10, 50, 60]);
    await screen.seek(0);
    expect(screen.shows('Hello'), isFalse);
    await screen.seek(5);
    screen.expectText('Hello');
    await screen.seek(60);
    expect(screen.shows('Hello'), isFalse);
    await screen.press('Again');
    expect((clock.tick < 20, clock.playing), (true, true));
    clock.pause();
    await screen.openPart(defaultLook);
    expect(screen.control('Repeat every'), isNull);
    await screen.press('Repeat');
    await screen.edit('Repeat every', '200');
    expect(screen.file('presentation.repeatTicks'), 200);
    await screen.edit('Repeat every', '');
    expect(screen.file('presentation.repeatTicks'), isNull);
  });

  group('the times of a title', () {
    PlayMark mark(ScreenDriver screen, String words) => screen
        .session
        .playback
        .marks
        .singleWhere((PlayMark mark) => mark.words == words);

    test('are edges of the time line that one can drag', () async {
      final ScreenDriver screen = await _open(
        _surface(
          surface: 'title',
          presentation: <String, Object?>{'title': 'Hello'},
        ),
      );
      final Playback clock = screen.session.playback;
      final PlayMark edge = mark(screen, 'Fade out');
      screen.page.run(() => edge.onMove!(80));
      await screen.settle();
      screen.page.run(() => edge.onMove!(90));
      await screen.settle();
      expect(clock.marks.map((PlayMark mark) => mark.tick), <double>[
        10,
        90,
        100,
      ]);
      expect(screen.file('presentation.stayTicks'), isNull);
      screen.page.run(() => edge.onDone!(true));
      await screen.settle();
      expect(screen.file('presentation.stayTicks'), 80);
      expect(screen.undoLabel, 'change Stay');
      await screen.undo();
      expect(screen.file('presentation.stayTicks'), isNull);

      final PlayMark end = mark(screen, 'End');
      screen.page.run(() => end.onMove!(0));
      await screen.settle();
      expect(clock.length, 70);
      screen.page.run(() => end.onDone!(false));
      await screen.settle();
      expect(clock.length, 80);
      expect(screen.file('presentation.fadeOutTicks'), isNull);
      screen.expectNothingWrong();
    });

    test('belong to the look that shows', () async {
      final ScreenDriver screen = await _open(
        _surface(
          surface: 'title',
          presentation: <String, Object?>{'title': 'Hello'},
          looks: <Object?>[
            <String, Object?>{
              'id': 'hurt',
              'priority': 1,
              'when': 'true',
              'presentation': <String, Object?>{
                'title': 'Careful',
                'trigger': 'repeat',
                'repeatTicks': 100,
              },
            },
          ],
        ),
      );
      final PlayMark again = mark(screen, 'Repeat');
      expect(again.tick, 100);
      screen.page.run(() => again.onMove!(10));
      await screen.settle();
      screen.page.run(() => again.onDone!(true));
      await screen.settle();
      // Not before its stay is over.
      expect(screen.file('variants[0].presentation.repeatTicks'), 40);
      expect(screen.file('presentation.repeatTicks'), isNull);
    });
  });

  group('while nothing brings it up', () {
    test('an event brings it up for its time', () async {
      final ScreenDriver screen = await _open(
        _surface(
          more: <String, Object?>{
            'automatic': false,
            'on': <Object?>[
              <String, Object?>{'trigger': 'join', 'delayTicks': 10},
            ],
          },
        ),
      );
      screen
        ..expectText('Bar text')
        ..expectText('Join');
      final Playback clock = screen.session.playback;
      expect((clock.length, clock.tick), (130, 10));
      await screen.seek(9);
      expect(screen.shows('Bar text'), isFalse);
      await screen.seek(109);
      screen.expectText('Bar text');
      await screen.seek(110);
      expect(screen.shows('Bar text'), isFalse);
    });

    test('a second one goes through the queue', () async {
      final ScreenDriver screen = await _open(
        _surface(
          presentation: <String, Object?>{'text': 'Bar text', 'ttlTicks': 40},
          more: <String, Object?>{
            'automatic': false,
            'delivery': <String, Object?>{'mode': 'queue', 'preempt': 'never'},
          },
        ),
      );
      final Playback clock = screen.session.playback;
      screen.expectText('By a surface action');
      await screen.pressStage('Bar text');
      expect((clock.playing, clock.length), (true, 60));
      await screen.pressStage('Bar text');
      expect(clock.length, 100);
      expect(clock.marks.map((PlayMark mark) => mark.words), <String>[
        'Shown',
        'Waits',
      ]);
      clock.pause();
    });

    test('its condition counts for the sample', () async {
      final ScreenDriver screen = await _open(
        _surface(when: "viewer.world == 'world_nether'"),
      );
      screen.expectText(
        'The selection condition is false for this viewer, so nothing is drawn.',
      );
      screen.page.run(() => screen.session.sample.world = 'world_nether');
      await screen.settle();
      screen.expectText('Bar text');
    });
  });

  group('a boss bar with a world behind it', () {
    StageSky sky(ScreenDriver screen) =>
        screen.page.widgets<HudView>().single.world.sky;
    Map<String, Object?> bar({required bool automatic}) => _surface(
      surface: 'bossbar',
      presentation: const <String, Object?>{
        'title': 'Boss',
        'ttlTicks': 100,
        'flags': <Object?>['darken_sky', 'create_fog'],
      },
      more: <String, Object?>{'automatic': automatic},
    );

    test('stands with what it does to the sky', () async {
      final ScreenDriver screen = await _open(bar(automatic: true));
      expect(sky(screen).darkened, 1);
      expect(sky(screen).nearFog, isTrue);
      expect(HudWorld.meadow.sky.darkened, 0);
      await screen.openPart(defaultLook);
      await screen.press('Create fog');
      expect(sky(screen).nearFog, isFalse);
      expect(sky(screen).darkened, 1);
    });

    test('gets light again while it plays, as in the game', () async {
      final ScreenDriver screen = await _open(bar(automatic: true));
      final Playback clock = screen.session.playback;
      await screen.openPart(defaultLook);
      clock.play();
      await screen.press('Darken sky');
      final double before = sky(screen).darkened;
      expect(before, inInclusiveRange(.5, 1));
      await screen.until(
        () => sky(screen).darkened < before,
        orElse: 'The sky stays dark.',
      );
      // The rest of the way, tick by tick.
      screen.page.run(() => clock.step(40));
      expect(sky(screen).darkened, inExclusiveRange(.3, .5));
      screen.page.run(() => clock.step(40));
      expect(sky(screen).darkened, 0);
    });

    test('is as before without the bar', () async {
      final ScreenDriver screen = await _open(bar(automatic: true));
      await screen.openPart(PartRef.document);
      await screen.choose('Type', 'Action bar');
      expect(sky(screen).darkened, 0);
      expect(sky(screen).nearFog, isFalse);
    });

    test('changes it with the time line', () async {
      final ScreenDriver screen = await _open(bar(automatic: false));
      expect(sky(screen).darkened, 1);
      for (final (double tick, double dark, bool fog)
          in const <(double, double, bool)>[
            (0, 0, true),
            (10, .5, true),
            (60, 1, true),
            (140, .5, false),
            (10, .5, true),
          ]) {
        await screen.seek(tick);
        expect(sky(screen).darkened, closeTo(dark, 1e-9), reason: 'at $tick');
        expect(sky(screen).nearFog, fog, reason: 'at $tick');
      }
    });
  });

  test('the look is the one of the sample', () async {
    final ScreenDriver screen = await _open(
      _surface(
        looks: <Object?>[
          <String, Object?>{
            'id': 'hurt',
            'priority': 1,
            'when': 'viewer.healthPercent <= 25',
            'presentation': <String, Object?>{'text': 'Careful'},
          },
        ],
      ),
    );
    screen.expectText('Bar text');
    screen.page.run(() => screen.session.sample.health = 2);
    await screen.settle();
    screen
      ..expectText('Careful')
      ..expectText('hurt, by its condition');
  });

  group('delivery', () {
    test('has proper words and times in seconds', () async {
      final ScreenDriver screen = await _open(_surface());
      await screen.press('Delivery');
      screen.expectText('60s');
      await screen.press('Queue');
      await screen.press('Drop oldest');
      await screen.choose('Deduplication', 'Same purpose');
      await screen.press('Automatic selection');
      await screen.edit('Queue capacity', '8');
      expect(screen.file('delivery'), <String, Object?>{
        'mode': 'queue',
        'overflow': 'drop-oldest',
        'deduplicate': 'purpose',
        'maxPending': 8,
      });
      expect(screen.file('automatic'), isFalse);
      await screen.type('Queue capacity', '300');
      expect(screen.file('delivery.maxPending'), 8);
    });

    test('a boss bar has a group', () async {
      final ScreenDriver screen = await _open(
        _surface(
          surface: 'bossbar',
          presentation: <String, Object?>{'title': 'Boss'},
        ),
      );
      await screen.edit('Bossbar group', 'raids');
      expect(screen.file('group'), 'raids');
      await screen.choose('Type', 'Action bar');
      expect(screen.control('Bossbar group'), isNull);
      expect(screen.file('group'), 'raids');
    });
  });

  group('events', () {
    test(
      'a new type drops the options of the old one and keeps the rest',
      () async {
        final ScreenDriver screen = await _open(
          _surface(
            more: <String, Object?>{
              'on': <Object?>[
                <String, Object?>{
                  'trigger': 'interval',
                  'everyTicks': 40,
                  'delayTicks': 5,
                  'when': 'viewer.level > 3',
                  'later': <String, Object?>{'kept': true},
                },
              ],
            },
          ),
        );
        await screen.openPart(_first);
        screen.expectText('2s');
        await screen.choose('Event', 'World change');
        expect(screen.file('on[0]'), <String, Object?>{
          'trigger': 'world_change',
          'delayTicks': 5,
          'when': 'viewer.level > 3',
          'later': <String, Object?>{'kept': true},
        });
        expect(screen.control('Interval'), isNull);
        await screen.choose('Event', 'Interval');
        expect(screen.file('on[0].everyTicks'), 20);
      },
    );

    test('are added, opened and taken away again', () async {
      final ScreenDriver screen = await _open(_surface());
      await screen.add('events');
      expect(screen.file('on'), <Object?>[
        <String, Object?>{'trigger': 'join'},
      ]);
      expect(screen.session.ui.part, _first);
      await screen.edit('Delay', '30');
      expect(screen.file('on[0].delayTicks'), 30);
      await screen.edit('Delay', '');
      expect(screen.file('on[0]'), <String, Object?>{'trigger': 'join'});
      await screen.key('z', mod: true);
      await screen.key('z', mod: true);
      await screen.key('z', mod: true);
      expect(screen.file('on'), isNull);
    });

    test('there are 64 at most', () async {
      final ScreenDriver screen = await _open(
        _surface(
          more: <String, Object?>{
            'on': <Object?>[
              for (int at = 0; at < 64; at++)
                <String, Object?>{'trigger': 'join'},
            ],
          },
        ),
      );
      await screen.add('events');
      expect(screen.parts('events'), hasLength(64));
      screen.expectText('At most 64');
    });
  });
}
