/// The language of the first start and what a reload keeps of it.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:gloss_editor/host/editor_host.dart';
import 'package:gloss_editor/l10n/hui_localizations.dart';
import 'package:gloss_editor/stage/hud/hud_view.dart' show HudView;
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/screen_driver.dart';

/// The files of the page without the language [without].
final class _FilesWithout extends AppFiles {
  const _FilesWithout(this.without);

  final String without;

  static const DiskFiles _disk = DiskFiles();

  @override
  Future<Uint8List> read(String path) => path == 'languages/$without.json'
      ? Future<Uint8List>.error(FileSystemException('not found', path))
      : _disk.read(path);

  @override
  Future<String> picture(String path) => _disk.picture(path);
}

void main() {
  test('the first start speaks the language of the browser', () async {
    final ScreenDriver screen = await ScreenDriver.open(
      host: MemoryHost(page: MemoryPage(languages: <String>['de', 'en'])),
    );
    expect(screen.session.locale, 'de_DE');
    expect(screen.host.storage.getItem(huiLocaleStorageKey), 'de_DE');
  });

  test('a language that could not be read stays the chosen one', () async {
    final MemoryHost host = MemoryHost(files: const _FilesWithout('he_IL'));
    host.storage.setItem(huiLocaleStorageKey, 'he_IL');
    final ScreenDriver screen = await ScreenDriver.open(host: host);
    expect(screen.session.locale, huiEnglishLocale);
    expect(host.storage.getItem(huiLocaleStorageKey), 'he_IL');
  });

  test('the clock of the stages goes on in another language', () async {
    final ScreenDriver screen = await ScreenDriver.open();
    int ticks = 0;
    screen.session.playback
      ..addListener(() => ticks++)
      ..moves('a stage', true);
    await screen.wait(const Duration(milliseconds: 100));
    expect(ticks, greaterThan(0));
    await screen.session.setLocale('de_DE');
    await screen.settle();
    ticks = 0;
    await screen.wait(const Duration(milliseconds: 100));
    expect(ticks, greaterThan(0));
  });

  test('figures and the stage keep their order in Hebrew', () async {
    final MemoryHost host = await fixtureHost(
      kinds: <WorkspaceDocKind>[WorkspaceDocKind.scoreboard],
    );
    host.storage.setItem(huiLocaleStorageKey, 'he_IL');
    final ScreenDriver screen = await ScreenDriver.open(host: host);
    screen.session.reading.setPointer(12, -3.5);
    await screen.settle();
    expect(screen.shows('x 12.00 y -3.50'), isTrue);
    expect(
      screen.page.widgets<ArcaneDirection>().map(
        (ArcaneDirection direction) => direction.value,
      ),
      <ArcaneDirectionValue>[ArcaneDirectionValue.rtl],
    );
    final Iterable<StyledBox> inOrder = screen.page.widgets<StyledBox>().where(
      (StyledBox box) => box.reading == BoxReading.leftToRight,
    );
    expect(
      inOrder.expand((StyledBox box) => box.children),
      containsAll(<Matcher>[
        isA<TextRun>().having(
          (TextRun run) => run.text,
          'text',
          'x 12.00 y -3.50',
        ),
        isA<StyledBox>().having(
          (StyledBox box) => box.children,
          'children',
          contains(isA<HudView>()),
        ),
      ]),
    );
  });
}
