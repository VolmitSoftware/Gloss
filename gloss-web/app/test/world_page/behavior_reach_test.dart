import 'package:gloss_editor/kinds/behavior/behavior_reach.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/world/example_set.dart';
import 'package:test/test.dart';

import 'world_fixture.dart';

void main() {
  final Workspace workspace = storeOf(<ExampleDocument>[
    ('menu', 'shop', '{"actions":[{"type":"surface","surface":"thanks"}]}'),
    ('menu', 'other', '{}'),
    ('surface', 'thanks', '{}'),
    ('surface', 'shop', '{}'),
    ('inventory', 'chest', '{}'),
    ('behavior', 'calls', '{}'),
  ]).workspace;
  final String id = workspace.docs
      .firstWhere((WorkspaceDoc it) => it.runtimeId == 'calls')
      .id;

  Set<String> reached(String json) {
    final BehaviorReach reach = BehaviorReach.of(workspace, id, json);
    return <String>{
      for (final WorkspaceDoc it in workspace.docs)
        if (reach.contains(it)) '${it.kind.name} ${it.runtimeId}',
    };
  }

  test('should hold the behavior alone when it names nothing', () {
    expect(reached('{"on":[{"trigger":"join","do":[]}]}'), <String>{
      'behavior calls',
    });
  });

  test('should hold what it opens and what that sends', () {
    expect(
      reached(
        '{"on":[{"trigger":"join","do":[{"type":"navigate","target":"shop"}]}]}',
      ),
      <String>{'behavior calls', 'menu shop', 'surface thanks'},
    );
  });

  test('should tell an id of an inventory from other ids', () {
    expect(
      reached(
        '{"on":[{"do":[{"type":"inventory","id":"chest"},'
        '{"type":"bossbar","id":"shop"}]}]}',
      ),
      <String>{'behavior calls', 'inventory chest'},
    );
  });

  test('should hold the behavior while its text is not finished', () {
    expect(reached('{"on":['), <String>{'behavior calls'});
  });
}
