import 'dart:convert';
import 'dart:typed_data';

import 'package:arcane_ui/arcane_ui.dart' show BoxKey, KeyPress, PageFile;
import 'package:gloss_editor/kinds/flow_map/flow_board.dart';
import 'package:gloss_editor/kinds/flow_map/flow_parts.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/theme.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/state/workspace_panel.dart';
import 'package:test/test.dart';

import '../support/recording_brush.dart';
import '../support/screen_driver.dart';
import 'containers_screen.dart';

import 'package:gloss_editor/state/editor_store.dart'
    show StoreDocuments, StoreCode;

import 'flow_screen.dart';

void main() {
  group('the board', () {
    test('shows the menus, their routes and what is wrong', () async {
      final ScreenDriver screen = await openFlow();
      final List<String> texts = screen.paint(flowMap).texts;
      expect(texts, containsAll(<String>['Hub', 'Shop', 'Warps', 'Secret']));
      expect(texts, contains('push → shop'));
      expect(texts, contains('sale · dangling'));
      expect(texts, containsAll(<String>['Orphan', 'Back']));
      expect(texts, contains('No navigation actions'));
      screen.expectText('4 menus, 5 routes, 1 needs attention');
    });

    test('small it shows names alone, at a size that can be read', () async {
      final ScreenDriver screen = await openFlow();
      final RecordingBrush brush = screen.paint(
        flowMap,
        width: 380,
        height: 260,
      );
      expect(
        brush.texts,
        unorderedEquals(<String>['Hub', 'Shop', 'Warps', 'Secret', 'Back']),
      );
      expect(brush.textSizes, everyElement(greaterThanOrEqualTo(11)));
    });

    test('an id that is the name does not stand under it', () async {
      final ScreenDriver screen = await openFlow();
      final List<String> texts = screen.paint(flowMap).texts;
      expect(screen.node('Shop').runtimeId, 'shop');
      expect(texts.where((String text) => text == 'shop'), isEmpty);
    });

    test('has the ground of the page', () async {
      final ScreenDriver screen = await openFlow();
      screen.page.run(() => screen.session.setTheme(ThemeChoice.light));
      await screen.settle();
      final RecordingBrush light = screen.paint(flowMap);
      expect(light.palette.dark, isFalse);
      screen.page.run(() => screen.session.setTheme(ThemeChoice.dark));
      await screen.settle();
      expect(screen.paint(flowMap).palette.dark, isTrue);
    });

    test('a press chooses a menu, and a second one opens it', () async {
      final ScreenDriver screen = await openFlow();
      screen.paint(flowMap);
      final ({double x, double y}) at = screen.head('Shop');
      screen.page.run(
        () => screen.input(flowMap).onPress!(StagePoint(at.x, at.y)),
      );
      screen.page.run(
        () => screen.input(flowMap).onRelease!(StagePoint(at.x, at.y)),
      );
      await screen.settle();
      expect(screen.session.ui.part, flowMenuRef(screen.node('Shop').id));
      expect(screen.store.canUndo, isFalse);
      screen.page.run(
        () =>
            screen.input(flowMap).onPress!(StagePoint(at.x, at.y, presses: 2)),
      );
      screen.page.run(
        () => screen.input(flowMap).onRelease!(StagePoint(at.x, at.y)),
      );
      await screen.settle();
      expect(screen.store.workspace.active!.title, 'Shop');
    });

    test('a menu is dragged in one step, and the others stay', () async {
      final ScreenDriver screen = await openFlow();
      screen.paint(flowMap);
      final FlowNode hub = screen.node('Hub'), warps = screen.node('Warps');
      final ({double x, double y}) from = screen.head('Hub');
      await screen.drag(flowMap, from, (x: from.x + 60, y: from.y + 30));
      expect(screen.place('Hub')!.x, greaterThan(hub.x + 50));
      expect(screen.place('Hub')!.y, greaterThan(hub.y + 25));
      expect(screen.place('Warps')!.x, warps.x);
      await screen.undo();
      expect(screen.store.panelDoc!.positions, isEmpty);
      expect(screen.store.canUndo, isFalse);
    });

    test('a second press that moves is a drag', () async {
      final ScreenDriver screen = await openFlow();
      screen.paint(flowMap);
      final FlowNode hub = screen.node('Hub');
      final ({double x, double y}) from = screen.head('Hub');
      await screen.drag(flowMap, from, (x: from.x + 60, y: from.y), presses: 2);
      expect(screen.place('Hub')!.x, greaterThan(hub.x + 50));
      expect(screen.session.ui.part, flowMenuRef(hub.id));
    });

    test('Escape takes a drag back', () async {
      final ScreenDriver screen = await openFlow();
      screen.paint(flowMap);
      final ({double x, double y}) from = screen.head('Hub');
      final StageInput input = screen.input(flowMap);
      screen.page.run(() => input.onPress!(StagePoint(from.x, from.y)));
      screen.page.run(() => input.onMove!(StagePoint(from.x + 80, from.y)));
      expect(screen.store.panelDoc!.positions, isNotEmpty);
      screen.page.run(() => input.onRelease!(null));
      expect(screen.store.panelDoc!.positions, isEmpty);
    });

    test('Arrange lays them out again, in one step', () async {
      final ScreenDriver screen = await openFlow();
      expect(screen.enabled('Arrange'), isFalse);
      screen.paint(flowMap);
      final ({double x, double y}) from = screen.head('Hub');
      await screen.drag(flowMap, from, (x: from.x + 60, y: from.y + 30));
      final double moved = screen.node('Hub').x;
      await screen.press('Arrange');
      expect(screen.node('Hub').x, isNot(moved));
      expect(screen.enabled('Arrange'), isFalse);
      await screen.undo();
      expect(screen.node('Hub').x, moved);
    });

    test('a folder is a scope of its own and forgets the places', () async {
      final ScreenDriver screen = await openFlow();
      screen.paint(flowMap);
      final ({double x, double y}) from = screen.head('Hub');
      await screen.drag(flowMap, from, (x: from.x + 60, y: from.y));
      await screen.choose('Scope, All folders', 'Events');
      expect(screen.board.nodes.map((FlowNode node) => node.title), <String>[
        'Secret',
      ]);
      expect(screen.store.panelDoc!.positions, isEmpty);
      screen.expectText('1 menu, 0 routes');
      await screen.undo();
      expect(screen.board.nodes, hasLength(4));
      expect(screen.store.panelDoc!.positions, hasLength(4));
    });

    test('an empty folder has the way to all of them', () async {
      final ScreenDriver screen = await openFlow(inFolder: true);
      screen.page.run(() {
        final Workspace workspace = screen.store.workspace;
        workspace.moveDocument(screen.node('Secret').id, null);
      });
      await screen.settle();
      screen.expectText('No menus in this folder');
      await screen.press('Show all folders');
      expect(screen.board.nodes, hasLength(4));
    });

    test('the keys go from menu to menu, move and open one', () async {
      final ScreenDriver screen = await openFlow();
      screen.paint(flowMap);
      bool key(BoxKey key, {bool shift = false}) {
        bool used = false;
        screen.page.run(
          () =>
              used = screen.input(flowMap).onKey!(KeyPress(key, shift: shift)),
        );
        return used;
      }

      expect(key(BoxKey.arrowRight), isTrue);
      final String first = flowMenuOf(screen.session.ui.part)!;
      final double x = screen.board.byId[first]!.x;
      expect(key(BoxKey.arrowRight, shift: true), isTrue);
      expect(screen.store.panelDoc!.positions[first]!.x, x + 16);
      expect(key(BoxKey.escape), isTrue);
      expect(screen.session.ui.part, PartRef.document);
      expect(key(BoxKey.escape), isFalse);
      key(BoxKey.arrowRight);
      key(BoxKey.enter);
      await screen.settle();
      expect(screen.store.workspace.activeId, first);
    });

    test('the choice of the old list view stays in the file', () async {
      final ScreenDriver screen = await openFlow();
      screen.page.run(
        () => screen.store.updatePanel(
          screen.store.panelDoc!.copyWith(view: WorkspacePanelView.list),
        ),
      );
      screen.paint(flowMap);
      final ({double x, double y}) from = screen.head('Hub');
      await screen.drag(flowMap, from, (x: from.x + 60, y: from.y));
      expect(screen.file('view'), 'list');
    });
  });

  group('the facts', () {
    test('open to what they count, and lead there', () async {
      final ScreenDriver screen = await openFlow();
      await screen.press('Dangling or ambiguous 1');
      await screen.press('Shop, sale');
      expect(
        screen.session.ui.part,
        flowRouteRef(screen.node('Shop'), screen.node('Shop').routes.last),
      );
      await screen.press('Open component');
      expect(screen.store.workspace.active!.title, 'Shop');
      expect(screen.session.ui.part.key, 'sale');
    });

    test('Contents has every menu with its routes', () async {
      final ScreenDriver screen = await openFlow();
      expect(screen.lines('menus').map((PartLine line) => line.name), <String>[
        'Hub',
        'Secret',
        'Shop',
        'Warps',
      ]);
      expect(
        screen
            .lines('routes', within: flowMenuRef(screen.node('Shop').id))
            .map((PartLine line) => '${line.name}: ${line.note}'),
        <String>['back: Back', 'sale: sale · dangling'],
      );
    });
  });

  group('the world panel', () {
    test('is made with the reasons at their fields', () async {
      final ScreenDriver screen = await openFlow();
      await screen.openPanel();
      await screen.press('Create world panel');
      screen.expectText('Enter the UUID of the world.');
      expect(screen.panel(''), isNull);
      await screen.type('World UUID', flowWorld);
      await screen.press('Create world panel');
      expect(screen.panel('rootMenuId'), 'hub');
      expect(screen.panel('transform.worldUuid'), flowWorld);
      expect(screen.file('runtimeBoardId'), 'panel');
      expect(screen.panel('visibility.viewRange'), 64);
      expect(screen.panel('visibility.interactionRange'), 8);
      await screen.undo();
      expect(screen.panel(''), isNull);
    });

    test('asks for a menu first', () async {
      final ScreenDriver screen = await openFlow(menus: false);
      await screen.openPanel();
      await screen.press('Create world panel');
      screen.expectText('Create a menu before creating a world panel.');
    });

    test('comes from a file and goes into one', () async {
      final ScreenDriver screen = await openFlow();
      await screen.openPanel();
      PageFile json(Object? value) => PageFile.memory(
        'spawn.json',
        Uint8List.fromList(utf8.encode(jsonEncode(value))),
      );
      screen.page.desk.picks.add(<PageFile>[json(<Object?>[])]);
      await screen.press('Import world panel');
      screen.expectText('Expected a world-panel object.');
      screen.page.desk.picks.add(<PageFile>[json(flowPanel())]);
      await screen.press('Import world panel');
      expect(screen.panel('id'), 'spawn');
      await screen.press('Export world panel');
      expect(screen.page.desk.saved.single.name, 'spawn.json');
      expect(
        jsonDecode(utf8.decode(await screen.page.desk.saved.single.bytes())),
        flowPanel(),
      );
    });

    test('takes a value at once, and refuses what is out of range', () async {
      final ScreenDriver screen = await openFlow(board: flowPanel());
      await screen.openPanel();
      await screen.edit('Scale', '2');
      expect(screen.panel('transform.scale'), 2);
      await screen.undo();
      expect(screen.panel('transform.scale'), 1);
      await screen.edit('World UUID', 'nowhere');
      screen.expectText('That is not a UUID.');
      expect(screen.panel('transform.worldUuid'), flowWorld);
      await screen.edit('Position Y', '80');
      expect(screen.panel('transform.y'), 80);
      expect(screen.panel('transform.x'), 10);
      await screen.edit('View range', '3');
      expect(screen.panel('visibility.interactionRange'), 3);
    });

    test('offers Reset for what differs from a new panel only', () async {
      final ScreenDriver screen = await openFlow(board: flowPanel());
      await screen.openPanel();
      for (final String name in <String>[
        'Audience',
        'Follow mode',
        'Interaction permission',
        'Interaction range',
        'Scale',
        'View range',
      ]) {
        expect(screen.control('Reset $name'), isNull, reason: name);
      }
      await screen.edit('Scale', '2');
      await screen.press('Reset Scale');
      expect(screen.panel('transform.scale'), 1);
    });

    test('follows a player only once it knows which', () async {
      final ScreenDriver screen = await openFlow(board: flowPanel());
      await screen.openPanel();
      await screen.press('Follow a player');
      screen.expectText('Enter the player UUID.');
      expect(screen.panel('follow.mode'), 'none');
      await screen.type('Player UUID', 'Steve');
      screen.expectText('Enter a valid player UUID.');
      expect(screen.store.canUndo, isFalse);
      await screen.type('Player UUID', flowPlayer);
      expect(screen.panel('follow'), <String, Object?>{
        'mode': 'player',
        'targetPlayerUuid': flowPlayer,
        'rotation': 'yaw',
      });
      screen.expectText('Rotation behavior');
      await screen.undo();
      expect(screen.panel('follow.mode'), 'none');
      expect(screen.store.canUndo, isFalse);
    });

    test('asks for the permission together with the audience', () async {
      final ScreenDriver screen = await openFlow(board: flowPanel());
      await screen.openPanel();
      await screen.press('Permission required');
      screen.expectText('Enter a view permission.');
      expect(screen.panel('visibility.mode'), 'public');
      await screen.type('View permission', 'server.vip');
      expect(screen.panel('visibility.mode'), 'permission');
      expect(screen.panel('visibility.viewPermission'), 'server.vip');
      await screen.press('Hidden');
      expect(screen.panel('visibility.mode'), 'hidden');
      expect(screen.panel('visibility.viewPermission'), isNull);
    });

    test('Code keeps what the server owns', () async {
      final ScreenDriver screen = await openFlow(board: flowPanel());
      final Map<String, Object?> changed = flowPanel()..['revision'] = 9;
      expect(screen.store.applyCode(jsonEncode(changed)), isFalse);
      expect(screen.store.codeError, contains('revision'));
      final Map<String, Object?> lost = flowPanel()..['rootMenuId'] = 'gone';
      expect(screen.store.applyCode(jsonEncode(lost)), isFalse);
      final Map<String, Object?> good = flowPanel()..['rootMenuId'] = 'shop';
      expect(screen.store.applyCode(jsonEncode(good)), isTrue);
      expect(screen.panel('rootMenuId'), 'shop');
    });
  });

  test('on a phone the map and the panel have their own tabs', () async {
    final ScreenDriver screen = await openFlow(width: 390, board: flowPanel());
    expect(screen.paint(flowMap, width: 390).texts, contains('Hub'));
    await screen.openPanel();
    screen.expectText('Follow mode');
    await screen.press('Design');
    expect(screen.control('Player'), isNotNull);
    await screen.press('Flow map');
    expect(screen.paint(flowMap, width: 390).texts, contains('Hub'));
  });
}
