import 'package:arcane_ui/arcane_ui.dart' show BoxKey, KeyPress;
import 'package:gloss_editor/kinds/container_preview/card_painter.dart';
import 'package:gloss_editor/logic/preview_sim_controls.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/document_view.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:gloss_editor/stage/world_stage_view.dart';
import 'package:gloss_editor/state/editor_store.dart' show EditorView;
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/recording_brush.dart';
import '../support/screen_driver.dart';
import 'containers_screen.dart';

const Map<String, Object?> _card = <String, Object?>{
  'match': <String, Object?>{
    'blocks': <String>['FURNACE'],
    'vars': <String, Object?>{'accent': '#FFF2A535', 'segments': 8},
  },
  'elements': <Object?>[
    <String, Object?>{
      'type': 'panel',
      'x': 0,
      'y': 0,
      'width': 40,
      'height': 20,
      'color': '#FF336699',
    },
    <String, Object?>{
      'type': 'cell',
      'x': '10 + 20',
      'y': 40,
      'size': 12,
      'color': 'cookTime > 0 ? vars.accent : #FF000000',
    },
    <String, Object?>{
      'type': 'slot',
      'x': -40,
      'y': 40,
      'size': 18,
      'index': 0,
    },
    <String, Object?>{'type': 'label', 'x': 0, 'y': -30, 'text': "'Hello'"},
  ],
};

Future<ScreenDriver> _open({double width = 1440, Object? json = _card}) async {
  final ScreenDriver screen = await openKind(
    WorkspaceDocKind.containerPreview,
    json: json,
    width: width,
  );
  screen.paint('Card');
  await screen.settle();
  return screen;
}

typedef _Spot = ({double x, double y});

/// Where a point of the card is on the picture. The panel of 40 by 20 stands
/// at 0, 0, so its rectangle tells the view.
_Spot _at(ScreenDriver screen, double x, double y) {
  final RecordingBrush brush = screen.paint('Card');
  final List<double> box = <double>[
    for (final String word
        in brush
            .of('fillRect')
            .firstWhere((String call) => call.endsWith(cardColor(0xFF336699)))
            .split(' ')
            .skip(1)
            .take(4))
      double.parse(word),
  ];
  final double zoom = box[2] / 40;
  final int panelX = screen.file('elements[0].x')! as int;
  final int panelY = screen.file('elements[0].y')! as int;
  return (
    x: box[0] + box[2] / 2 + (x - panelX) * zoom,
    y: box[1] + box[3] / 2 - (y - panelY) * zoom,
  );
}

int _steps(ScreenDriver screen) => screen.store.undo.undoDepth;

void main() {
  test('an element is moved as far as the pointer, in one step', () async {
    final ScreenDriver screen = await _open();
    await screen.drag('Card', _at(screen, 0, 0), _at(screen, 12, 5));
    expect(screen.file('elements[0].x'), 12);
    expect(screen.file('elements[0].y'), 5);
    expect(_steps(screen), 1);
    expect(screen.session.ui.part, const PartRef('elements', '0'));
    await screen.undo();
    expect(screen.file('elements[0].x'), 0);
  });

  test('a second press opens the element, or moves it', () async {
    final ScreenDriver screen = await _open(width: 900);
    final _Spot middle = _at(screen, 0, 0);
    await screen.drag('Card', middle, _at(screen, 12, 5), presses: 2);
    expect(screen.file('elements[0].x'), 12);
    expect(screen.session.ui.dockShown, isFalse);
    final _Spot moved = _at(screen, 12, 5);
    await screen.drag('Card', moved, moved, presses: 2);
    expect(screen.session.ui.dockShown, isTrue);
  });

  test('a grip resizes a panel and keeps the other corner', () async {
    final ScreenDriver screen = await _open();
    await screen.openPart(const PartRef('elements', '0'));
    await screen.drag('Card', _at(screen, 20, -10), _at(screen, 30, -20));
    expect(screen.file('elements[0].width'), 50);
    expect(screen.file('elements[0].height'), 30);
    expect(screen.file('elements[0].x'), 5);
    expect(screen.file('elements[0].y'), -5);
    expect(_steps(screen), 1);
  });

  test('a place that is calculated stays, and the stage says why', () async {
    final ScreenDriver screen = await _open();
    final Object? before = screen.file('');
    final _Spot from = _at(screen, 30, 40), to = _at(screen, 50, 40);
    screen.page.run(
      () => screen.input('Card').onPress!(StagePoint(from.x, from.y)),
    );
    await screen.settle();
    screen.expectText('Placed by an expression');
    screen.page.run(() => screen.input('Card').onMove!(StagePoint(to.x, to.y)));
    await screen.settle();
    expect(screen.file(''), before);
  });

  test('the arrows move the chosen element, further with Shift', () async {
    final ScreenDriver screen = await _open();
    await screen.openPart(const PartRef('elements', '0'));
    void press(BoxKey key, {bool shift = false}) => screen.page.run(
      () => screen.input('Card').onKey!(KeyPress(key, shift: shift)),
    );
    press(BoxKey.arrowRight);
    press(BoxKey.arrowUp, shift: true);
    await screen.settle();
    expect(screen.file('elements[0].x'), 1);
    expect(screen.file('elements[0].y'), 8);
    press(BoxKey.escape);
    await screen.settle();
    expect(screen.session.ui.part, PartRef.document);
  });

  test('an element is added, copied and deleted, each with its Undo', () async {
    final ScreenDriver screen = await _open(
      json: const <String, Object?>{
        'match': <String, Object?>{
          'blocks': <String>['CHEST'],
        },
        'elements': <Object?>[],
      },
    );
    screen.expectText('Nothing drawn yet');
    await screen.add('elements', what: 'Slot');
    expect(screen.lines('elements').single.name, '1. Slot');
    expect(screen.session.ui.part, const PartRef('elements', '0'));
    await screen.key('d', mod: true);
    expect(screen.file('elements'), hasLength(2));
    await screen.key('Delete');
    expect(screen.file('elements'), hasLength(1));
    await screen.undo();
    await screen.undo();
    await screen.undo();
    expect(screen.file('elements'), isEmpty);
  });

  test('every type has its own settings, and all share the repeat', () async {
    final ScreenDriver screen = await _open();
    await screen.openPart(const PartRef('elements', '0'));
    await screen.edit('Width', '20 * 2');
    expect(screen.file('elements[0].width'), '20 * 2');
    await screen.edit('Width', '64');
    expect(screen.file('elements[0].width'), 64);
    expect(screen.shows('Loop variable'), isFalse);
    await screen.press('Repeat');
    await screen.press('Repeat this element');
    expect(screen.file('elements[0].repeat'), <String, Object?>{
      'count': 2,
      'var': 'i',
    });
    await screen.edit('Loop variable', 'step');
    expect(screen.file('elements[0].repeat.var'), 'step');
    await screen.press('Repeat this element');
    expect(screen.file('elements[0].repeat'), isNull);

    await screen.openPart(const PartRef('elements', '2'));
    await screen.edit('Index', '4');
    expect(screen.file('elements[2].index'), 4);
    await screen.openPart(const PartRef('elements', '3'));
    await screen.edit('Text', "'Bye'");
    expect(screen.file('elements[3].text'), "'Bye'");
    expect(screen.lines('elements').last.note, "'Bye'");
  });

  test('a color is a constant or a calculation', () async {
    final ScreenDriver screen = await _open();
    await screen.openPart(const PartRef('elements', '0'));
    await screen.press('Use an expression');
    await screen.edit('Color', 'vars.accent');
    expect(screen.file('elements[0].color'), 'vars.accent');
    expect(screen.shows('Pick a color'), isFalse);
    await screen.edit('Color', '#FF112233');
    await screen.press('Pick a color');
    expect(screen.shows('Use an expression'), isTrue);
    expect(screen.file('elements[0].color'), '#FF112233');
  });

  test('what the card belongs to, its box and its targets', () async {
    final ScreenDriver screen = await _open();
    await screen.openPart(PartRef.document);
    await screen.press('Draw card chrome');
    expect(screen.file('card'), <String, Object?>{'framed': true});
    await screen.edit('Title', "'Furnace'");
    expect(screen.file('card.title'), "'Furnace'");
    await screen.edit('Padding', '9');
    expect(screen.file('card.padding'), 9);
    await screen.press('Draw card chrome');
    expect(screen.file('card'), isNull);

    await screen.add('targets');
    expect(screen.lines('targets').single.name, 'Target 1');
    await screen.pick('Blocks', 'smoker');
    expect(screen.file('variants[0].blocks'), <Object?>['SMOKER']);
    expect(screen.lines('targets').single.note, 'SMOKER');
    // The server reads both from the card alone.
    expect(screen.control('Special'), isNull);
    expect(screen.control('Priority'), isNull);
    await screen.openPart(PartRef.document);
    await screen.edit('Priority', '5');
    expect(screen.file('match.priority'), 5);
  });

  test('Play has another target and writes nothing', () async {
    final ScreenDriver screen = await _open();
    final Object? before = screen.file('');
    await screen.press('Play');
    expect(
      screen.page.widgets<WorldStageView>().first.world.stage['card/container'],
      isNotNull,
    );
    await screen.press('Step one second');
    await screen.press('Target: Furnace');
    await screen.press('Brewing stand');
    expect(screen.file(''), before);
    expect(screen.store.canUndo, isFalse);
  });

  test('a phone has the card, its settings and the simulation', () async {
    final ScreenDriver screen = await _open(width: 390);
    expect(screen.page.faults, isEmpty);
    await screen.drag('Card', _at(screen, 0, 0), _at(screen, 10, 0));
    expect(screen.file('elements[0].x'), 10);
    for (final String tab in <String>['Simulation', 'Properties', 'Play']) {
      await screen.press(tab);
      expect(screen.page.faults, isEmpty, reason: tab);
    }
  });

  group('simulation', () {
    Future<(ScreenDriver, PreviewSimController)> open({
      double width = 1440,
    }) async {
      final ScreenDriver screen = await _open(width: width);
      if (width < 1000) {
        screen.page.run(() => screen.session.showView(EditorView.visual));
      }
      await screen.settle();
      await screen.press('Simulation');
      return (screen, screen.store.previewSim);
    }

    test('a value is pinned when it is changed, and let go again', () async {
      final (ScreenDriver screen, PreviewSimController sim) = await open();
      final Object? before = screen.file('');
      final String label = previewSimVarLabel('burnTime');
      await screen.edit(label, '120');
      expect(sim.sim.overrides['burnTime'], 120);
      await screen.press('Step one second');
      expect(sim.sim.variable('burnTime'), 120);
      await screen.press('Unpin $label');
      expect(sim.sim.overrides, isEmpty);
      await screen.press('Pin $label');
      expect(sim.sim.overrides, contains('burnTime'));
      await screen.press('Unpin all');
      expect(sim.sim.overrides, isEmpty);
      expect(screen.file(''), before);
    });

    test('a running value waits while somebody types', () async {
      final (ScreenDriver screen, PreviewSimController sim) = await open();
      final String label = previewSimVarLabel('cookTime');
      String shown() => screen.page.field(label).value;
      Future<void> run() {
        sim.tick(20);
        return screen.settle();
      }

      final String before = shown();
      await run();
      expect(shown(), isNot(before));
      await screen.type(label, '');
      await run();
      expect(shown(), '');
      await screen.type(label, '80');
      expect(sim.sim.overrides['cookTime'], 80);
      await screen.press('Unpin $label');
      await run();
      expect(shown(), isNot('80'));
    });

    test('an item goes into a slot and out again', () async {
      final (ScreenDriver screen, PreviewSimController sim) = await open();
      await screen.press('Items 3 slots');
      await screen.edit('Count of slot 0', '12');
      expect(previewSimSlotAt(sim.sim.slotItems, 0)?.count, 12);
      await screen.pick('Slot 0', '');
      expect(previewSimSlotAt(sim.sim.slotItems, 0), isNull);
      await screen.press('Reset the simulated state');
      expect(previewSimSlotAt(sim.sim.slotItems, 0), isNotNull);
    });

    test('a step moves the clock by a second and writes nothing', () async {
      final (ScreenDriver screen, PreviewSimController sim) = await open();
      final double time = sim.sim.time;
      await screen.press('Step one second');
      expect(sim.sim.time, time + 20);
      expect(screen.store.canUndo, isFalse);
    });

    test('another target has other values', () async {
      final (ScreenDriver screen, PreviewSimController sim) = await open();
      expect(sim.category, 'furnace');
      await screen.press('Target: Furnace');
      await screen.press('Brewing stand');
      expect(sim.category, 'brewing');
      expect(screen.shows(previewSimVarLabel('cookTime')), isFalse);
      await screen.press('Target: Brewing stand');
      await screen.press('Follow Match');
      expect(sim.category, 'furnace');
      expect(screen.store.canUndo, isFalse);
    });
  });
}
