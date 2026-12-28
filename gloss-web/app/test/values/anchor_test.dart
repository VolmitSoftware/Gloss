import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/value/value_rows.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'rows_screen.dart';

void main() {
  test('an anchor keeps each of its kinds', () async {
    final ScreenDriver screen = await openRows(
      WorkspaceDocKind.waypoint,
      const <RowSpec>[AnchorRows(JsonPath('anchor'), Words('Anchor'))],
      json: <String, Object?>{
        'anchor': <String, Object?>{'world': 'mines', 'x': 1, 'y': 70, 'z': 3},
      },
    );
    await screen.edit('Position Y', '71.5');
    expect(screen.value('anchor.y'), 71.5);
    await screen.press('Player');
    expect(screen.isWritten('anchor.world'), isFalse);
    await screen.press('Entity');
    await screen.press('Player');
    await screen.edit('Player name', 'Alex');
    expect(screen.value('anchor'), <String, Object?>{'player': 'Alex'});
    await screen.press('Position');
    expect(screen.value('anchor.world'), 'mines');
    expect(screen.value('anchor.y'), 71.5);
    await screen.press('Player');
    expect(screen.value('anchor.player'), 'Alex');
    screen.page.mustBeSound();
  });
}
