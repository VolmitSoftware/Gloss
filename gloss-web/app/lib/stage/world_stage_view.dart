import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:block_stage/block_stage.dart' show Figure, FigurePart;

import '../mc/rigs/mc_container_rigs.dart' show mcContainerWith;
import '../services/catalogs.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import 'slots.dart';
import 'world_controller.dart';
import 'world_input.dart';
import 'world_pack.dart';

/// The picture of a world, which fills its box.
///
/// It loads the pack the first time a world is shown. How far that is, that it
/// failed, and that this browser has no WebGL 2 stand in the [StageFrame]
/// around it, which takes the same world.
class WorldStageView extends StatefulWidget {
  const WorldStageView(
    this.world, {
    required this.label,
    this.input = const StageInput(),
    this.cursor,
    this.stills = true,
    super.key,
  });

  /// The box that takes the keys of the world, for `PageWindow.focus`.
  static const String keys = 'world-keys';

  final WorldController world;

  /// Describes the picture.
  final String label;

  /// What the stage does with the pointer itself. The rest moves the camera,
  /// when the world has one that moves.
  final StageInput input;
  final StageCursor Function()? cursor;

  /// See [WorldPicture.stills].
  final bool stills;

  @override
  State<WorldStageView> createState() => _WorldStageViewState();
}

class _WorldStageViewState extends State<WorldStageView> {
  WorldInput? _camera;
  WorldPack? _pack;
  EditorSession? _session;

  @override
  void didUpdateWidget(WorldStageView oldWidget) {
    if (identical(oldWidget.world, widget.world)) return;
    _leave();
    PageWindow.of(context).afterBuild(() {
      if (mounted) _dress();
    });
  }

  @override
  void dispose() {
    _pack?.removeListener(_dress);
    _leave();
  }

  void _leave() {
    _camera?.dispose();
    _camera = null;
  }

  void _dress() => widget.world
    ..pictureOf = _pictureOf
    ..dress(_pack!.models);

  /// Items and blocks by their name, bodies by the texture they wear.
  String? _pictureOf(Figure figure) {
    final FigurePart? part = figure.parts.firstOrNull;
    final HuiCatalogs catalogs = _session!.catalogs;
    return switch (part?.texture) {
      null => null,
      WorldPackIndex.items ||
      WorldPackIndex.blocks => catalogs.textureFor(part!.name),
      final String sheet when sheet.startsWith(worldPackFolder) =>
        catalogs.textureFor(mcContainerWith(sheet) ?? ''),
      final String body => catalogs.entityTextureFor('minecraft:$body'),
    };
  }

  void _open(EditorSession session) {
    final WorldPack pack = _pack = session.host.world;
    if (pack.state == WorldPackState.idle) unawaited(pack.load());
    pack.addListener(_dress);
    _session = session;
    // Who listens to the world is being built right now.
    PageWindow.of(context).afterBuild(() {
      if (!mounted) return;
      widget.world.calm = session.host.page.reducesMotion;
      _dress();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_pack == null) _open(EditorScope.of(context));
    if (widget.world.freeCamera && _camera == null) {
      _camera = WorldInput(widget.world)
        ..frames = PageWindow.of(context).everyFrame;
    }
    return StyledBox(
      styles: const <BoxStyle>[
        BoxStyle(
          position: BoxPosition.absolute,
          top: Length.zero,
          right: Length.zero,
          bottom: Length.zero,
          left: Length.zero,
          overflowX: BoxOverflow.clip,
          overflowY: BoxOverflow.clip,
        ),
      ],
      children: <Widget>[
        Watch<List<WorldMark>>(
          on: <Listenable>[widget.world],
          pick: () => widget.world.marks,
          builder: (BuildContext context, List<WorldMark> marks) =>
              PlatformSlot<WorldPicture>(
                worldSlot,
                WorldPicture(
                  label: widget.label,
                  world: widget.world,
                  marks: marks,
                  input: _camera?.input(widget.input) ?? widget.input,
                  cursor: widget.cursor ?? widget.world.cursor,
                  stills: widget.stills,
                ),
                fallback: const SizedBox.shrink(),
              ),
        ),
      ],
    );
  }
}
