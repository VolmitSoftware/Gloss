/// Behaviors and presets have no picture of their own. They show what they do
/// in a meadow of one document.
library;

import 'package:gloss_editor/kinds/behavior/behavior_parts.dart'
    show triggerGroup;
import 'package:gloss_editor/property/specs.dart' show PartRef;
import 'package:gloss_editor/stage/hud/hud_view.dart';
import 'package:gloss_editor/stage/hud/parts/chat.dart' show HudChatLine;
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/world/example_set.dart';
import 'package:gloss_editor/world/world_play.dart';
import 'package:gloss_editor/world/page/world_picture.dart';
import 'package:test/test.dart';

import '../support/memory_host.dart';
import '../support/screen_driver.dart';
import 'played.dart' show example, tells;

/// The editor with [documents], of which the first one is open.
Future<ScreenDriver> _open(List<ExampleDocument> documents) async {
  final MemoryHost host = MemoryHost();
  final Workspace workspace = await Workspace.open(
    repository: host.openWorkspaces(),
  );
  ExampleSet.addTo(workspace, documents);
  final String first = workspace.docs
      .firstWhere((WorkspaceDoc it) => it.title == documents.first.$2)
      .id;
  await workspace.writesSettled;
  final String address = '#/workspace/${workspace.id}/document/$first';
  workspace.dispose();
  return ScreenDriver.open(host: host, address: address);
}

const ExampleDocument _presets = (
  'presets',
  'presets',
  '{"schemaVersion":1,"revision":1,"defaults":{},'
      '"presets":{"surfaces":{"quiet":{"values":{"priority":-3}}}}}',
);

extension on ScreenDriver {
  WorldPlay get play => page.widgets<WorldPicturePane>().single.play;

  List<String> get chat => <String>[
    for (final HudChatLine line
        in page.widgets<HudView>().single.now().chat?.lines ??
            const <HudChatLine>[])
      line.text.plain,
  ];
}

void main() {
  test('a behavior runs its only trigger with one press', () async {
    final ScreenDriver screen = await _open(<ExampleDocument>[
      tells('command', 'it ran', more: '"name":"tell"'),
      example('hologram', 'showcase'),
    ]);
    expect(screen.chat, isNot(contains('it ran')));
    await screen.press('Run Command /tell');
    await screen.until(() => screen.chat.contains('it ran'));
    expect(screen.play.run.documents.all.map((it) => it.runtimeId), <String>[
      'tells',
    ]);
  });

  test(
    'a behavior with more triggers asks which, or runs the open one',
    () async {
      final ScreenDriver screen = await _open(<ExampleDocument>[
        example('behavior', 'welcome'),
      ]);
      await screen.press('Run');
      screen
        ..expectText('Interval')
        ..expectText('Join');
      screen.page.run(
        () => screen.session.ui.openPart(PartRef(triggerGroup.id, '0')),
      );
      await screen.settle();
      expect(screen.control('Run Join'), isNotNull);
    },
  );

  test('the bar names the trigger that ran last', () async {
    final ScreenDriver screen = await _open(<ExampleDocument>[
      (
        'behavior',
        'two',
        '{"schemaVersion":2,"revision":1,"enabled":true,"on":['
            '{"trigger":"command","name":"one",'
            '"do":[{"type":"message","message":"first"}]},'
            '{"trigger":"command","name":"two",'
            '"do":[{"type":"message","message":"second"}]}]}',
      ),
    ]);
    for (final (String name, String says) in <(String, String)>[
      ('Command /one', 'first'),
      ('Command /two', 'second'),
      ('Command /one', 'first'),
    ]) {
      await screen.press('Run');
      await screen.press(name);
      await screen.until(() => screen.chat.lastOrNull == says);
      expect(screen.menuItems, isEmpty);
      await screen.until(
        () => screen.shows(name),
        orElse: 'The bar does not name $name.',
        within: const Duration(seconds: 2),
      );
    }
  });

  test('presets that nobody uses say so', () async {
    final ScreenDriver screen = await _open(<ExampleDocument>[_presets]);
    screen.expectText('Not used yet');
  });

  test(
    'texts of the others go on with a file of presets that is broken',
    () async {
      final ScreenDriver screen = await _open(<ExampleDocument>[
        example('surface', 'actionbar'),
        ('presets', 'presets', '{"schemaVersion":1}'),
      ]);
      expect(screen.page.widgets<HudView>().single.now().actionBar, isNotNull);
    },
  );

  test('presets show a document that uses them', () async {
    final ExampleDocument title = example('surface', 'title');
    final ScreenDriver screen = await _open(<ExampleDocument>[
      _presets,
      (title.$1, title.$2, title.$3.replaceFirst('{', '{"preset":"quiet",')),
      example('surface', 'bossbar'),
    ]);
    expect(screen.play.run.documents.all.map((it) => it.runtimeId), <String>[
      'title',
    ]);
    screen.expectText('Surface title');
  });
}
