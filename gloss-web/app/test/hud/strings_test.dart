/// The entries of a strings document where the player reads them.
library;

import 'package:gloss_editor/stage/hud/hud_text.dart';
import 'package:gloss_editor/stage/hud/parts/hologram.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'hud_screen.dart';

const Map<String, Object?> _english = <String, Object?>{
  'schemaVersion': 1,
  'revision': 1,
  'locale': 'en_US',
  'fallback': '',
  'entries': <String, Object?>{
    'hello': '&aHello, {name}',
    'shop.buy': 'Buy {item} for {price} {currency}',
    'title': 'Welcome',
    'bar': 'Coins {coins}',
    'raid': 'Raid',
    'row': 'Kills',
    'sign': 'Spawn',
  },
};

final List<(WorkspaceDocKind, String, Map<String, Object?>)> _uses =
    <(WorkspaceDocKind, String, Map<String, Object?>)>[
      (
        WorkspaceDocKind.behavior,
        'greeting',
        <String, Object?>{
          'schemaVersion': 1,
          'revision': 1,
          'on': <Object?>[
            <String, Object?>{
              'trigger': 'join',
              'actions': <Object?>[
                <String, Object?>{
                  'type': 'title',
                  'title': "&6{{ lang('title') }}",
                  'subtitle': '&7Nice to see you',
                },
                <String, Object?>{
                  'type': 'actionbar',
                  'text': "&e{{ lang(\"bar\", 12) }}",
                },
                <String, Object?>{
                  'type': 'message',
                  'message': "&8> {{ lang('shop.buy', event.item, 3) }}",
                },
              ],
            },
          ],
        },
      ),
      (
        WorkspaceDocKind.surface,
        'raid',
        <String, Object?>{
          'schemaVersion': 1,
          'revision': 1,
          'surface': 'bossbar',
          'show': true,
          'presentation': <String, Object?>{'title': "{{ lang('raid') }}"},
        },
      ),
      (
        WorkspaceDocKind.scoreboard,
        'stats',
        <String, Object?>{
          'schemaVersion': 2,
          'revision': 1,
          'show': true,
          'presentation': <String, Object?>{
            'title': 'Server',
            'lines': <Object?>["{{ lang('row') }} 3"],
          },
        },
      ),
      (
        WorkspaceDocKind.hologram,
        'spawn',
        <String, Object?>{
          'schemaVersion': 3,
          'revision': 1,
          'lines': <Object?>["{{ lang('sign') }}"],
        },
      ),
    ];

List<String> _chat(ScreenDriver screen) => <String>[
  for (final line in screen.onScreen.chat!.lines) line.text.plain,
];

void main() {
  test('an entry comes in chat with values, a press shows the next', () async {
    final ScreenDriver screen = await openHud(
      WorkspaceDocKind.strings,
      _english,
    );
    final String player = screen.session.sample.name;
    expect(_chat(screen), <String>['Hello, $player']);
    final HudRun hello = screen.onScreen.chat!.lines.single.text.runs.first;
    expect(hello.color, 0x55FF55);
    await screen.pressStage('Hello, $player');
    expect(_chat(screen), <String>[
      'Hello, $player',
      'Buy Diamond Sword for 16 {currency}',
    ]);
    screen.expectNothingWrong();
  });

  test('an entry shows where the workspace uses it', () async {
    final ScreenDriver screen = await openHud(
      WorkspaceDocKind.strings,
      _english,
      others: _uses,
    );
    await screen.pressStage('Hello, ${screen.session.sample.name}');
    // Its item comes with the event, so the entry shows alone.
    expect(_chat(screen).last, 'Buy Diamond Sword for 16 {currency}');
    await screen.pressStage('Buy Diamond Sword for 16 {currency}');
    expect(screen.onScreen.title!.title.plain, 'Welcome');
    expect(screen.onScreen.title!.title.runs.first.color, 0xFFAA00);
    expect(screen.onScreen.title!.subtitle!.plain, 'Nice to see you');
    expect(screen.page.outline, contains('greeting'));
    await screen.pressStage('Welcome');
    expect(screen.onScreen.actionBar!.line.plain, 'Coins 12');
    await screen.pressStage('Coins 12');
    expect(screen.onScreen.bossBars.single.name.plain, 'Raid');
    await screen.pressStage('Raid');
    expect(screen.onScreen.sidebar!.rows.single.name.plain, 'Kills 3');
    expect(screen.onScreen.behind, isEmpty);
    screen.expectNothingWrong();
  });

  test('the entry that is written shows at once', () async {
    final ScreenDriver screen = await openHud(
      WorkspaceDocKind.strings,
      _english,
      others: _uses,
    );
    screen.page.run(
      () => screen.store.writeAuthored('Sign', <String, Object?>{
        ..._english,
        'entries': <String, Object?>{
          ...(_english['entries']! as Map<String, Object?>),
          'sign': '&bNew spawn',
        },
      }),
    );
    await screen.settle();
    final HudHologram sign = screen.onScreen.behind
        .whereType<HudHologram>()
        .single;
    expect(sign.lines.single.plain, 'New spawn');
    expect(sign.lines.single.runs.first.color, 0x55FFFF);
  });

  test('another document reads lang() of the strings', () async {
    final ScreenDriver screen = await openHud(
      WorkspaceDocKind.surface,
      const <String, Object?>{
        'schemaVersion': 1,
        'revision': 1,
        'surface': 'bossbar',
        'select': <String, Object?>{'priority': 0, 'when': 'true'},
        'show': true,
        'presentation': <String, Object?>{'title': "{{ lang('raid') }}!"},
      },
      others: <(WorkspaceDocKind, String, Map<String, Object?>)>[
        (WorkspaceDocKind.strings, 'english', _english),
      ],
    );
    expect(screen.onScreen.bossBars.single.name.plain, 'Raid!');
  });
}
