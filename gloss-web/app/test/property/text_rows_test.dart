/// Fields for the texts that players see, and how they are drawn under them.
library;

import 'package:arcane_ui/workbench.dart' show WorkText;
import 'package:arcane_ui_test/arcane_ui_test.dart';
import 'package:gloss_editor/kinds/entity_overlays/entity_overlays_spec.dart';
import 'package:gloss_editor/kinds/real_drops/real_drops_spec.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/screen_driver.dart';

void main() {
  late ScreenDriver screen;

  Future<void> show(WorkspaceDocKind kind) async =>
      screen = await ScreenDriver.open(
        host: await fixtureHost(kinds: <WorkspaceDocKind>[kind]),
      );

  /// What the previews on the page read like, by their names.
  List<String> previews() => <String>[
    for (final PageFind picture in screen.page.role('img').all)
      if (picture.name.startsWith('In the game: '))
        picture.name.substring('In the game: '.length),
  ];

  test('the field stays while its preview comes and goes', () async {
    await show(WorkspaceDocKind.marker);
    await screen.focus('Label');
    for (final String text in const <String>[
      '',
      '&',
      '&a',
      '&aG',
      '&aGo',
      'Go',
      '&7Rules',
      '&7',
      '',
    ]) {
      await screen.type('Label', text);
      expect(screen.focusedName, 'Label', reason: 'after "$text"');
      expect(screen.session.open!.store.markerDoc!.label, text);
    }
  });

  test('a text that came with line breaks keeps them', () async {
    await show(WorkspaceDocKind.marker);
    int lines() => screen.page
        .widgets<WorkText>()
        .firstWhere((WorkText field) => field.label == 'Label')
        .maxLines;
    expect(lines(), 1);
    screen.page.run(
      () => screen.session.open!.document.write(
        const JsonPath('label'),
        'Rules\nShop',
        step: 'test',
      ),
    );
    await screen.settle();
    expect(lines(), greaterThan(1));
  });

  test('an entry of the strings keeps its braces, as lang() does', () async {
    await show(WorkspaceDocKind.strings);
    screen.page.run(
      () => screen.session.open!.document.write(
        const JsonPath('entries'),
        const <String, Object?>{'welcome': '&6Welcome, {{ player.name }}'},
        step: 'test',
      ),
    );
    await screen.settle();
    expect(previews(), <String>['Welcome, {{ player.name }}']);
  });

  test('a preview of several lines says how many and how long', () async {
    await show(WorkspaceDocKind.marker);
    await screen.type('Label', '&aOne line');
    expect(screen.shows('longest'), isFalse);
    screen.page.run(
      () => screen.session.open!.document.write(
        const JsonPath('label'),
        '&aRules\n&7No griefing',
        step: 'test',
      ),
    );
    await screen.settle();
    expect(screen.shows('2 lines · longest 11 characters'), isTrue);
  });

  test('a preview shows what the stage puts in for the sample', () async {
    await show(WorkspaceDocKind.marker);
    screen.page.run(() => screen.session.sample.distance = 48);
    await screen.type(
      'Label',
      '&a{{ number(marker.distance) }}m {{ viewer.name }}',
    );
    expect(previews(), contains('48m Builder'));

    screen.page.run(() => screen.session.sample.name = 'Nadia');
    await screen.settle();
    expect(previews(), contains('48m Nadia'));
  });

  test('a label names the stack that the stage throws', () async {
    await show(WorkspaceDocKind.realDrops);
    void take(SampleRow row, Object value) => screen.page.run(
      () => screen.session.sample.setExtra(
        WorkspaceDocKind.realDrops,
        row,
        value,
      ),
    );
    take(RealDropsSpec.item, 'minecraft:ender_pearl');
    take(RealDropsSpec.amount, 64.0);
    screen.page.role('searchbox', 'Search').edit('format');
    await screen.settle();
    await screen.type('Format', '&7{count}x {type}');
    expect(previews(), contains('16x Ender Pearl'));
    take(RealDropsSpec.amount, 5.0);
    await screen.settle();
    expect(previews(), contains('5x Ender Pearl'));
  });

  test('the words of an overlay follow the creature of the stage', () async {
    await show(WorkspaceDocKind.entityOverlays);
    screen.page.run(
      () => screen.session
        ..sample.setExtra(
          WorkspaceDocKind.entityOverlays,
          EntityOverlaysSpec.name,
          'Nadia',
        )
        ..sample.setExtra(
          WorkspaceDocKind.entityOverlays,
          EntityOverlaysSpec.health,
          9.0,
        ),
    );
    await screen.press('Contents');
    await screen.press('health');
    await screen.type('Line text', '{name} {health}');
    expect(previews(), contains('Nadia 9'));
  });
}
