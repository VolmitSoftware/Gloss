import 'package:gloss_editor/services/storage_service.dart';
import 'package:gloss_editor/session/pane_layout.dart';
import 'package:test/test.dart';

void main() {
  const PaneLayout first = PaneLayout.defaults;

  test('starts with 280 px for the lists and 360 px for the panel', () {
    expect(first.sizeOf(Pane.side), 280);
    expect(first.sizeOf(Pane.dock), 360);
    expect(first.sizeOf(Pane.problems), 200);
    expect(first.sideOpen, isTrue);
    expect(first.dockOpen, isTrue);
  });

  group('resized', () {
    test('stays inside the limits of the pane', () {
      expect(first.resized(Pane.side, 100).sideWidth, 220);
      expect(first.resized(Pane.side, 999).sideWidth, 480);
      expect(first.resized(Pane.dock, 100).dockWidth, 320);
      expect(first.resized(Pane.dock, 999).dockWidth, 640);
      expect(first.resized(Pane.problems, 10).problemsHeight, 120);
    });

    test('leaves 420 px for the work between the columns', () {
      // 1200 - 360 for the panel - 420 for the work.
      expect(first.resized(Pane.side, 999, viewport: 1200).sideWidth, 420);
      // There is no room at all, and the column keeps its least width.
      expect(first.resized(Pane.side, 999, viewport: 900).sideWidth, 480);
      expect(first.resized(Pane.dock, 999, viewport: 1000).dockWidth, 320);
    });

    test('a folded column takes no room', () {
      final PaneLayout folded = first.showing(dock: false);
      expect(folded.resized(Pane.side, 999, viewport: 1200).sideWidth, 480);
    });

    test('changes only the pane it is asked for', () {
      final PaneLayout next = first.resized(Pane.side, 300);
      expect(next.sideWidth, 300);
      expect(next.dockWidth, first.dockWidth);
      expect(next.problemsHeight, first.problemsHeight);
    });

    test('ignores a size that is no number', () {
      expect(first.resized(Pane.side, double.nan), first);
      expect(first.resized(Pane.dock, double.infinity), first);
    });
  });

  group('storage', () {
    test('keeps what it wrote', () {
      final PaneLayout layout = first
          .resized(Pane.side, 288)
          .resized(Pane.dock, 416)
          .showing(dock: false);
      expect(layout.persist(), isTrue);
      expect(PaneLayout.load(), layout);
      StorageService.remove(PaneLayout.storageKey);
    });

    test('reads the widths that the old editor wrote', () {
      final PaneLayout read = PaneLayout.decode('{"rail":312,"inspector":400}');
      expect(read.sideWidth, 312);
      expect(read.dockWidth, 400);
      expect(read.sideOpen, isTrue);
      expect(read.dockOpen, isTrue);
    });

    test('takes the first widths for what nobody can read', () {
      for (final String? raw in <String?>[
        null,
        '',
        'not json',
        '[1,2]',
        '{"rail":"wide"}',
      ]) {
        expect(PaneLayout.decode(raw), first, reason: '$raw');
      }
    });

    test('brings a value inside the limits', () {
      final PaneLayout read = PaneLayout.decode('{"rail":9000,"inspector":1}');
      expect(read.sideWidth, 480);
      expect(read.dockWidth, 320);
    });

    test('has the key of the old editor', () {
      expect(PaneLayout.storageKey, 'gloss.panes.v1');
    });
  });
}
