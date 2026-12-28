import 'package:gloss_editor/logic/scoreboard_selection.dart';
import 'package:gloss_editor/logic/server_names.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/stage/sample.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

void main() {
  test('tells of a change once, and not of the same value', () {
    final Sample sample = Sample();
    int told = 0;
    sample
      ..addListener(() => told++)
      ..name = 'Dale'
      ..name = 'Dale'
      ..groups = <String>{'default'};
    expect(told, 1);
    expect(sample.revision, 1);
  });

  test('keeps to the limits of the game', () {
    final Sample sample = Sample()
      ..maxHealth = 40
      ..health = 90;
    expect(sample.health, 40);
    sample.maxHealth = 10;
    expect(sample.health, 10);
    sample.time = 25000;
    expect(sample.time, 1000);
    sample.ping = -5;
    expect(sample.ping, 0);
  });

  test('is the viewer, the subject and the source of an expression', () {
    final Sample sample = Sample()..name = 'Dale';
    for (final String role in <String>['viewer', 'subject', 'source']) {
      expect(sample.variables['$role.name'], 'Dale');
    }
    sample.level = 3;
    expect(sample.variables['viewer.level'], 3.0);
    expect(sample.placeholders['player_level'], 3.0);
  });

  test('knows whatever the server knows of a person and a world', () {
    final Sample sample = Sample();
    for (final String name in serverPerson.keys) {
      expect(sample.variables, contains('viewer.$name'));
    }
    for (final String name in serverWorld.keys) {
      expect(sample.variables, contains('world.$name'));
    }
    expect(sample.condition().variables['viewer.worldName'], 'World');
  });

  test('decides a condition on groups and permissions', () {
    final Sample sample = Sample()
      ..groups = <String>{'vip'}
      ..permissions = <String>{'shop.use'};
    final GlossConditionContext context = sample.condition();
    expect(context.groups, contains('vip'));
    expect(context.permissions, contains('shop.use'));
    expect(context.placeholders['player_ping'], '42');
  });

  test('keeps the rows of a kind apart, and Reset clears all of it', () {
    const SampleRow row = SampleSwitch('bedrock', Words('Bedrock'));
    final Sample sample = Sample()..setExtra(WorkspaceDocKind.menu, row, true);
    expect(sample.extra<bool>(WorkspaceDocKind.menu, row), isTrue);
    expect(sample.extra<bool>(WorkspaceDocKind.surface, row), isFalse);
    expect(sample.isDefault, isFalse);
    sample.reset();
    expect(sample.isDefault, isTrue);
    expect(sample.extra<bool>(WorkspaceDocKind.menu, row), isFalse);
  });
}
