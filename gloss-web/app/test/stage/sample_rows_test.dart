/// The rows of the sample for the world of a stage: its strips and what they
/// change.
library;

import 'package:arcane_ui_test/arcane_ui_test.dart' show PageFind;
import 'package:gloss_editor/stage/sample_strip.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import '../world/world_reading.dart';

Future<ScreenDriver> _open(WorkspaceDocKind kind) async {
  final ScreenDriver screen = await openKind(kind);
  await screen.press('Sample');
  return screen;
}

extension on ScreenDriver {
  SampleStrip strip(String label) => page.widgets<SampleStrip>().firstWhere(
    (SampleStrip strip) => strip.label == label,
  );
}

void main() {
  test('a scale leaves more room for what is near', () {
    const StripScale scale = StripScale(1, 160, roomBelow: true);
    expect(scale.shareOf(1), 0);
    expect(scale.shareOf(160), 1);
    expect(scale.shareOf(32), greaterThan(.35));
    for (final double value in <double>[1, 5, 32, 100, 160]) {
      expect(scale.valueAt(scale.shareOf(value)), closeTo(value, 1e-9));
    }
    expect(scale.valueAt(2), 160);
  });

  test('the distance has the tiers and the limits of the document', () async {
    final ScreenDriver screen = await _open(WorkspaceDocKind.marker);
    await screen.write('hideWithin', 8);
    await screen.write('maxDistance', 90);
    final List<StripMark> marks = screen.strip('Distance').marks;
    expect(marks.map((StripMark mark) => mark.at), <double>[
      32,
      64,
      128,
      8,
      90,
    ]);
    expect(marks[3].words, 'Hide within 8');
    // One that nobody can see on the strip is not on it.
    await screen.write('maxDistance', 1000);
    expect(screen.strip('Distance').marks, hasLength(4));
  });

  test(
    'a limit is dragged in one step, and given back when it breaks',
    () async {
      final ScreenDriver screen = await _open(WorkspaceDocKind.hologram);
      await screen.write('viewDistance', 20);
      final StripDrag drag = screen.strip('Distance').marks.last.onDrag!;
      screen.page.run(() {
        drag
          ..move(30)
          ..move(500)
          ..end(keeps: true);
      });
      await screen.settle();
      // The field takes up to 128.
      expect(screen.value('viewDistance'), 128);
      await screen.undo();
      expect(screen.value('viewDistance'), 20);
      screen.page.run(() {
        drag
          ..move(40)
          ..end(keeps: false);
      });
      await screen.settle();
      expect(screen.value('viewDistance'), 20);
    },
  );

  test('the arrow keys move the person', () async {
    final ScreenDriver screen = await _open(WorkspaceDocKind.nameplate);
    screen.page
        .role('slider')
        .all
        .firstWhere((PageFind slider) => slider.name == 'Distance')
        .focus();
    await screen.settle();
    await screen.key('ArrowRight');
    expect(screen.session.sample.distance, 6);
    await screen.key('ArrowRight', shift: true);
    expect(screen.session.sample.distance, 16);
    await screen.key('End');
    expect(screen.session.sample.distance, 160);
    await screen.press('Sneaking');
    expect(screen.session.sample.sneaks, isTrue);
  });

  test('only a stage in the world has a distance', () async {
    final ScreenDriver screen = await _open(WorkspaceDocKind.scoreboard);
    expect(screen.shows('Time of day'), isTrue);
    expect(screen.shows('Distance'), isFalse);
    expect(screen.shows('Sneaking'), isFalse);
  });
}
