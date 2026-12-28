/// A world panel in the world: where it hangs, who may press it, and its
/// numbers as handles.
library;

import 'dart:convert';

import 'package:block_stage/block_stage.dart' hide StageFrame;
import 'package:gloss_editor/kinds/flow_map/panel_ground.dart';
import 'package:gloss_editor/kinds/flow_map/panel_stage.dart';
import 'package:gloss_editor/logic/world/panel_place.dart';
import 'package:gloss_editor/model/model.dart' show HuiMenu;
import 'package:gloss_editor/model/runtime_panel_definition.dart';
import 'package:gloss_editor/preview/menu_place.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:gloss_editor/stage/world_controller.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/state/workspace_panel.dart';
import 'package:test/test.dart';

import '../menus/menus_screen.dart' show button, menuOf;
import '../support/screen_driver.dart';
import '../world/world_reading.dart';
import 'containers_screen.dart' as documents show openKind;

const String _uuid = '11111111-2222-4333-8444-555555555555';
const String _player = '069a79f4-44e9-4726-a5be-fca90e38aaf5';

Map<String, Object?> _board({
  Map<String, Object?> at = const <String, Object?>{},
  Map<String, Object?> follow = const <String, Object?>{},
  Map<String, Object?> seen = const <String, Object?>{},
  Object? show = true,
  String root = 'hub',
}) => <String, Object?>{
  'schemaVersion': 1,
  'id': 'spawn',
  'uuid': _uuid,
  'revision': 1,
  'rootMenuId': root,
  'transform': <String, Object?>{
    'worldKey': 'minecraft:overworld',
    'worldUuid': _uuid,
    'x': 10,
    'y': 70,
    'z': -4,
    'yaw': 0,
    'pitch': 0,
    'roll': 0,
    'scale': 1,
    ...at,
  },
  'follow': <String, Object?>{
    'mode': 'none',
    'targetPlayerUuid': null,
    'rotation': 'fixed',
    ...follow,
  },
  'visibility': <String, Object?>{
    'mode': 'public',
    'viewPermission': null,
    'interactPermission': null,
    'viewRange': panelViewRange,
    'interactionRange': panelPressRange,
    ...seen,
  },
  'show': show,
};

Map<String, Object?> _button(String id, String action, double x) => button(
  id,
  x,
  0,
  text: id,
  actions: <Object?>[
    action.startsWith('/')
        ? <String, Object?>{
            'type': 'command',
            'command': action,
            'source': 'player',
            'trigger': 'any',
          }
        : <String, Object?>{
            'type': 'navigate',
            'mode': 'push',
            'target': action,
          },
  ],
);

final Map<String, Object?> _hub = menuOf(
  <Object?>[_button('Shop', 'shop', -1), _button('Exit', '/spawn', 1)],
  <String, Object?>{
    'offset': <num>[0, 1.7, 0],
  },
);

final Map<String, Object?> _shop = menuOf(
  <Object?>[_button('Buy', '/buy', 0)],
  <String, Object?>{
    'offset': <num>[0, 1.7, 0],
  },
);

Future<ScreenDriver> _open(
  Map<String, Object?>? board, {
  bool play = true,
}) async {
  final ScreenDriver screen = await documents.openKind(
    WorkspaceDocKind.panel,
    json: jsonDecode(
      encodeWorkspacePanel(
        WorkspacePanelData(
          runtimeBoardId: board?['id'] as String?,
          runtimeBoard: board,
        ),
      ),
    ),
    others: <String, (WorkspaceDocKind, Object)>{
      'hub': (WorkspaceDocKind.menu, _hub),
      'shop': (WorkspaceDocKind.menu, _shop),
    },
  );
  if (board == null) return screen;
  if (play) {
    await screen.press('Play');
  } else {
    await screen.openPart(const PartRef('world', 'panel'));
  }
  await screen.see();
  await screen.ticks(0);
  await screen.ticks(0);
  return screen;
}

extension on ScreenDriver {
  Vector3 get panel {
    final Vector3 shop = written('menu/Shop')!.place;
    return shop.lerp(written('menu/Exit')!.place, .5);
  }

  Vector3 get steve => figure('player')!.place.apply(Vector3.zero);

  Object? number(String path) => value('runtimeBoard.$path');

  Future<void> player() async {
    await press('Player');
    await see();
    await ticks(1);
  }

  Future<void> stand(Vector3 feet, {double yaw = 0}) async {
    page.run(() {
      world.walk.stand(feet, yaw: yaw, pitch: 0);
      world.rig.advance(.05);
    });
    await see();
    await ticks(1);
  }

  /// Pulls [key] with several moves and lets go, or takes it back.
  Future<void> dragged(
    String key, {
    double x = 0,
    double y = 0,
    bool keeps = true,
  }) async {
    await see();
    final List<double> ends = (thing(key)! as StageLines).ends;
    final ScreenPoint at = world.seen!.locate(
      Vector3(
        ends[ends.length - 3],
        ends[ends.length - 2],
        ends[ends.length - 1],
      ),
    )!;
    page.run(() {
      final WorldHold hold = world.onHold!(StagePoint(at.x, at.y))!;
      for (final double part in const <double>[.3, .6, 1]) {
        hold.move(StagePoint(at.x + x * part, at.y + y * part));
      }
      hold.end(keeps: keeps);
    });
    await settle();
    await ticks(0);
  }
}

RuntimePanelDefinition _read(Map<String, Object?> board) =>
    RuntimePanelDefinition.fromJson(board);

void main() {
  group('Where it hangs', () {
    final HuiMenu menu = HuiMenu.fromJson(_hub);

    test('its scale and the size of the server count together', () {
      final RuntimePanelTransform at = _read(
        _board(at: <String, Object?>{'scale': 2}),
      ).transform;
      final MenuPlace place = panelMenuPlace(
        menu,
        at,
        place: Vector3.zero,
        uiScale: 1.5,
      );
      expect(place.scale, 3);
      expect(place.origin.y, closeTo(1.7, 1e-9));
    });

    test('a small move stays on the same meadow, a large one takes it', () {
      final PanelGround first = PanelGround.of(const Vector3(10, 71.7, -4));
      expect(
        first.onStage(const Vector3(10, 70, -4)),
        const Vector3(.5, 0, .5),
      );
      expect(
        first.inWorld(first.onStage(const Vector3(3, 4, 5))),
        const Vector3(3, 4, 5),
      );
      expect(PanelGround.of(const Vector3(12, 72, -4), first), same(first));
      expect(
        PanelGround.of(const Vector3(40, 72, -4), first),
        isNot(same(first)),
      );
      expect(
        PanelGround.of(const Vector3(10, 60, -4), first),
        isNot(same(first)),
      );
    });

    test('one that follows is counted from the feet', () {
      final RuntimePanelDefinition board = _read(
        _board(
          at: <String, Object?>{'x': 0, 'y': 1, 'z': 2},
          follow: <String, Object?>{
            'mode': 'player',
            'targetPlayerUuid': _player,
            'rotation': 'yaw',
          },
        ),
      );
      final RuntimePanelTransform at = panelTransformFor(
        board,
        feet: const Vector3(5, 0, 5),
        yaw: 180,
      );
      expect(at.x, closeTo(5, 1e-9));
      expect(at.y, 1);
      expect(at.z, closeTo(3, 1e-9));
      expect(at.yaw, 180);
    });
  });

  group('Play', () {
    test('a flow map without a panel has none', () async {
      final ScreenDriver screen = await _open(null);
      expect(screen.shows('Play'), isFalse);
      expect(screen.shows('World panel'), isFalse);
    });

    test('its menu hangs in the world, and a press runs', () async {
      final ScreenDriver screen = await _open(_board());
      screen.expectText('Nothing fired yet');
      expect(screen.steve.distanceTo(screen.panel), lessThan(4));
      await screen.pressOn('menu/Exit');
      screen.expectText('/spawn');
      await screen.pressOn('menu/Shop');
      await screen.ticks(1);
      expect(screen.written('menu/Buy'), isNotNull);
      expect(screen.written('menu/Exit'), isNull);
      screen.page.mustBeSound();
    });

    test('the player walks to the ground that is pressed', () async {
      final ScreenDriver screen = await _open(_board());
      final Vector3 from = screen.steve;
      await screen.pressIn(from + const Vector3(1.5, 0, 0));
      await screen.ticks(40);
      expect(screen.steve.distanceTo(from), closeTo(1.5, .2));
    });

    test('only somebody near enough presses it', () async {
      final ScreenDriver screen = await _open(
        _board(seen: <String, Object?>{'interactionRange': 2}),
      );
      await screen.pressOn('menu/Exit');
      screen.expectText('Nothing fired yet');
      await screen.player();
      final Vector3 middle = screen.panel;
      final Vector3 feet = Vector3(middle.x, 0, middle.z);
      await screen.stand(feet + const Vector3(0, 0, -1));
      await screen.pressOn('menu/Exit');
      screen.expectText('/spawn');
    });

    test('from too far away nobody sees it', () async {
      final ScreenDriver screen = await _open(
        _board(seen: <String, Object?>{'viewRange': 6, 'interactionRange': 4}),
      );
      expect(screen.written('menu/Exit'), isNotNull);
      await screen.player();
      await screen.stand(const Vector3(.5, 0, -8));
      expect(screen.written('menu/Exit'), isNull);
      screen.expectText('Too far away to be seen');
    });

    test('the sample takes the permissions away', () async {
      final ScreenDriver screen = await _open(_board());
      await screen.own(PanelStage.access, 'sees');
      await screen.pressOn('menu/Exit');
      screen
        ..expectText('Nothing fired yet')
        ..expectText('May not press it');
      await screen.own(PanelStage.access, 'none');
      expect(screen.written('menu/Exit'), isNull);
    });

    test('a hidden one is not there', () async {
      final ScreenDriver screen = await _open(
        _board(seen: <String, Object?>{'mode': 'hidden'}),
      );
      expect(screen.written('menu/Exit'), isNull);
    });

    test('one that follows goes along with him', () async {
      final ScreenDriver screen = await _open(
        _board(
          at: <String, Object?>{'x': 0, 'y': 0, 'z': 3},
          follow: <String, Object?>{
            'mode': 'player',
            'targetPlayerUuid': _player,
            'rotation': 'yaw',
          },
        ),
      );
      final Vector3 way = screen.panel - screen.steve;
      expect(Vector3(way.x, 0, way.z).length, closeTo(3, .01));
      await screen.pressIn(screen.steve + const Vector3(2, 0, 0));
      await screen.ticks(5);
      final Vector3 later = screen.panel - screen.steve;
      expect(Vector3(later.x, 0, later.z).length, closeTo(3, .01));
    });
  });

  group('Design', () {
    test(
      'the page of the panel stands in the world, the map does not',
      () async {
        final ScreenDriver screen = await _open(_board(), play: false);
        expect(screen.written('menu/Exit'), isNotNull);
        await screen.press('Flow map');
        expect(screen.page.widgets<PanelStage>(), isEmpty);
        await screen.press('World panel');
        expect(screen.page.widgets<PanelStage>(), hasLength(1));
      },
    );

    test('a press fires nothing', () async {
      final ScreenDriver screen = await _open(_board(), play: false);
      final int before = screen.session.open!.store.undo.undoDepth;
      await screen.pressOn('menu/Shop');
      await screen.ticks(1);
      expect(screen.written('menu/Buy'), isNull);
      expect(screen.session.open!.store.undo.undoDepth, before);
    });

    for (final (String handle, String path, double x, double y)
        in const <(String, String, double, double)>[
          ('lines/foot', 'transform.x', 60, 0),
          ('lines/height', 'transform.y', 0, -40),
          ('lines/turn', 'transform.yaw', 60, 0),
          ('lines/press', 'visibility.interactionRange', 0, -20),
        ]) {
      test('$handle sets $path in one step', () async {
        final ScreenDriver screen = await _open(
          _board(seen: <String, Object?>{'interactionRange': 4}),
          play: false,
        );
        final Object? before = screen.number(path);
        final int steps = screen.session.open!.store.undo.undoDepth;
        if (path.startsWith('transform')) {
          await screen.dragged(handle);
          expect(screen.number(path), before, reason: 'it was only taken');
        }
        await screen.dragged(handle, x: x, y: y, keeps: false);
        expect(screen.number(path), before);
        await screen.dragged(handle, x: x, y: y);
        expect(screen.number(path), isNot(before));
        expect(screen.session.open!.store.undo.undoDepth, steps + 1);
        await screen.undo();
        expect(screen.number(path), before);
      });
    }
  });
}
