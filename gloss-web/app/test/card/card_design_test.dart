/// Design of a card: the lines of its frame, its slots, and what its particles
/// follow.
library;

import 'package:gloss_editor/kinds/container_preview/card_edges.dart';
import 'package:gloss_editor/kinds/container_preview/card_painter.dart';
import 'package:gloss_editor/logic/preview_card_scene.dart';
import 'package:gloss_editor/logic/validation.dart' show HuiIssue;
import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/part_tree.dart' show PartEdits;
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../containers/containers_screen.dart';

import '../support/screen_driver.dart';

const Map<String, Object?> _card = <String, Object?>{
  'match': <String, Object?>{
    'blocks': <String>['CHEST'],
  },
  'card': <String, Object?>{'framed': true, 'title': "'Chest'"},
  'elements': <Object?>[
    <String, Object?>{'type': 'label', 'x': 0, 'y': 60, 'text': "'Hello'"},
    <String, Object?>{
      'type': 'slot',
      'x': 'i * 20 - 80',
      'y': 0,
      'size': 18,
      'index': 'i',
      'repeat': <String, Object?>{'count': 9},
    },
  ],
  'particleLayers': <Object?>[
    <String, Object?>{
      'id': 'sparks',
      'target': <String, Object?>{
        'scope': 'component',
        'component': 'element-7',
      },
      'geometry': <String, Object?>{'type': 'outline'},
      'particle': <String, Object?>{'key': 'minecraft:flame'},
    },
  ],
};

typedef _Spot = ({double x, double y});

void main() {
  Future<ScreenDriver> open() async {
    final ScreenDriver screen = await openKind(
      WorkspaceDocKind.containerPreview,
      json: _card,
    );
    screen.paint('Card');
    await screen.settle();
    return screen;
  }

  PreviewCardScene sceneOf(ScreenDriver screen) =>
      buildCardScene(screen.store.previewDoc!, screen.store.previewSim.sim);
  List<CardEdge> edges(ScreenDriver screen) =>
      cardEdges(sceneOf(screen), screen.store.previewDoc!.card);

  /// Where a place of the card is on the picture. The background of the frame
  /// is as wide as [cardEdges] says.
  _Spot at(ScreenDriver screen, double x, double y) {
    final CardPanel panel = sceneOf(screen).items[1] as CardPanel;
    final List<double> box = screen
        .paint('Card')
        .of('fillRect')
        .firstWhere((String call) => call.endsWith(cardColor(panel.color)))
        .split(' ')
        .skip(1)
        .take(4)
        .map(double.parse)
        .toList();
    final double zoom = box[2] / panel.width;
    return (
      x: box[0] + box[2] / 2 + (x - panel.x) * zoom,
      y: box[1] + box[3] / 2 - (y - panel.y) * zoom,
    );
  }

  Future<void> pull(ScreenDriver screen, String key, double x, double y) {
    final CardEdge edge = edges(screen)
        .firstWhere((CardEdge edge) => edge.key == key);
    // A little beside the middle, where no other line crosses.
    final double fromX = edge.isUpright ? edge.x : edge.x + 5;
    final double fromY = edge.isUpright ? edge.y + 5 : edge.y;
    return screen.drag(
      'Card',
      at(screen, fromX, fromY),
      at(screen, fromX + x, fromY + y),
    );
  }

  test('every line of the frame is a setting that can be dragged', () async {
    final ScreenDriver screen = await open();
    await pull(screen, 'padding', 0, -4);
    expect(screen.file('card.padding'), 11);
    expect(screen.store.undo.undoDepth, 1);
    await screen.undo();
    expect(screen.file('card.padding'), isNull);
    await pull(screen, 'titleHeight', 0, 5);
    expect(screen.file('card.titleHeight'), 22);
    await pull(screen, 'titleGap', 0, 3);
    expect(screen.file('card.titleGap'), 9);
    await pull(screen, 'borderWidth', -2, 0);
    expect(screen.file('card.borderWidth'), 5);
    final int half = edges(screen)
        .firstWhere((CardEdge edge) => edge.key == 'minHalfWidth')
        .now;
    await pull(screen, 'minHalfWidth', 10, 0);
    expect(screen.file('card.minHalfWidth'), half + 10);
  });

  test('a card without a frame has no lines', () async {
    final ScreenDriver screen = await open();
    screen.page.run(() => screen.store.previewDoc!.card = null);
    expect(edges(screen), isEmpty);
  });

  test('empty slots are marked for the slot that is open', () async {
    final ScreenDriver screen = await open();
    // Three of the nine hold something.
    int marks() => screen.paint('Card').of('strokeRect').length;
    expect(marks(), 0);
    await screen.openPart(const PartRef('elements', '1'));
    // The frame of each copy, and a mark in each empty one.
    expect(marks(), greaterThanOrEqualTo(9 + 6));
    expect(
      screen.paint('Card').texts.where((String text) => text.contains('3')),
      isNotEmpty,
    );
  });

  group('what a particle layer follows', () {
    Object? target(ScreenDriver screen) =>
        screen.file('particleLayers[0].target.component');

    test('follows an element that moves, and goes with Undo', () async {
      final ScreenDriver screen = await open();
      // Five of the frame, the label, and so the second slot.
      expect(target(screen), 'element-7');
      screen.page.run(
        () => screen.tree.move(
          screen.tree.find(const PartRef('elements', '1'))!,
          0,
        ),
      );
      await screen.settle();
      expect(target(screen), 'element-6');
      expect(screen.store.undo.undoDepth, 1);
      await screen.undo();
      expect(target(screen), 'element-7');
    });

    test('nothing is left when its element is deleted', () async {
      final ScreenDriver screen = await open();
      screen.page.run(
        () => screen.tree.delete(
          screen.tree.find(const PartRef('elements', '1'))!,
        ),
      );
      await screen.settle();
      // Without slots the frame has no tray.
      expect(target(screen), 'element-5');
      expect(
        screen.store.issues.map((HuiIssue issue) => issue.path),
        contains('particleLayers[0].target.component'),
      );
    });

    test('the frame that goes takes its numbers along', () async {
      final ScreenDriver screen = await open();
      await screen.openPart(PartRef.document);
      await screen.press('Draw card chrome');
      expect(target(screen), 'element-2');
      await screen.press('Draw card chrome');
      expect(target(screen), 'element-7');
    });

    test('is chosen by its name, or by a press on the card', () async {
      final ScreenDriver screen = await open();
      screen.page.run(
        () => screen.session.ui.openPart(
          PartRef.document,
          reveal: const JsonPath('particleLayers[0].target.component'),
        ),
      );
      await screen.settle();
      expect(screen.shows('Copy 2'), isTrue);
      await screen.press('Choose on the card');
      expect(screen.input('Card').onPress, isNotNull);
      final _Spot label = at(screen, 0, 60);
      screen.page.run(
        () => screen.input('Card').onPress!(StagePoint(label.x, label.y)),
      );
      await screen.settle();
      expect(target(screen), 'element-5');
      // The press chose nothing else, and the next one is an ordinary one.
      expect(screen.session.ui.part, PartRef.document);
      expect(screen.shows('Copy 2'), isFalse);
    });
  });
}
