import 'package:block_stage/block_stage.dart' show Vector3, WorldText;
import 'package:gloss_editor/kinds/entity_overlays/entity_overlays_spec.dart';
import 'package:gloss_editor/kinds/entity_overlays/target.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/stage/sample.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'world_reading.dart';

Future<ScreenDriver> _open({
  double width = 1440,
  bool touch = false,
  EditorMode? mode,
}) => openKind(
  WorkspaceDocKind.entityOverlays,
  width: width,
  touch: touch,
  mode: mode,
);

void main() {
  test('a creature with the lines over its head', () async {
    final ScreenDriver screen = await _open();
    expect(screen.lines('overlay'), <String>[
      'Old Tom',
      '|||||||||| 14/20',
      'ATK 3 | ARM 2',
    ]);
    // Its height, the offset of the file, and room for its own name.
    expect(screen.written('overlay')!.place.y, closeTo(1.95 + .35 + .25, .001));
    // The name that the game draws itself is in that room.
    expect(screen.lines('overlay/name'), <String>['Old Tom']);
    await screen.write('overrideNametag', true);
    expect(screen.thing('overlay/name'), isNull);
    await screen.see();
    expect(screen.figure('target')!.parts.first.texture, 'zombie');
    screen.page.mustBeSound();
  });

  test('a press hits it', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    await screen.pressOn('target');
    expect(screen.lines('overlay'), contains('|||||||||| 11/20'));
    expect(screen.lines('overlay'), contains('-3'));
    expect(screen.figure('target')!.hurt, isTrue);
    // With a clock that stands the hit is over at once.
    screen.page.run(screen.session.playback.pause);
    await screen.settle();
    expect(screen.lines('overlay'), contains('|||||||||| 11/20'));
    expect(screen.figure('target')!.hurt, isFalse);
  });

  test('the damage stands there as long as the file says', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    for (final (int time, bool stands) in const <(int, bool)>[
      (10000, true),
      (0, false),
    ]) {
      await screen.write('hitHighlightMs', time);
      await screen.pressOn('target');
      expect(screen.lines('overlay').contains('-3'), stands, reason: '$time');
    }
  });

  test('a press on a line opens it, and a drag moves all of them', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    final WorldText shown = screen.written('overlay')!;
    // Three rows: the name, the bar, attack and armor.
    await screen.pressIn(shown.place + const Vector3(0, .12, 0));
    expect(screen.session.ui.part.group, 'lines');
    final int line = int.tryParse(screen.session.ui.part.key) ?? -1;
    expect(
      line >= 0
          ? screen.value('lines[$line].text')
          : (screen.value('lines')! as List<Object?>)
                .cast<Map<String, Object?>>()
                .firstWhere(
                  (Map<String, Object?> it) =>
                      it['id'] == screen.session.ui.part.key,
                )['text'],
      contains('{attack}'),
    );

    await screen.openPart(PartRef.document);
    await screen.pull('overlay', y: -30);
    expect(screen.value('verticalOffset')! as num, greaterThan(.35));
    await screen.undo();
    expect(screen.value('verticalOffset'), .35);

    await screen.pressGroup('Visibility');
    await screen.pressGroup('Visibility');
    await screen.write('range', 2);
    await screen.pull('overlay/range', x: 60, y: 10);
    expect(screen.value('range')! as num, greaterThan(2));
  });

  test('without health it falls over', () async {
    final ScreenDriver screen = await _open();
    await screen.own(EntityOverlaysSpec.health, 2.0);
    await screen.see();
    await screen.pressOn('target');
    await screen.until(
      () => screen.figure('target')!.place.axisY.y < .9,
      orElse: 'It still stands.',
    );
    expect(screen.thing('overlay'), isNull);
    screen.page.run(screen.session.playback.pause);
    await screen.settle();
    expect(screen.lines('overlay'), contains('|||||||||| 2/20'));
  });

  test('what hides the overlay is said', () async {
    final ScreenDriver screen = await _open();
    Future<void> hidden(String path, Object? value, String why) async {
      final Object? before = screen.value(path);
      await screen.write(path, value);
      expect(screen.shows(why), isTrue, reason: why);
      await screen.write(path, before);
      expect(screen.shows(why), isFalse, reason: why);
    }

    await hidden('enabled', false, 'Entity overlays are disabled.');
    await screen.sample((Sample sample) => sample.distance = 12);
    await hidden('range', 5, 'The sample entity is outside the display range.');
    await hidden('blacklistWorlds', <Object?>[
      'world',
    ], 'The sample world is excluded.');
    await hidden('excludedEntityTypes', <Object?>[
      'ZOMBIE',
    ], 'The sample entity type is excluded.');
    await hidden('show', false, 'The pane visibility expression is false.');
    await hidden('lines', <Object?>[], 'No lines are visible for this sample.');

    await screen.own(targetRow, 'player');
    await hidden('includePlayers', false, 'Player overlays are disabled.');
    await screen.own(EntityOverlaysSpec.adapt, true);
    await screen.own(EntityOverlaysSpec.exclusive, true);
    expect(
      screen.shows('Adapt exclusive mode requires an active Insight target.'),
      isTrue,
    );
    await screen.own(EntityOverlaysSpec.insight, true);
    expect(screen.lines('overlay'), contains('Builder'));
  });

  test('React stacks and Adapt insight fill their lines', () async {
    final ScreenDriver screen = await _open();
    await screen.own(EntityOverlaysSpec.react, true);
    expect(screen.lines('overlay'), contains('x4'));
    final int before = screen.lines('overlay').length;
    await screen.own(EntityOverlaysSpec.adapt, true);
    await screen.own(EntityOverlaysSpec.insight, true);
    expect(screen.lines('overlay'), hasLength(before + 3));
  });

  test('a new line is a text, a spacer or an insight', () async {
    final ScreenDriver screen = await _open();
    await screen.addPart('lines', add: 'Spacer');
    expect(screen.value('lines[6]'), <String, Object?>{
      'id': 'line-7',
      'type': 'spacer',
      'text': '',
      'show': true,
    });
    // A spacer has no text until its type is another one.
    expect(screen.control('Insert value'), isNull);
    await screen.press('Insight');
    expect(screen.value('lines[6].text'), '{insight}');
    await screen.edit('Line text', '&b{insight}!');
    expect(screen.value('lines[6].text'), '&b{insight}!');

    await screen.press('Insert value');
    await screen.press('{health}');
    expect(screen.value('lines[6].text'), contains('{health}'));
  });

  test('a look has only what differs, its lines too', () async {
    final ScreenDriver screen = await _open();
    await screen.addPart('looks');
    expect(screen.value('variants[0].when'), 'entity.healthPercent <= 25');
    expect(screen.value('variants[0].presentation'), isEmpty);
    await screen.press('Same as Default, Lines');
    expect(screen.value('variants[0].presentation.lines'), hasLength(6));
    await screen.write('variants[0].presentation.lines', <Object?>[
      <String, Object?>{'id': 'low', 'type': 'text', 'text': '&cLow'},
    ]);
    expect(screen.lines('overlay'), <String>['Low']);

    await screen.openPart(PartRef.document);
    expect(screen.lines('overlay'), contains('Old Tom'));
    await screen.own(EntityOverlaysSpec.health, 4.0);
    expect(screen.lines('overlay'), <String>['Low']);
    expect(screen.shows('variant, by its condition'), isTrue);
  });

  test('the health bar and the limits are in Advanced', () async {
    final ScreenDriver simple = await _open(mode: EditorMode.simple);
    expect(simple.shows('Health segments'), isTrue);
    expect(simple.shows('Limits'), isFalse);
    expect(simple.shows('Health bar'), isFalse);
    expect(simple.shows('Pane visibility'), isFalse);

    final ScreenDriver screen = await _open();
    await screen.pressGroup('Health bar');
    await screen.edit('Filled sign', '#');
    expect(screen.value('healthBar.glyph'), '#');
    expect(screen.lines('overlay')[1], '#######||| 14/20');
    await screen.pressGroup('Limits');
    await screen.edit('Snapshot read limit', '4');
    expect(screen.value('snapshotReadLimit'), isNull);
    await screen.edit('Snapshot read limit', '64');
    expect(screen.value('snapshotReadLimit'), 64);
    screen.page.mustBeSound();
  });

  test('on a phone', () async {
    final ScreenDriver screen = await _open(width: 390, touch: true);
    expect(screen.lines('overlay'), contains('Old Tom'));
    await screen.sample((Sample sample) => sample.world = 'nether');
    await screen.press('Properties');
    await screen.edit('Vertical offset', '1');
    expect(screen.value('verticalOffset'), 1);
    screen.page.mustBeSound();
  });
}
