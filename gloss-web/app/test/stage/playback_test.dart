import 'package:arcane_ui/workbench.dart' show WorkPage;
import 'package:arcane_ui_test/arcane_ui_test.dart';
import 'package:gloss_editor/session/theme.dart';
import 'package:gloss_editor/stage/play_row.dart';
import 'package:gloss_editor/stage/playback.dart';
import 'package:test/test.dart';

void main() {
  late int now;
  late int sources;
  void Function()? frame;
  late Playback playback;

  Playback make({bool stands = false}) =>
      Playback(stands: stands, clock: () => now)
        ..frames = (void Function() onFrame) {
          sources++;
          frame = onFrame;
          return () => frame = null;
        };

  /// Lets [ticks] pass with a frame in every one.
  void pass(double ticks) {
    final int end = now + (ticks * millisecondsPerTick).round();
    frame?.call();
    while (now < end) {
      now = now + millisecondsPerTick > end ? end : now + millisecondsPerTick;
      frame?.call();
    }
  }

  setUp(() {
    now = 1000;
    sources = 0;
    frame = null;
    playback = make();
  });

  group('the clock', () {
    test('asks for frames only while something moves', () {
      expect(frame, isNull);
      playback.moves('a', true);
      playback.moves('b', true);
      expect(sources, 1);
      playback.moves('a', false);
      expect(frame, isNotNull);
      playback.moves('b', false);
      expect(frame, isNull);
    });

    test('is the clock of the server until somebody touches it', () {
      now = 1766850000123;
      playback = make()..begin(length: 40, loops: true);
      now += 98765;
      expect(playback.ms, now);
    });

    test('stands still in a pause and goes on from there', () {
      playback.moves('a', true);
      now = 2000;
      playback.toggle();
      expect(frame, isNull);
      now = 9000;
      expect(playback.ms, 2000);
      playback.step();
      expect(playback.ms, 2050);
      playback.toggle();
      expect(playback.ms, 2050);
      expect(frame, isNotNull);
      now = 9100;
      expect(playback.ms, 2150);
    });

    test('tells once per tick of the game', () {
      int ticks = 0, frames = 0;
      playback
        ..everyTick.addListener(() => ticks++)
        ..addListener(() => frames++)
        ..moves('a', true);
      for (now = 1000; now < 1100; now += 10) {
        frame!();
      }
      expect(frames, 10);
      expect(ticks, 2);
    });

    test('stands for somebody who wants less motion, until Play', () {
      playback = make(stands: true)..moves('a', true);
      expect(playback.playing, isFalse);
      expect(frame, isNull);
      playback.begin(length: 20);
      expect((playback.playing, playback.tick), (false, 0));
      playback.toggle();
      expect(playback.playing, isTrue);
      playback.stands = false;
      playback.stands = true;
      expect(playback.playing, isTrue, reason: 'The person has chosen.');
    });

    test('gives its frames back at the end', () {
      playback.moves('a', true);
      playback.dispose();
      expect(frame, isNull);
    });
  });

  group('a run', () {
    setUp(() => playback.moves('stage', true));

    test('stops at its end and begins anew when it is played there', () {
      now = 5000;
      playback.begin(length: 40);
      expect(playback.tick, 0);
      pass(10);
      expect((playback.tick, playback.playing, playback.ms), (10, true, 5500));
      pass(40);
      expect((playback.tick, playback.playing), (40, false));
      expect(frame, isNull);
      playback.play();
      expect((playback.tick, playback.ms), (0, 5000));
    });

    test('plays on the next stage after it ended, not after a pause', () {
      playback.begin(length: 10);
      pass(12);
      expect(playback.playing, isFalse);
      playback.begin(length: 10);
      expect((playback.playing, playback.tick), (true, 0));
      playback.pause();
      playback.begin();
      expect(playback.playing, isFalse);
    });

    test('keeps the step of the server in a loop', () {
      now = 12 * 500 + 150;
      playback.begin(length: 10, loops: true);
      expect(playback.tick, 3);
      pass(10);
      expect((playback.tick, playback.playing), (3, true));
      playback.again();
      expect((playback.tick, playback.ms % 500), (0, 0));
      pass(23);
      expect(playback.tick, 3);
      playback.seek(7);
      expect((playback.tick, playback.ms % 500), (7, 350));
    });

    test('goes on without a length', () {
      playback.begin();
      pass(500);
      expect((playback.tick, playback.playing), (500, true));
    });

    test('slows down and speeds up from where it is', () {
      playback
        ..begin(length: 100)
        ..speed = .5;
      pass(20);
      expect(playback.tick, 10);
      playback.speed = 2;
      pass(10);
      expect(playback.tick, 30);
      playback
        ..pause()
        ..speed = .25;
      pass(10);
      expect(playback.tick, 30);
    });

    test('holds where somebody puts it, inside of its length', () {
      playback.begin(length: 20);
      playback.seek(12.5);
      expect((playback.tick, playback.playing), (12.5, false));
      playback.seek(90);
      expect(playback.tick, 20);
      playback.seek(-4);
      expect(playback.tick, 0);
    });

    test('plays again with the same seed at the same time of the server', () {
      playback.begin(length: 20, rolls: true);
      final int start = playback.ms, seed = playback.seed;
      pass(30);
      playback.again();
      expect(
        (playback.tick, playback.ms, playback.seed, playback.playing),
        (0, start, seed, true),
      );
      playback.roll();
      expect((playback.tick, playback.playing), (0, true));
      expect(playback.seed, isNot(seed));
    });

    test('waits while the page is out of sight', () {
      playback.begin(length: 400);
      frame!();
      now += 50;
      frame!();
      now += 90000;
      frame!();
      now += 50;
      frame!();
      expect(playback.tick, 2);
    });

    test('keeps its place after an edit', () {
      playback
        ..begin(length: 40)
        ..seek(30)
        ..refit(length: 60, rolls: true);
      expect((playback.tick, playback.length, playback.rolls), (30, 60, true));
      playback.refit(length: 20);
      expect(playback.tick, 20);
    });
  });

  group('the row', () {
    late PageDriver page;

    void draw({double width = 1440}) {
      playback.moves('stage', true);
      page = PageDriver(
        WorkPage(
          theme: darkTheme,
          child: PlayRow(playback, id: 'play'),
        ),
        width: width,
      );
      addTearDown(page.dispose);
      page.pump();
    }

    void run(double ticks) {
      page.run(() => pass(ticks));
      page.pump();
    }

    test('is not there while the picture has no end', () {
      draw();
      page.button('Play').mustBeGone();
      page.role('slider').mustBeGone();
    });

    test('plays, pauses and says where it is', () {
      playback
        ..begin(
          length: 40,
          marks: const <PlayMark>[PlayMark(12, 'Fade out', PlayTone.event)],
        )
        ..pause();
      draw();
      page.text('0 / 40 ticks').mustExist();
      page.button('Play').tap();
      run(12);
      page.button('Pause').tap();
      expect(playback.playing, isFalse);
      page.text('12 / 40 ticks').mustExist();
      expect(page.role('slider', 'Time').value, '12 of 40 ticks, Fade out');
      page.mustBeSound();
    });

    test('moves by the keys while the time line has the focus', () {
      playback
        ..begin(length: 100)
        ..seek(50);
      draw();
      final PageFind line = page.role('slider', 'Time')..focus();
      for (final (String key, double expected) in <(String, double)>[
        ('ArrowRight', 51),
        ('ArrowLeft', 50),
        ('Shift+ArrowRight', 70),
        ('Shift+ArrowLeft', 50),
        ('End', 100),
        ('Home', 0),
      ]) {
        line.press(key);
        expect(playback.tick, expected, reason: key);
      }
      line.press('Space');
      expect(playback.playing, isTrue);
      line.press('Space');
      expect(playback.playing, isFalse);
    });

    test('goes to a whole tick under the pointer', () {
      playback.begin(length: 40);
      draw();
      final PageFind line = page.role('slider', 'Time')
        ..place(const BoxArea(100, 0, 414, 44));
      line.drag(103, 0);
      expect(playback.tick, playback.tick.roundToDouble());
      expect(playback.tick, greaterThan(20));
    });

    test('lets somebody drag the marks that can be moved', () {
      final List<double> moved = <double>[];
      final List<bool> done = <bool>[];
      // Ten pixels for a tick, and every press is on the tick 20.
      PageFind lineWith(double tick, {bool moves = true}) {
        playback
          ..begin(
            length: 40,
            marks: <PlayMark>[
              const PlayMark(20, 'Sent', PlayTone.event),
              PlayMark(
                tick,
                'Stay',
                PlayTone.wait,
                onMove: moves ? moved.add : null,
                onDone: done.add,
              ),
            ],
          )
          ..seek(5);
        draw();
        return page.role('slider', 'Time')
          ..place(const BoxArea(100, 0, 414, 44));
      }

      lineWith(21).drag(35, 0);
      expect((moved.last, playback.tick), (25, 5));
      expect(done, <bool>[true]);
      lineWith(21).drag(400, 0);
      expect(moved.last, 61, reason: 'the last mark makes the run longer');
      moved.clear();
      done.clear();
      lineWith(21).drag(1, 0);
      expect(<Object>[...moved, ...done], isEmpty);
      expect(playback.tick, 21, reason: 'a press goes to the mark');
      lineWith(22).drag(0, 0);
      expect(playback.tick, 20, reason: 'too far beside it');
      lineWith(21, moves: false).drag(0, 0);
      expect(moved, isEmpty);
      expect(playback.tick, 20);
      lineWith(21).grab()
        ..moveBy(30, 0)
        ..cancel();
      expect(moved.last, 24);
      expect(done, <bool>[false]);
    });

    test('offers the speeds and starts again', () {
      playback
        ..begin(length: 40)
        ..seek(30);
      draw();
      page.button('Speed, 1x').tap();
      page.role('menuitemradio', '0.25x').tap();
      expect(playback.speed, .25);
      page.button('Speed, 0.25x').mustExist();
      page.button('Again').tap();
      expect((playback.tick, playback.playing), (0, true));
      page.button('New roll').mustBeGone();
    });

    test('rolls anew only for what used the seed', () {
      playback.begin(length: 40, rolls: true);
      draw();
      final int seed = playback.seed;
      page.button('New roll').tap();
      expect(playback.seed, isNot(seed));
    });

    test('leaves the unit out on a phone', () {
      playback.begin(length: 40);
      draw(width: 390);
      page.text('0 / 40').mustExist();
      page.mustBeSound();
    });
  });
}
