/// The page of a document leads to its parts where it says little without
/// them, so that nobody needs the stage or Contents to find them.
library;

import 'package:gloss_editor/kinds/kinds.dart';
import 'package:gloss_editor/property/rows/parts_row.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/screen_driver.dart';

void main() {
  const Map<WorkspaceDocKind, List<String>>
  lists = <WorkspaceDocKind, List<String>>{
    WorkspaceDocKind.scoreboard: <String>['looks'],
    WorkspaceDocKind.nametag: <String>['looks'],
    WorkspaceDocKind.nameplate: <String>['looks'],
    WorkspaceDocKind.surface: <String>['looks', 'events'],
    WorkspaceDocKind.tablist: <String>['headerFooter', 'listNames', 'layout'],
    WorkspaceDocKind.motd: <String>['entries'],
    WorkspaceDocKind.glyph: <String>['glyphs', 'overlays', 'waypoint-styles'],
    WorkspaceDocKind.connections: <String>['messages'],
    WorkspaceDocKind.behavior: <String>['triggers', 'state'],
  };
  for (final MapEntry<WorkspaceDocKind, List<String>> entry in lists.entries) {
    test('should_list_the_parts_when_a_${entry.key.name}_is_open', () {
      expect(<String>[
        for (final GroupSpec group in specOf(entry.key).page.groups)
          for (final RowSpec row in group.rows)
            if (row is PartsRow) row.group.id,
      ], entry.value);
    });
  }

  test('should_open_the_look_when_its_row_is_pressed', () async {
    final ScreenDriver screen = await ScreenDriver.open(
      host: await fixtureHost(
        kinds: <WorkspaceDocKind>[WorkspaceDocKind.scoreboard],
      ),
    );
    await screen.press('Default');
    expect(screen.session.ui.part, const PartRef('looks', LookSpec.defaultKey));
  });
}
