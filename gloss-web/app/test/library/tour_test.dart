/// The tour: when it starts, how it goes through its steps, and that closing
/// it ends it for good.
library;

import 'package:arcane_ui/arcane_ui.dart' show BoxArea;
import 'package:gloss_editor/dialogs/tour.dart';
import 'package:gloss_editor/dialogs/tour_steps.dart';
import 'package:gloss_editor/services/storage_service.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/memory_server.dart';
import '../support/screen_driver.dart';

Future<ScreenDriver> _first({double width = 1440, MemoryHost? host}) async =>
    ScreenDriver.open(
      host:
          host ??
          await fixtureHost(
            kinds: const <WorkspaceDocKind>[WorkspaceDocKind.menu],
          ),
      width: width,
      tour: true,
    );

void main() {
  test('starts with the first document and goes through all steps', () async {
    final ScreenDriver screen = await _first();
    screen.expectText('Step 1 of 7');
    screen.expectText('Your library');
    expect(screen.focusedName, 'Next');
    for (int step = 2; step <= 7; step++) {
      await screen.press('Next');
      screen.expectText('Step $step of 7');
      expect(screen.focusedName, step == 7 ? 'Done' : 'Next');
    }
    expect(screen.control('Next'), isNull);
    await screen.press('Back');
    screen.expectText('Step 6 of 7');
    expect(StorageService.read(tourSeenKey), isNull);
    await screen.press('Next');
    await screen.press('Done');
    expect(screen.shows('Step 7 of 7'), isFalse);
    expect(StorageService.read(tourSeenKey), 'seen');
  });

  test('Escape ends it for good, and Menu starts it again', () async {
    final ScreenDriver screen = await _first();
    await screen.press('Next');
    await screen.key('Escape');
    expect(screen.session.ui.tourOpen, isFalse);
    expect(StorageService.read(tourSeenKey), 'seen');
    await screen.press('Menu');
    await screen.press('Guided tour');
    screen.expectText('Step 1 of 7');
  });

  test('stays away from who has seen it', () async {
    final MemoryHost host = await fixtureHost(
      kinds: const <WorkspaceDocKind>[WorkspaceDocKind.menu],
    );
    host.storage.setItem(tourSeenKey, 'seen');
    final ScreenDriver screen = await _first(host: host);
    expect(screen.session.ui.tourOpen, isFalse);
  });

  test('a server workspace does not start it', () async {
    final ScreenDriver screen = await MemoryServer().open(tour: true);
    expect(screen.session.open!.workspace.active, isNotNull);
    expect(screen.session.ui.tourOpen, isFalse);
  });

  test('waits under a dialog and goes on after it', () async {
    final ScreenDriver screen = await _first();
    await screen.press('Next');
    screen.session.dialogs.help();
    await screen.settle();
    expect(screen.shows('Step 2 of 7'), isFalse);
    await screen.key('Escape');
    screen.expectText('Step 2 of 7');
  });

  group('the card', () {
    const double width = 1440, height = 900, card = 200;
    void inside(BoxArea place, double width, double height) {
      expect(place.left, greaterThanOrEqualTo(16));
      expect(place.right, lessThanOrEqualTo(width - 16));
      expect(place.top, greaterThanOrEqualTo(16));
      expect(place.bottom, lessThanOrEqualTo(height - 16));
    }

    test('stands under a button of the toolbar', () {
      final BoxArea place = TourPlace.card(
        const BoxArea(1400, 4, 32, 30),
        width,
        height,
        card,
      );
      expect(place.top, 46);
      inside(place, width, height);
    });

    test('stands beside a column', () {
      final BoxArea left = TourPlace.card(
        const BoxArea(0, 38, 280, 836),
        width,
        height,
        card,
      );
      expect(left.left, 292);
      final BoxArea right = TourPlace.card(
        const BoxArea(1100, 38, 340, 836),
        width,
        height,
        card,
      );
      expect(right.right, 1088);
    });

    test('stands on what fills the window, and in it on a phone', () {
      inside(
        TourPlace.card(const BoxArea(0, 38, 390, 780), 390, 844, card),
        390,
        844,
      );
      final BoxArea small = TourPlace.card(null, 320, 480, card);
      expect(small.width, 288);
      inside(small, 320, 480);
    });

    test('points at nothing that is out of sight', () {
      expect(
        TourPlace.around(const BoxArea(-340, 38, 340, 800), 390, 844),
        isNull,
      );
      expect(TourPlace.around(null, 390, 844), isNull);
    });
  });
}
