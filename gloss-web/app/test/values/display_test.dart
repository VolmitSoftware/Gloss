import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/value/value_rows.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'rows_screen.dart';

const List<RowSpec> _rows = <RowSpec>[
  DisplayRows(JsonPath('style'), Words('Display style')),
  BoxRows(JsonPath('box'), Words('Box decoration')),
  RefreshRows(JsonPath('refresh'), Words('Display refresh')),
];

Future<ScreenDriver> _bare(WorkspaceDocKind kind) async {
  final ScreenDriver screen = await openRows(kind, _rows);
  screen.page.run(() {
    screen.session.open!.document.clear(const JsonPath('style'), step: 'test');
  });
  await screen.settle();
  expect(screen.isWritten('style'), isFalse);
  return screen;
}

void main() {
  test(
    'the first change of a hologram keeps it turned to the player',
    () async {
      final ScreenDriver screen = await _bare(WorkspaceDocKind.hologram);
      await screen.edit('Scale X', '2');
      expect(screen.value('style.scaleX'), 2);
      expect(screen.value('style.billboard'), 'center');
      expect(screen.value('style.seeThrough'), isTrue);

      await screen.press('Use defaults');
      expect(screen.isWritten('style'), isFalse);
      screen.page.mustBeSound();
    },
  );

  test('Reset of a billboard is the one that a hologram starts with', () async {
    final ScreenDriver screen = await _bare(WorkspaceDocKind.hologram);
    await screen.choose('Billboard', 'Vertical');
    expect(screen.value('style.billboard'), 'vertical');
    await screen.press('Reset Billboard');
    expect(screen.value('style.billboard'), 'center');
  });

  test('a glow has a colour, and none once it is off', () async {
    final ScreenDriver screen = await _bare(WorkspaceDocKind.hologram);
    await screen.press('Glow outline');
    expect(screen.value('style.glowColor'), '#FFFFFFFF');
    await screen.edit('Glow color', '#80112233');
    expect(screen.value('style.glowColor'), '#80112233');
    await screen.press('Glow outline');
    expect(screen.isWritten('style.glowColor'), isFalse);
  });

  test('both lights come and go together', () async {
    final ScreenDriver screen = await _bare(WorkspaceDocKind.hologram);
    await screen.press('Override brightness');
    await screen.edit('Override brightness Sky light', '4');
    expect(screen.value('style.blockLight'), 15);
    expect(screen.value('style.skyLight'), 4);
    await screen.press('Override brightness');
    expect(screen.isWritten('style.blockLight'), isFalse);
    expect(screen.isWritten('style.skyLight'), isFalse);
  });

  test('a number outside its limits is not written', () async {
    final ScreenDriver screen = await _bare(WorkspaceDocKind.hologram);
    await screen.edit('Opacity', '100');
    await screen.type('Opacity', '900');
    expect(screen.value('style.textOpacity'), 100);
    expect(screen.shows('At most 255'), isTrue);
  });

  test('the settings of a box show while there is one', () async {
    final ScreenDriver screen = await openRows(
      WorkspaceDocKind.hologram,
      _rows,
    );
    expect(screen.control('Padding'), isNull);
    await screen.press('Show box');
    await screen.edit('Padding', '6');
    await screen.edit('Border color', '#FF112233');
    expect(screen.value('box.padding'), 6);
    expect(screen.value('box.borderArgb'), '#FF112233');
    await screen.undo();
    expect(screen.value('box.borderArgb'), '#FFAAAAAA');
  });

  test('a refresh is a time, or the one of Gloss', () async {
    final ScreenDriver screen = await openRows(
      WorkspaceDocKind.hologram,
      _rows,
    );
    await screen.press('Content, Default');
    expect(screen.value('refresh.contentTicks'), 2);
    await screen.edit('Content', '40');
    expect(screen.value('refresh.contentTicks'), 40);
    await screen.press('Content, Default');
    expect(screen.isWritten('refresh.contentTicks'), isFalse);
  });
}
