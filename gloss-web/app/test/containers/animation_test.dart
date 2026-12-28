import 'package:arcane_ui/arcane_ui.dart' show BoxArea, Button;
import 'package:arcane_ui_test/arcane_ui_test.dart' show PageGrip;
import 'package:block_stage/block_stage.dart' show WorldText;
import 'package:gloss_editor/stage/playback.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import '../world/world_reading.dart' hide openKind;
import 'containers_screen.dart';

const Map<String, Object?> _spin = <String, Object?>{
  'schemaVersion': 1,
  'revision': 4,
  'note': 'kept',
  'mode': 'ascend',
  'frameIntervalMs': 200,
  'frames': <String>['&cOne', '&6Two', '&eThree'],
};

Future<ScreenDriver> _open([Map<String, Object?> json = _spin]) =>
    openKind(WorkspaceDocKind.animation, json: json);

Future<void> _undo(ScreenDriver screen) => OpenDocument(screen).undo();

List<String> _shown(ScreenDriver screen) =>
    WorldReading(screen).lines('animation');

void main() {
  test('should_step_through_the_frames_and_stand_there', () async {
    final ScreenDriver screen = await _open();
    await screen.press('Frame 1 of 3');
    expect(screen.session.playback.playing, isFalse);
    expect(screen.shows('Frame 1 of 3'), isTrue);

    await screen.press('Next frame');
    expect(screen.shows('Frame 2 of 3'), isTrue);
    await screen.press('Next frame');
    await screen.press('Next frame');
    expect(screen.shows('Frame 1 of 3'), isTrue);
    await screen.press('Previous frame');
    expect(screen.shows('Frame 3 of 3'), isTrue);
    expect(screen.file(''), _spin, reason: 'looking writes nothing');
  });

  test('should_pause_first_when_a_frame_is_stepped_while_it_plays', () async {
    final ScreenDriver screen = await _open();
    expect(screen.session.playback.playing, isTrue);
    await screen.press('Next frame');
    expect(screen.session.playback.playing, isFalse);
  });

  test('should_go_through_the_strip_with_the_arrow_keys', () async {
    final ScreenDriver screen = await _open();
    await screen.press('Frame 1 of 3');
    await screen.focus('Frame 1 of 3');
    await screen.key('ArrowRight');
    expect(screen.focusedName, 'Frame 2 of 3');
    await screen.key('End');
    expect(screen.focusedName, 'Frame 3 of 3');
    await screen.key('ArrowRight');
    expect(screen.focusedName, 'Frame 1 of 3');
  });

  test('should_set_the_mode_and_the_interval_with_its_limits', () async {
    final ScreenDriver screen = await _open();
    await screen.choose('Mode', 'Ping-pong');
    expect(screen.file('mode'), 'ascend_descend');
    await screen.edit('Frame interval', '40');
    expect(screen.file('frameIntervalMs'), 40);
    await screen.edit('Frame interval', '70000');
    expect(screen.file('frameIntervalMs'), 40);
    await _undo(screen);
    await _undo(screen);
    expect(screen.file(''), _spin);
  });

  test('should_write_a_time_out_only_when_it_reads_differently', () async {
    final ScreenDriver screen = await _open();
    await screen.edit('Frame interval', '1500');
    expect(screen.shows('1.5s'), isTrue);
    await screen.edit('Frame interval', '120');
    expect(screen.shows('120ms'), isFalse);
  });

  test('should_say_that_there_is_nothing_to_play_without_frames', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      ..._spin,
      'frames': <String>[],
    });
    expect(screen.shows('No frames'), isTrue);
    expect(screen.enabled('Next frame'), isFalse);
    expect(screen.page.widgets<Button>(), isNotEmpty);
    await screen.press('Add frame');
    expect(screen.file('frames'), <String>['']);
  });

  test('should_draw_a_frame_that_is_only_a_color_on_a_word', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      ..._spin,
      'frames': <String>['[FF0000]', '[00FF00]'],
    });
    await screen.press('Frame 2 of 2');
    expect(_shown(screen), <String>['animation']);
    expect(screen.written('animation')!.rows.single.single.colour, 0xFF00FF00);
  });

  test('should_hang_in_the_world_beside_a_person', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      ..._spin,
      'frames': <String>['&cOne', '&6Two\nlines'],
    });
    await screen.press('Frame 1 of 2');
    final WorldText one = screen.written('animation')!;
    expect(_shown(screen), <String>['One']);
    expect(one.plate, 0x40000000);
    expect(screen.figure('person'), isNotNull);
    await screen.press('Next frame');
    expect(_shown(screen), <String>['Two', 'lines']);
    expect(screen.written('animation')!.place, one.place);
  });

  test('should_begin_the_round_again_when_the_text_is_pressed', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    await screen.press('Frame 3 of 3');
    await screen.pressOn('animation');
    final Playback clock = screen.session.playback;
    expect(clock.playing, isTrue);
    expect(clock.tick, lessThan(4));
  });

  group('the time line', () {
    List<(double, PlayTone)> marks(ScreenDriver screen) => <(double, PlayTone)>[
      for (final PlayMark mark in screen.session.playback.marks)
        (mark.tick, mark.tone),
    ];

    test('should_have_a_mark_for_every_frame_of_a_round', () async {
      final ScreenDriver screen = await _open();
      expect(screen.session.playback.loops, isTrue);
      expect(screen.session.playback.length, 12);
      expect(marks(screen), <(double, PlayTone)>[
        (0, PlayTone.event),
        (4, PlayTone.event),
        (8, PlayTone.event),
      ]);
      await screen.choose('Mode', 'Ping-pong');
      expect(screen.session.playback.length, 24);
      expect(
        screen.session.playback.marks.map((PlayMark mark) => mark.words),
        <String>['1', '2', '3', '3', '2', '1'].map((String it) => 'Frame $it'),
      );
      await screen.choose('Mode', 'Random');
      expect(screen.session.playback.length, isNull);
      expect(marks(screen), isEmpty);
    });

    test('should_leave_a_frame_hollow_that_no_player_gets', () async {
      final ScreenDriver screen = await _open(<String, Object?>{
        ..._spin,
        'frames': <String>['a', 'b', 'c', 'd'],
        'frameIntervalMs': 25,
      });
      expect(marks(screen), <(double, PlayTone)>[
        (0, PlayTone.event),
        (.5, PlayTone.unsent),
        (1, PlayTone.event),
        (1.5, PlayTone.unsent),
      ]);
      expect(
        screen.session.playback.marks[1].words,
        'Frame 2, falls between two ticks',
      );
    });

    test('should_set_the_interval_when_a_mark_is_dragged', () async {
      final ScreenDriver screen = await _open();
      List<PlayMark> all() => screen.session.playback.marks;
      expect(all().first.onMove, isNull);
      final PlayMark third = all()[2];
      screen.page.run(() => third.onMove!(12));
      await screen.settle();
      expect(screen.file('frameIntervalMs'), 300);
      expect(all()[2].tick, 12);
      screen.page.run(() => third.onMove!(14));
      screen.page.run(() => third.onDone!(true));
      await screen.settle();
      expect(screen.file('frameIntervalMs'), 350);
      await _undo(screen);
      expect(screen.file(''), _spin);

      screen.page.run(() => third.onMove!(0));
      await screen.settle();
      expect(screen.file('frameIntervalMs'), 1);
      screen.page.run(() => third.onDone!(false));
      await screen.settle();
      expect(screen.file(''), _spin);
    });
  });

  group('the strip', () {
    Future<ScreenDriver> placed() async {
      final ScreenDriver screen = await _open();
      for (int index = 0; index < 3; index++) {
        screen.page.window.place(
          'animation-frame-$index',
          BoxArea(100 + index * 50, 600, 46, 30),
        );
      }
      return screen;
    }

    test('should_take_a_frame_to_another_place', () async {
      final ScreenDriver screen = await placed();
      final PageGrip grip = screen.control('Frame 1 of 3')!.grab();
      grip.moveBy(60, 0);
      await screen.settle();
      expect(screen.file('frames'), _spin['frames'], reason: 'not yet');
      grip.release();
      await screen.settle();
      expect(screen.file('frames'), <String>['&6Two', '&cOne', '&eThree']);
      expect(screen.store.undoLabel, 'move frame');
      expect(screen.focusedName, 'Frame 2 of 3');
      await _undo(screen);
      expect(screen.file(''), _spin);
    });

    test('should_leave_it_where_it_was_on_escape', () async {
      final ScreenDriver screen = await placed();
      await screen.focus('Frame 3 of 3');
      final PageGrip grip = screen.control('Frame 3 of 3')!.grab();
      grip.moveBy(-100, 0);
      await screen.settle();
      await screen.key('Escape');
      grip.release();
      await screen.settle();
      expect(screen.file(''), _spin);
    });

    test('should_move_a_frame_with_alt_and_an_arrow', () async {
      final ScreenDriver screen = await _open();
      await screen.focus('Frame 1 of 3');
      await screen.key('ArrowRight', alt: true);
      expect(screen.file('frames'), <String>['&6Two', '&cOne', '&eThree']);
      expect(screen.focusedName, 'Frame 2 of 3');
    });
  });
}
