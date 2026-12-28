import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';
import 'package:arcane_ui_test/arcane_ui_test.dart' show PageDriver;
import 'package:block_stage/block_stage.dart' show Eye;
import 'package:block_stage/block_stage.dart' as blocks show StageFrame;

import '../frame/kit_words.dart';
import '../frame/stage_view.dart';
import '../host/page_pictures.dart';
import '../kinds/container_preview/card_camera.dart';
import '../kinds/flow_map/flow_camera.dart';
import '../kinds/menu/canvas_camera.dart';
import '../l10n/hui_localizations.dart';
import '../logic/mc_text.dart' show mcColorCss;
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../stage/hud/hud_painter.dart';
import '../stage/hud/hud_view.dart';
import '../stage/slots.dart';
import '../stage/stage_frame.dart';
import '../stage/stage_state.dart';
import '../stage/world_controller.dart';
import '../state/workspace.dart';
import 'trial.dart';

/// The stage of a document built once more, on a page that nobody sees. The
/// person's stage keeps its view, its sample and its time.
final class StageCopy {
  StageCopy(
    EditorSession shown,
    WorkspaceDoc document, {
    required this.width,
    required this.height,
    bool inPlay = false,
  }) : _trial = Trial(shown.open!) {
    session = _trial.sessionOn(shown, document);
    page = PageDriver(
      _Page(session, inPlay: inPlay),
      width: width,
      height: height,
    );
  }

  final Trial _trial;
  final double width, height;
  late final EditorSession session;
  late final PageDriver page;

  StageFrame? get _frame => page.widgets<StageFrame>().firstOrNull;

  /// Why nothing is drawn, in the words of the page.
  String? get nothing => switch (_frame?.state) {
    StageEmpty(:final String title) => title,
    StageFailed(:final String text) => text,
    _ => null,
  };

  /// What the page writes over the stage.
  String? get caption => _frame?.note?.text ?? _frame?.caption;

  /// What a player reads on it, as a screen reader hears it.
  List<String> get texts => <String>{
    for (final WorldMark mark in _world?.marks ?? const <WorldMark>[])
      mark.label,
    for (final HudView screen in page.widgets<HudView>())
      ...page.run(() => screen.now().spoken.toList()),
  }.where((String text) => text.trim().isNotEmpty).toList();

  WorldController? get _world =>
      page.widgets<PlatformSlot<WorldPicture>>().firstOrNull?.data.world;

  bool get turns => _world?.freeCamera ?? false;
  bool get zooms =>
      _frame?.camera != null || turns && !(_world?.asPlayer ?? true);

  /// Goes [turn] degrees around, looks [tilt] degrees down, and [zoom] times
  /// nearer.
  void look({double turn = 0, double? tilt, double zoom = 1}) {
    _measure();
    final WorldController? world = _world;
    final StageCamera? camera = _frame?.camera;
    page.run(() {
      if (world != null && turns) {
        final double down = world.asPlayer
            ? world.walk.eye.pitch
            : world.orbit.goalPitch;
        world.turnBy(turn, tilt == null ? 0 : tilt - down);
      }
      camera == null || camera is WorldCamera
          ? world?.zoomBy(zoom)
          : _nearer(camera, zoom);
      world?.orbit.arrive();
    });
  }

  /// Goes in steps, as some of them do.
  void _nearer(StageCamera camera, double by) {
    // They get their size with the first paint, which comes later here.
    switch (camera) {
      case CanvasCamera():
        camera
          ..frames = null
          ..take(width, height);
      case CardCamera():
        camera.take(width, height);
      case FlowCamera():
        camera.take(width, height);
    }
    final double wanted = camera.zoom * by;
    double before;
    do {
      before = camera.zoom;
      if (by > 1 ? before >= wanted : before <= wanted) return;
      camera.zoomBy(wanted / before);
    } while (camera.zoom != before);
  }

  /// Looks from the eyes of the player. False for a stage without that view.
  bool lookAsPlayer({required bool on}) {
    for (final WorkChoice<bool> choice in page.widgets<WorkChoice<bool>>()) {
      if (choice.label != huiText('Camera')) continue;
      page.run(() => choice.onChanged(on));
      return true;
    }
    return false;
  }

  void _measure() {
    page.pump();
    final WorldController? world = _world;
    if (world == null || !world.freeCamera) return;
    page.run(() {
      world
        ..calm = true
        ..resize(width, height);
    });
  }

  /// What is on it now, from the back to the front.
  StageLayers layers() {
    _measure();
    final List<StageLayer> layers = <StageLayer>[];
    final bool blurs = page.widgets<StyledBox>().any(
      (StyledBox box) => box.styles.any((BoxStyle it) => it.filter != null),
    );
    final List<PlatformSlot<Object?>> slots = <PlatformSlot<Object?>>[
      for (final PlatformSlot<Object?> slot
          in page.widgets<PlatformSlot<Object?>>())
        if (slot.data is WorldPicture || slot.data is DrawnPicture) slot,
    ];
    for (final PlatformSlot<Object?> slot in slots) {
      // Only what is in front of the window stays sharp.
      final bool behind = blurs && !identical(slot, slots.last);
      switch (slot.data) {
        case WorldPicture(:final WorldController world):
          layers.add(_worldLayer(world, blurs: behind));
        case final DrawnPicture picture:
          layers.add(
            PaintedLayer(
              picture.inverts ? _crosshair : _whole,
              picture,
              blurs: behind,
            ),
          );
      }
    }
    return StageLayers(
      width,
      height,
      layers,
      background: mcColorCss(WorkColors(session.theme).editor.value),
    );
  }

  LayerBox get _whole => (left: 0, top: 0, width: width, height: height);

  WorldLayer _worldLayer(WorldController world, {required bool blurs}) {
    final double time = world.time?.call() ?? world.clock.ticks;
    final Eye eye;
    if (world.freeCamera) {
      eye = world.rig.eye;
      // Things that turn to the eye read it from the last picture.
      page.run(
        () => world.seen = blocks.StageFrame.of(
          world.stage,
          eye: eye,
          time: time,
          width: width,
          height: height,
        ),
      );
    } else {
      // The page shows the same world, in a size of its own.
      final double wide = world.widthPx, high = world.heightPx;
      world.resize(width, height);
      eye = world.rig.eye;
      world.resize(wide, high);
    }
    return WorldLayer(_whole, world.stage, eye, time, blurs: blurs);
  }

  /// As the player's screen places it.
  LayerBox get _crosshair {
    final double gui = HudPainter.scaleFor(width, height, 1);
    double middle(double room) => ((room / gui).ceil() - 15) ~/ 2 * gui;
    return (
      left: middle(width),
      top: middle(height),
      width: 15 * gui,
      height: 15 * gui,
    );
  }

  void close() {
    page.dispose();
    session.dispose();
    _trial.workspace.dispose();
  }
}

class _Page extends StatelessWidget {
  const _Page(this.session, {required this.inPlay});

  final EditorSession session;
  final bool inPlay;

  @override
  Widget build(BuildContext context) => WorkKeyNames(
    names: KitWords.keys,
    child: WorkPage(
      theme: session.theme,
      child: EditorScope(
        session: session,
        child: _Stage(inPlay: inPlay),
      ),
    ),
  );
}

class _Stage extends StatelessWidget {
  const _Stage({required this.inPlay});

  final bool inPlay;

  @override
  Widget build(BuildContext context) {
    EditorScope.of(context)
      ..window = PageWindow.of(context)
      ..services = context.services;
    return inPlay ? const StageView.play() : const StageView.stage();
  }
}
