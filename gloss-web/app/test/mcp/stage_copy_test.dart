import 'package:gloss_editor/host/page_pictures.dart';
import 'package:gloss_editor/mcp/stage_copy.dart';
import 'package:gloss_editor/stage/stage_frame.dart';
import 'package:gloss_editor/stage/world_controller.dart';
import 'package:gloss_editor/stage/world_stage_view.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/recording_brush.dart';
import '../support/screen_driver.dart';

void main() {
  late ScreenDriver screen;

  setUp(
    () async => screen = await ScreenDriver.open(host: await fixtureHost()),
  );

  StageCopy copyOf(WorkspaceDocKind kind, {bool inPlay = false}) => StageCopy(
    screen.session,
    screen.session.open!.workspace.docs.firstWhere(
      (WorkspaceDoc each) => each.kind == kind,
    ),
    width: 960,
    height: 720,
    inPlay: inPlay,
  );

  test('should leave no timer behind', () {
    for (final WorkspaceDocKind kind in WorkspaceDocKind.values) {
      for (final bool inPlay in <bool>[false, true]) {
        final StageCopy copy = copyOf(kind, inPlay: inPlay)..layers();
        expect(copy.page.waitingTimers, 0, reason: kind.name);
        copy.close();
        expect(copy.page.waitingTimers, 0, reason: kind.name);
      }
    }
  });

  test('should come nearer to what lies flat', () {
    for (final WorkspaceDocKind kind in <WorkspaceDocKind>[
      WorkspaceDocKind.menu,
      WorkspaceDocKind.containerPreview,
      WorkspaceDocKind.panel,
    ]) {
      double zoomOf(double zoom) {
        final StageCopy copy = copyOf(kind);
        addTearDown(copy.close);
        copy.look(zoom: zoom);
        // The first paint must not fit it again.
        for (int i = 0; i < 2; i++) {
          for (final StageLayer each in copy.layers().layers) {
            if (each is PaintedLayer) {
              each.picture.paint(RecordingBrush(), 960, 720);
            }
          }
        }
        return copy.page.widgets<StageFrame>().first.camera!.zoom;
      }

      final double usual = zoomOf(1);
      expect(zoomOf(1.7), greaterThanOrEqualTo(usual * 1.7), reason: kind.name);
      expect(zoomOf(.7), lessThanOrEqualTo(usual * .7), reason: kind.name);
    }
  });

  test('should let the shared world keep its size', () {
    final StageCopy copy = copyOf(WorkspaceDocKind.scoreboard);
    addTearDown(copy.close);
    final WorldLayer first = copy.layers().layers.first as WorldLayer;
    expect(first.frame.width, 960);
    final WorldController shared = copy.page
        .widgets<WorldStageView>()
        .first
        .world;
    expect(shared.widthPx, isNot(960));
  });

  test('should blur what lies behind a window, and paint all of it', () {
    final StageCopy copy = copyOf(WorkspaceDocKind.motd);
    addTearDown(copy.close);
    final List<StageLayer> layers = copy.layers().layers;
    expect(layers.map((StageLayer each) => each.blurs), <bool>[
      for (int i = 1; i < layers.length; i++) true,
      false,
    ]);
    for (final StageLayer each in layers) {
      if (each case PaintedLayer(:final LayerBox box)) {
        final RecordingBrush brush = RecordingBrush(
          width: box.width,
          height: box.height,
        );
        each.picture.paint(brush, box.width, box.height);
        expect(brush.depth, 0);
      }
    }
  });
}
