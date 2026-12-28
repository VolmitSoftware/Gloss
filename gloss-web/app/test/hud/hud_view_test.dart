/// The canvas of the player's screen over a stage of the world.
library;

import 'package:arcane_ui/arcane_ui.dart';
import 'package:gloss_editor/session/document_view.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart';
import 'package:gloss_editor/stage/hud/hud_view.dart';
import 'package:gloss_editor/stage/hud/parts/chest.dart';
import 'package:gloss_editor/stage/hud/parts/hologram.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:gloss_editor/stage/world_pack.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/memory_host.dart';
import '../support/recording_brush.dart';
import '../support/screen_driver.dart';
import 'hud_screen.dart';

final String _sprites = '$worldPackFolder/screen/sprites.png';

void main() {
  test('sprites that come after the first frame are painted', () async {
    final ScreenDriver screen = await openHud(
      WorkspaceDocKind.hologram,
      <String, Object?>{
        'schemaVersion': 3,
        'style': <String, Object?>{},
        'lines': <Object?>['Welcome'],
      },
    );
    await screen.press('Player');
    final DrawnPicture canvas = screen.canvas;
    final MemoryPictures pictures =
        screen.session.host.pictures as MemoryPictures;

    RecordingBrush paint() {
      final RecordingBrush brush = RecordingBrush(width: 640, height: 480);
      screen.page.run(() => canvas.paint(brush, 640, 480));
      return brush;
    }

    expect(paint().of('image'), isEmpty);
    expect(pictures.missing, contains(_sprites));

    int frames = 0;
    canvas.repaint.addListener(() => frames++);
    screen.page.run(() => pictures.arrive(_sprites, 512, 512));
    expect(frames, greaterThan(0));
    // The bar itself, the frame of the slot in hand, hearts and food.
    expect(paint().of('image').length, greaterThan(20));
  });

  test('a press is told once the page has moved the focus', () async {
    final ScreenDriver screen = await openHud(
      WorkspaceDocKind.names,
      <String, Object?>{
        'schemaVersion': 1,
        'revision': 1,
        'entities': <String, Object?>{'creeper': 'Boomer', 'pig': 'Oinker'},
      },
    );
    String name() => screen.onScreen.behind
        .whereType<HudHologram>()
        .single
        .lines
        .first
        .plain;
    expect(name(), 'Boomer');
    final HudSpot spot = screen.sheet.spots.firstWhere(
      (HudSpot spot) => spot.label == 'Boomer',
    );
    final StagePoint at = StagePoint(
      (spot.x + spot.width / 2) * 2,
      (spot.y + spot.height / 2) * 2,
    );
    screen.page.run(() {
      screen.canvas.input.onPress!(at);
      expect(name(), 'Boomer');
    });
    await screen.settle();
    expect(name(), 'Oinker');

    screen.page.run(() {
      screen.canvas.input.onPress!(at);
      screen.canvas.input.onRelease!(at);
      expect(name(), 'Boomer');
    });
    await screen.settle();
    expect(name(), 'Boomer');
  });

  test('a menu lies sharp over everything else, which is blurred', () async {
    final ScreenDriver screen = await openHud(
      WorkspaceDocKind.inventory,
      <String, Object?>{
        'schemaVersion': 1,
        'revision': 1,
        'title': 'Shop',
        'resolution': '9x1',
        'mask': <String>['#########'],
        'keys': <String, Object?>{},
        'slots': <String, Object?>{
          '0': <String, Object?>{
            'type': 'button',
            'icon': <String, Object?>{
              'type': 'item',
              'item': 'minecraft:stone',
              'name': 'Go',
            },
            'actions': <Object?>[
              <String, Object?>{'type': 'message', 'message': 'Hello'},
              <String, Object?>{
                'type': 'dialog',
                'kind': 'notice',
                'title': 'News',
                'body': <Object?>['Read this'],
                'buttons': <Object?>[
                  <String, Object?>{'label': 'Fine', 'actions': <Object?>[]},
                ],
              },
            ],
          },
        },
      },
    );
    screen.page.run(() => screen.session.showView(EditorView.preview));
    await screen.settle();
    List<DrawnPicture> canvases() => <DrawnPicture>[
      for (final PlatformSlot<DrawnPicture> slot
          in screen.page.widgets<PlatformSlot<DrawnPicture>>())
        if (!slot.data.inverts) slot.data,
    ];
    List<String> letters(DrawnPicture canvas) {
      final RecordingBrush brush = RecordingBrush(width: 640, height: 480);
      screen.page.run(() => canvas.paint(brush, 640, 480));
      return brush.calls;
    }

    // A chest does not blur.
    expect(canvases(), hasLength(1));
    await screen.pressStage('Slot 0, Go');
    expect(canvases(), hasLength(2));
    final HudSheet sheet = screen.sheet;
    expect(sheet.behind, inExclusiveRange(0, sheet.marks.length));
    expect(
      sheet.marks
          .take(sheet.behind)
          .whereType<HudWords>()
          .map((HudWords words) => words.line.plain),
      contains('Hello'),
    );
    expect(
      sheet.marks
          .skip(sheet.behind)
          .whereType<HudWords>()
          .map((HudWords words) => words.line.plain),
      allOf(contains('News'), isNot(contains('Hello'))),
    );
    expect(letters(canvases().first), isNot(letters(canvases().last)));

    expect(
      screen.page
          .widgets<StyledBox>()
          .singleWhere((StyledBox box) => box.id == HudView.screen)
          .tabIndex,
      -1,
    );
    // The pressed slot is gone, and the keys still go to the screen.
    await screen.key('Escape');
    expect(canvases(), hasLength(1));
    expect(screen.onScreen.window, isA<HudChest>());
  });
}
