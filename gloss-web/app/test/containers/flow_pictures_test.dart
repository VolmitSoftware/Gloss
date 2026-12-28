/// The small pictures of the menus on a flow map, and the lines that play the
/// way from one menu to the next.
library;

import 'package:gloss_editor/host/page_pictures.dart';
import 'package:gloss_editor/kinds/flow_map/flow_board.dart';
import 'package:gloss_editor/kinds/flow_map/flow_lines.dart';
import 'package:gloss_editor/kinds/flow_map/flow_parts.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/recording_brush.dart';
import '../support/screen_driver.dart';
import '../world/world_reading.dart' show WorldReading;
import 'containers_screen.dart';
import 'flow_screen.dart';

extension on ScreenDriver {
  /// The menus of the sheet that was drawn last.
  List<WorldLayer> get drawn =>
      (host.pagePictures.layers?.layers ?? const <StageLayer>[])
          .cast<WorldLayer>();

  FlowLine line(String from, String to) => board.lines.firstWhere(
    (FlowLine line) =>
        line.from.title == from && (line.to?.title ?? line.sink!.label) == to,
  );

  /// The middle of a line on a picture of 800 by 600.
  StagePoint middleOf(FlowLine line) {
    final ({double x, double y}) head = this.head(line.from.title);
    final double scale = scaleOf(800, 600);
    final ({double x, double y}) at = line.points[line.points.length ~/ 2];
    return StagePoint(
      head.x + (at.x - line.from.x - 100) * scale,
      head.y + (at.y - line.from.y - 20) * scale,
    );
  }

  Future<void> pressLine(FlowLine line) async {
    final StagePoint at = middleOf(line);
    page.run(() => input(flowMap).onPress!(at));
    page.run(() => input(flowMap).onRelease!(at));
    await settle();
  }

  Future<void> pass(int ticks) => WorldReading(this).ticks(ticks);
}

void main() {
  group('the pictures', () {
    test('should_draw_every_menu_flat_and_fitted_into_its_box', () async {
      final ScreenDriver screen = await openFlow();
      final List<WorldLayer> drawn = screen.drawn;
      expect(drawn, hasLength(4));
      expect(drawn.map((WorldLayer each) => each.eye.tall), <Matcher>[
        for (int index = 0; index < 4; index++) isNotNull,
      ]);
      expect(drawn.first.stage['menu/shop-open'], isNotNull);
      expect(drawn.first.stage['menu/warps-open'], isNotNull);
      expect(drawn[1].stage.things, isEmpty, reason: 'Secret has nothing');

      expect(screen.paint(flowMap).of('image'), isEmpty);
      final String sheet = screen.host.pictures.missing.single;
      expect(sheet, startsWith('data:image/png;base64,'));
      screen.page.run(() => screen.host.pictures.arrive(sheet, 1824, 144));
      expect(screen.paint(flowMap).of('image'), hasLength(4));
    });

    test('should_draw_a_menu_again_only_when_it_changed', () async {
      final ScreenDriver screen = await openFlow();
      int rounds = 0;
      screen.host.pagePictures.meanwhile = () => rounds++;
      final String map = screen.store.workspace.activeId!;
      final String shop = screen.node('Shop').id;
      screen.page.run(() => screen.store.openDocument(shop));
      await screen.settle();
      screen.page.run(() => screen.store.openDocument(map));
      await screen.settle();
      expect(rounds, 0);

      screen.page.run(() => screen.store.openDocument(shop));
      await screen.settle();
      await WorldReading(screen).write('offset', <num>[0, 2, 2.5]);
      screen.page.run(() => screen.store.openDocument(map));
      await screen.settle();
      expect(rounds, greaterThan(0));
      expect(screen.drawn, hasLength(1));
      expect(screen.drawn.single.stage['menu/back'], isNotNull);
    });

    test('should_do_without_them_where_no_world_can_be_drawn', () async {
      final ScreenDriver screen = await openFlow(draws: false);
      final RecordingBrush brush = screen.paint(flowMap);
      expect(brush.of('image'), isEmpty);
      expect(brush.texts, contains('Hub'));
    });
  });

  group('a line', () {
    test('should_say_its_routes_when_it_is_pointed_at', () async {
      final ScreenDriver screen = await openFlow();
      screen.paint(flowMap);
      const String words = 'warps-open: push → warps';
      expect(screen.paint(flowMap).texts, isNot(contains(words)));
      final StagePoint at = screen.middleOf(screen.line('Hub', 'Warps'));
      screen.page.run(() => screen.input(flowMap).onHover!(at));
      expect(screen.paint(flowMap).texts, contains(words));
      expect(screen.input(flowMap), isNotNull);
      screen.page.run(() => screen.input(flowMap).onLeave!());
      expect(screen.paint(flowMap).texts, isNot(contains(words)));
    });

    test('should_play_the_way_to_the_next_menu', () async {
      final ScreenDriver screen = await openFlow();
      screen.paint(flowMap);
      await screen.pressLine(screen.line('Hub', 'Shop'));
      expect(screen.store.workspace.active!.title, 'Hub');
      expect(screen.store.view, EditorView.preview);
      await WorldReading(screen).see();
      expect(screen.thing('menu/shop-open'), isNotNull);
      for (int tick = 0; tick < 60; tick++) {
        await screen.pass(1);
      }
      expect(screen.thing('menu/shop-open'), isNull);
      expect(screen.thing('menu/sale'), isNotNull);
    });

    test('should_be_played_from_the_page_of_its_route_too', () async {
      final ScreenDriver screen = await openFlow();
      final FlowNode hub = screen.node('Hub');
      await OpenDocument(screen).openPart(flowRouteRef(hub, hub.routes.last));
      await screen.press('Properties');
      await screen.press('Play');
      expect(screen.store.workspace.active!.title, 'Hub');
      expect(screen.store.view, EditorView.preview);
    });

    test('should_let_the_board_be_moved_when_it_is_dragged', () async {
      final ScreenDriver screen = await openFlow();
      screen.paint(flowMap);
      final StagePoint at = screen.middleOf(screen.line('Hub', 'Shop'));
      await screen.drag(
        flowMap,
        (x: at.x, y: at.y),
        (x: at.x + 40, y: at.y + 40),
      );
      expect(screen.store.workspace.active!.kind, WorkspaceDocKind.panel);
    });
  });
}
