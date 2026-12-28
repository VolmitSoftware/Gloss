/// A ranking: where the number comes from, how it is sorted, and how a row
/// reads.
library;

import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart';
import 'package:gloss_editor/stage/hud/hud_text.dart';
import 'package:gloss_editor/stage/hud/parts/hologram.dart';
import 'package:gloss_editor/stage/hud/parts/sidebar.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'hud_screen.dart';

Map<String, Object?> _ranking([
  Map<String, Object?> more = const <String, Object?>{},
]) => <String, Object?>{
  'schemaVersion': 1,
  'revision': 1,
  'source': <String, Object?>{
    'type': 'statistic',
    'statistic': 'PLAY_ONE_MINUTE',
  },
  ...more,
};

Future<ScreenDriver> _open(
  Map<String, Object?> document, {
  double width = 1440,
  EditorMode mode = EditorMode.simple,
}) => openHud(WorkspaceDocKind.leaderboard, document, width: width, mode: mode);

void main() {
  for (final double width in <double>[1440, 390]) {
    test('the settings are there at $width', () async {
      final ScreenDriver screen = await _open(_ranking(), width: width);
      if (width < 500) await screen.press('Properties');
      expect(screen.control('Statistic'), isNotNull);
      expect(screen.control('Rows'), isNotNull);
      screen.expectNothingWrong();
    });
  }

  test('each way to count has its own field', () async {
    final ScreenDriver screen = await _open(_ranking());
    expect(screen.control('Metric key'), isNull);
    await screen.choose('Counts', 'Metric');
    expect(screen.file('source.type'), 'metric');
    expect(screen.control('Metric key'), isNotNull);
    screen.expectText('Name what the leaderboard counts.');
    await screen.edit('Metric key', 'server.kills');
    expect(screen.file('source.key'), 'server.kills');
    expect(screen.shows('Name what the leaderboard counts.'), isFalse);
    await screen.choose('Counts', 'Statistic');
    expect(screen.file('source.statistic'), 'PLAY_ONE_MINUTE');
    expect(screen.file('source.key'), 'server.kills');
  });

  test('another name of the server for a type counts as the type', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      ..._ranking(),
      'order': 'ascending',
      'source': <String, Object?>{
        'type': 'placeholder',
        'placeholder': '%player_level%',
      },
    });
    screen.expectNothingWrong();
    expect(screen.shows('(unknown)'), isFalse);
    await screen.edit('Placeholder', '%player_ping%');
    expect(screen.file('source.placeholder'), '%player_ping%');
    expect(screen.file('source.type'), 'placeholder');
  });

  test('a statistic per block or entity asks for it', () async {
    final ScreenDriver screen = await _open(_ranking());
    expect(screen.control('Material'), isNull);
    await screen.edit('Statistic', 'MINE_BLOCK');
    expect(screen.control('Entity'), isNull);
    await screen.edit('Material', 'diamond_ore');
    expect(screen.file('source.material'), 'DIAMOND_ORE');

    await screen.edit('Statistic', 'KILL_ENTITY');
    await screen.edit('Entity', 'zombie');
    expect(screen.file('source.entity'), 'ZOMBIE');
    // What the file says stays in sight.
    expect(screen.control('Material'), isNotNull);
  });

  test('how many, which way and since when', () async {
    final ScreenDriver screen = await _open(
      _ranking(<String, Object?>{'order': 'DESC'}),
      mode: EditorMode.advanced,
    );
    await screen.edit('Rows', '25');
    expect(screen.file('size'), 25);
    await screen.edit('Rows', '1001');
    expect(screen.file('size'), 25);
    await screen.press('Lowest first');
    expect(screen.file('order'), 'asc');
    await screen.choose('Resets', 'Hourly');
    expect(screen.file('reset'), 'hourly');
    await screen.press('Include offline players');
    expect(screen.file('includeOffline'), isFalse);
    await screen.edit('Players per tick', '64');
    expect(screen.file('sample.playersPerTick'), 64);
    await screen.press('Undo change Players per tick');
    expect(screen.file('sample.playersPerTick'), isNull);
  });

  test('the texts of a row', () async {
    final ScreenDriver screen = await _open(_ranking());
    await screen.edit('Value', '&6{{ fixed(value / 72000, 1) }}h');
    expect(screen.file('format.value'), '&6{{ fixed(value / 72000, 1) }}h');
    await screen.edit('Name', '&f{{ name }}');
    expect(screen.file('format.name'), '&f{{ name }}');
    screen.expectNothingWrong();
  });

  group('in game', () {
    HudHologram hologram(ScreenDriver screen) =>
        screen.onScreen.behind.whereType<HudHologram>().single;
    List<String> rows(ScreenDriver screen) => <String>[
      for (final HudLine line in hologram(screen).lines) line.plain,
    ];
    const Map<String, Object?> hours = <String, Object?>{
      'format': <String, Object?>{
        'value': '{{ fixed(value / 72000, 1) }}h',
        'name': '&l{{ name }}',
      },
    };

    test('ten players stand in their order, equal ones by name', () async {
      final ScreenDriver screen = await _open(_ranking(hours));
      final List<String> shown = rows(screen);
      expect(shown, hasLength(11));
      expect(shown[1], '1. Cyberpwn 125.0h');
      expect(shown[3], '3. Puretie 104.2h');
      expect(shown[4], '4. SwiftSwamp 104.2h');
      expect(screen.onScreen.sidebar!.rows.first.score!.plain, '125.0h');
      screen.expectNothingWrong();
    });

    test('the hologram keeps clear of the sidebar', () async {
      final ScreenDriver screen = await _open(_ranking(hours));
      for (final (int width, int height) in <(int, int)>[
        (292, 355),
        (440, 240),
        (320, 240),
      ]) {
        final HudSheet sheet = screen.onScreen.lay(
          HudSheet(screen.sheet.font, width, height),
        );
        final HudSpot row = sheet.spots.firstWhere(
          (HudSpot spot) => spot.label!.startsWith('3.'),
        );
        expect(row.x, greaterThan(0));
        expect(
          row.x + row.width,
          lessThan(screen.onScreen.sidebar!.leftOn(sheet)),
        );
      }
    });

    test('a press on a row lets the player rise', () async {
      final ScreenDriver screen = await _open(_ranking(hours));
      final HudSpot third = screen.sheet.spots.firstWhere(
        (HudSpot spot) => spot.label!.startsWith('3.'),
      );
      expect(third.id, 'Puretie');
      await screen.pressStage(third.label!);
      expect(rows(screen)[2], startsWith('2. Puretie'));
      await screen.pressStage(rows(screen)[2]);
      expect(rows(screen)[1], startsWith('1. Puretie'));
    });

    test('the order, the size and the players count', () async {
      final ScreenDriver screen = await _open(
        _ranking(<String, Object?>{
          'order': 'asc',
          'size': 100,
          'includeOffline': false,
          'reset': 'monthly',
        }),
      );
      expect(rows(screen), hasLength(7), reason: 'six are online');
      expect(rows(screen)[1], startsWith('1. LauraPalmer'));
      expect(screen.shows('6 of 100'), isTrue);
      expect(screen.shows('Resets 20'), isTrue);
    });

    test('a hologram and a sidebar that read it show as they are', () async {
      final ScreenDriver screen = await openHud(
        WorkspaceDocKind.leaderboard,
        _ranking(hours),
        others: <(WorkspaceDocKind, String, Map<String, Object?>)>[
          (
            WorkspaceDocKind.hologram,
            'spawn-top',
            <String, Object?>{
              'schemaVersion': 3,
              'revision': 1,
              'anchor': <String, Object?>{
                'world': 'world',
                'position': <Object?>[0, 66, 0],
              },
              'lines': <Object?>[
                '&bBest players',
                '&e{{ leaderboard.leaderboard.1.name }} '
                    '{{ leaderboard.leaderboard.1.formatted }}',
              ],
              'style': <String, Object?>{},
            },
          ),
          (
            WorkspaceDocKind.scoreboard,
            'lobby',
            <String, Object?>{
              'schemaVersion': 2,
              'revision': 1,
              'select': <String, Object?>{'when': 'true', 'priority': 0},
              'presentation': <String, Object?>{
                'title': 'Lobby',
                'hideNumbers': false,
                'lines': <Object?>[
                  'You are {{ leaderboard.leaderboard.me.rank }}',
                ],
              },
            },
          ),
        ],
      );
      expect(rows(screen), <String>['Best players', 'Cyberpwn 125.0h']);
      expect(screen.shows('spawn-top'), isTrue);
      expect(screen.onScreen.sidebar!.title.plain, 'Lobby');
      expect(screen.onScreen.sidebar!.rows.single.name.plain, 'You are 2');
      await screen.pressStage('Cyberpwn 125.0h');
      expect(rows(screen).last, isNot('Cyberpwn 125.0h'));
    });

    test('a sidebar of the workspace reads the sample ranking', () async {
      final ScreenDriver screen = await openHud(
        WorkspaceDocKind.scoreboard,
        <String, Object?>{
          'schemaVersion': 2,
          'revision': 1,
          'select': <String, Object?>{'when': 'true', 'priority': 0},
          'presentation': <String, Object?>{
            'title': 'Lobby',
            'hideNumbers': false,
            'lines': <Object?>[
              '{{ leaderboard.kills.1.name }}',
              '{{ leaderboard.kills.size }}',
            ],
          },
        },
        others: <(WorkspaceDocKind, String, Map<String, Object?>)>[
          (WorkspaceDocKind.leaderboard, 'kills', _ranking()),
        ],
      );
      expect(
        screen.onScreen.sidebar!.rows.map((HudScore row) => row.name.plain),
        <String>['Cyberpwn', '10'],
      );
    });
  });
}
