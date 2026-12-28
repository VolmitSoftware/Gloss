/// The locator bar with the waypoint, from the eyes of a player who looks for
/// it.
library;

import 'package:block_stage/block_stage.dart' show StageFrame;
import 'package:gloss_editor/kinds/waypoint/waypoint_stage.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart';
import 'package:gloss_editor/stage/hud/hud_view.dart';
import 'package:gloss_editor/stage/hud/parts/hotbar.dart';
import 'package:gloss_editor/stage/world_controller.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'hud_screen.dart';

Map<String, Object?> _waypoint([
  Map<String, Object?> more = const <String, Object?>{},
]) => <String, Object?>{
  'schemaVersion': 1,
  'revision': 1,
  'anchor': <String, Object?>{'world': 'world', 'x': 0, 'y': 64, 'z': 0},
  'color': '#ffaa00',
  'style': 'default',
  'range': 0,
  'show': true,
  ...more,
};

Future<ScreenDriver> _open([
  Map<String, Object?> more = const <String, Object?>{},
  double width = 1440,
]) => openHud(WorkspaceDocKind.waypoint, _waypoint(more), width: width);

HudDot _dot(ScreenDriver screen) => screen.onScreen.hotbar!.dots!.single;

Future<void> _away(ScreenDriver screen, double blocks) {
  screen.page.run(
    () => screen.session.sample.setExtra(
      WorkspaceDocKind.waypoint,
      WaypointSample.distance,
      blocks,
    ),
  );
  return screen.settle();
}

void main() {
  test('the dot stands in the middle, in the colour of the file', () async {
    final ScreenDriver screen = await _open();
    final HudDot dot = _dot(screen);
    expect(dot.angle, closeTo(0, .01));
    expect((dot.sprite, dot.color, dot.pitch), ('default_0', 0xFFAA00, 0));
    expect(screen.shows('96 blocks away'), isTrue);
    expect(
      screen.sheet.marks.whereType<HudImage>().map((HudImage it) => it.sprite),
      containsAll(<String>[
        'hud/locator_bar_background',
        'hud/locator_bar_dot/default_0',
      ]),
    );
    expect(
      screen.sheet.marks.whereType<HudImage>().any(
        (HudImage it) => it.sprite.startsWith('hud/experience_bar'),
      ),
      isFalse,
      reason: 'the locator bar takes its place',
    );
    screen.expectNothingWrong();
  });

  test('its picture changes with the distance', () async {
    final ScreenDriver screen = await _open();
    for (final (double blocks, String sprite) in const <(double, String)>[
      (120, 'default_0'),
      (180, 'default_1'),
      (300, 'default_2'),
      (400, 'default_3'),
    ]) {
      await _away(screen, blocks);
      expect(_dot(screen).sprite, sprite, reason: '$blocks');
    }
  });

  test('beyond the range only the direction is known', () async {
    final ScreenDriver screen = await _open(<String, Object?>{'range': 64});
    expect(screen.shows('Only the direction beyond 64 blocks'), isTrue);
    expect(_dot(screen).sprite, 'default_3');
    await _away(screen, 40);
    expect(screen.shows('Only the direction'), isFalse);
    expect(_dot(screen).sprite, 'default_0');
  });

  test('a press on the dot turns the player to it', () async {
    final ScreenDriver screen = await _open();
    final WorldController world = screen.page.widgets<HudView>().single.world;
    Future<void> draw() {
      screen.page.run(
        () => world.seen = StageFrame.of(
          world.stage,
          eye: world.walk.eye,
          time: 0,
          width: 640,
          height: 480,
        ),
      );
      return screen.settle();
    }

    world.walk.stand(world.walk.feet, yaw: 140);
    await draw();
    expect(_dot(screen).angle, closeTo(40, .1));
    await screen.pressStage('Look at the waypoint');
    world.walk.advance(2);
    await draw();
    expect(_dot(screen).angle, closeTo(0, .1));
  });

  test('a style that nobody brings shows the fallback', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      'style': 'trails:quest',
      'fallbackStyle': 'bowtie',
    });
    await _away(screen, 20);
    expect(_dot(screen).sprite, 'bowtie');
    expect(screen.shows('No entry is called "trails:quest"'), isTrue);
  });

  test('a style of the workspace shows its own pictures', () async {
    final ScreenDriver screen = await openHud(
      WorkspaceDocKind.waypoint,
      _waypoint(<String, Object?>{'style': 'trails:quest'}),
      others: <(WorkspaceDocKind, String, Map<String, Object?>)>[
        (
          WorkspaceDocKind.glyph,
          'trail',
          <String, Object?>{
            'schemaVersion': 1,
            'revision': 1,
            'namespace': 'trails',
            'font': 'icons',
            'waypointStyles': <Object?>[
              <String, Object?>{
                'id': 'quest',
                'nearDistance': 50,
                'farDistance': 80,
                'sprites': <Object?>[
                  <String, Object?>{'id': 'near', 'image': 'near.png'},
                  <String, Object?>{'id': 'far', 'image': 'far.png'},
                ],
              },
            ],
          },
        ),
      ],
    );
    expect(_dot(screen).sprite, 'far');
    await _away(screen, 20);
    expect(_dot(screen).sprite, 'near');
    expect(screen.shows('No entry is called'), isFalse);
  });

  test('from outside one sees the player and the place', () async {
    final ScreenDriver screen = await _open(<String, Object?>{'range': 24});
    await screen.press('Orbit');
    final HudView view = screen.page.widgets<HudView>().single;
    expect(view.now().hotbar, isNull);
    expect(view.crosshair, isFalse);
    expect(
      view.world.stage.things.map((Object thing) => '$thing'),
      hasLength(3),
      reason: 'the player, the place and the range',
    );
    await screen.press('Player');
    expect(_dot(screen).angle, closeTo(0, .1));
    expect(view.world.stage.things, isEmpty);
    screen.expectNothingWrong();
  });

  test('a show condition that is false hides it', () async {
    final ScreenDriver screen = await _open(<String, Object?>{'show': false});
    expect(
      screen.shows('The show condition is false for this sample.'),
      isTrue,
    );
  });
}
