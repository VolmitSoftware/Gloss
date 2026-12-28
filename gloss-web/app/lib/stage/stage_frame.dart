import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../commands/key_table.dart';
import '../frame/places.dart';
import '../l10n/hui_localizations.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import 'play_row.dart';
import 'stage_bar.dart';
import 'stage_state.dart';
import 'world_controller.dart';
import 'world_pack.dart';

/// The frame of every stage: one bar, the picture under it, and what stands
/// there while there is no picture.
///
/// ```dart
/// StageFrame(
///   plays: animated,
///   caption: 'night',
///   picture: HudView(...),
/// )
/// ```
class StageFrame extends StatefulWidget {
  const StageFrame({
    required this.picture,
    this.switches = const <Widget>[],
    this.tools = const <WorkTool>[],
    this.view = const <ViewSwitch>[],
    this.viewItems = const <ArcaneMenuItem>[],
    this.caption,
    this.note,
    this.state = const StageReady(),
    this.camera,
    this.world,
    this.plays = false,
    this.sample = true,
    this.onKey,
    super.key,
  });

  /// Kept while [state] changes, so a world does not start again.
  final Widget picture;

  /// What the kind chooses at the start of the bar, beside Sample.
  final List<Widget> switches;

  /// What the kind does with the document, before the tools of the view.
  final List<WorkTool> tools;

  /// Switches of the View menu, and more entries under them.
  final List<ViewSwitch> view;
  final List<ArcaneMenuItem> viewItems;

  /// One line: which look is drawn, what was cut.
  final String? caption;
  final StageNote? note;
  final StageState state;

  /// Zoom out, Zoom in and Reset view stand in the bar when there is one. A
  /// [world] has its own.
  final StageCamera? camera;

  /// The world of the picture, so that the frame can say how far it is and
  /// what this browser cannot draw.
  final WorldController? world;

  /// Whether something on the stage moves by itself.
  final bool plays;

  /// Whether the stage is drawn for the sample.
  final bool sample;

  /// Keys of the kind, while the stage has the focus.
  final KeyHandler? onKey;

  @override
  State<StageFrame> createState() => _StageFrameState();
}

class _StageFrameState extends State<StageFrame> {
  EditorSession? _session;
  WorldCamera? _worldCamera;
  StageCamera? _camera;

  @override
  void didUpdateWidget(StageFrame oldWidget) => _follow();

  @override
  void dispose() {
    _camera?.removeListener(_zoomed);
    _worldCamera?.dispose();
    _session
      ?..playback.moves(this, false)
      ..reading.setZoom(null)
      ..reading.clearPointer();
  }

  void _follow() {
    final EditorSession session = _session!;
    session.playback.moves(this, widget.plays);
    if (!identical(_worldCamera?.world, widget.world)) {
      final WorldCamera? old = _worldCamera;
      _worldCamera = switch (widget.world) {
        final WorldController world when world.freeCamera => WorldCamera(world),
        _ => null,
      };
      if (identical(_camera, old)) {
        _camera?.removeListener(_zoomed);
        _camera = null;
      }
      old?.dispose();
    }
    final StageCamera? camera = widget.camera ?? _worldCamera;
    if (!identical(camera, _camera)) {
      _camera?.removeListener(_zoomed);
      _camera = camera;
      camera?.addListener(_zoomed);
    }
    final PageWindow window = PageWindow.of(context);
    window.afterBuild(_zoomed);
  }

  void _zoomed() {
    if (mounted) _session!.reading.setZoom(_camera?.zoom);
  }

  bool _key(KeyPress press) {
    if (widget.onKey?.call(press) ?? false) return true;
    bool asks(String id) => KeyTable.of(id).key.matches(press);
    final StageCamera? camera = _camera;
    if (camera != null) {
      if (asks('zoom-in')) {
        camera.zoomBy(StageBar.zoomStep);
        return true;
      }
      if (asks('zoom-out')) {
        camera.zoomBy(1 / StageBar.zoomStep);
        return true;
      }
      if (asks('fit')) {
        camera.reset();
        return true;
      }
    }
    if (widget.plays && asks('pause')) {
      _session!.playback.toggle();
      return true;
    }
    if (_session!.playback.length != null && asks('again')) {
      _session!.playback.again();
      return true;
    }
    return false;
  }

  static const BoxStyle _frame = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    grow: 1,
    minWidth: Length.zero,
    minHeight: Length.zero,
  );
  static const BoxStyle _place = BoxStyle(
    position: BoxPosition.relative,
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    grow: 1,
    minWidth: Length.zero,
    minHeight: Length.px(120),
    overflowX: BoxOverflow.clip,
    overflowY: BoxOverflow.clip,
  );
  static const BoxStyle _picture = BoxStyle(
    position: BoxPosition.absolute,
    top: Length.zero,
    right: Length.zero,
    bottom: Length.zero,
    left: Length.zero,
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
  );
  static const BoxStyle _over = BoxStyle(
    position: BoxPosition.absolute,
    top: Length.zero,
    right: Length.zero,
    bottom: Length.zero,
    left: Length.zero,
    layer: 2,
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
  );

  @override
  Widget build(BuildContext context) {
    if (_session == null) {
      _session = EditorScope.of(context);
      _follow();
    }
    final EditorSession session = _session!;
    final WorkColors c = WorkColors.of(context);
    return StyledBox(
      id: Places.stage,
      onKey: _key,
      styles: <BoxStyle>[
        _frame,
        BoxStyle(background: c.editor),
      ],
      children: <Widget>[
        Watch<(WorldPackState, int, bool)>(
          on: <Listenable>[
            if (widget.world case final WorldController world) ...<Listenable>[
              world,
              session.host.world,
            ],
          ],
          pick: () => widget.world == null
              ? (WorldPackState.ready, 100, true)
              : (
                  session.host.world.state,
                  (session.host.world.progress * 100).floor(),
                  widget.world!.webGlAvailable,
                ),
          builder: (BuildContext context, (WorldPackState, int, bool) seen) {
            final (WorldPackState pack, int percent, bool webGl) = seen;
            final bool failed = pack == WorldPackState.failed;
            final StageState state = switch ((widget.state, pack)) {
              (StageReady(), WorldPackState.loading) => StageWaiting(
                huiText('Loading the world, {percent}%', <String, Object?>{
                  'percent': percent,
                }),
                share: percent / 100,
              ),
              (final StageState own, _) => own,
            };
            return StyledBox(
              styles: const <BoxStyle>[_frame],
              children: <Widget>[
                StageBar(
                  switches: widget.switches,
                  tools: widget.tools,
                  view: widget.view,
                  viewItems: widget.viewItems,
                  camera: _camera,
                  plays: widget.plays,
                  sample: widget.sample,
                  caption: failed
                      ? huiText('The world could not be loaded.')
                      : !webGl
                      ? huiText(
                          'No WebGL 2 in this browser, so models are flat pictures.',
                        )
                      : widget.caption,
                  note: widget.note,
                  onRetry: failed ? session.host.world.load : null,
                ),
                StyledBox(
                  styles: const <BoxStyle>[_place],
                  children: <Widget>[
                    // Left is left on a stage, whichever way the page reads.
                    StyledBox(
                      reading: BoxReading.leftToRight,
                      styles: const <BoxStyle>[_picture],
                      children: <Widget>[widget.picture],
                    ),
                    if (state is! StageReady)
                      StyledBox(
                        styles: <BoxStyle>[
                          _over,
                          if (state is! StageWaiting)
                            BoxStyle(background: c.editor),
                        ],
                        children: <Widget>[_says(state)],
                      ),
                  ],
                ),
                if (state is StageReady)
                  PlayRow(session.playback, id: 'stage-play'),
              ],
            );
          },
        ),
      ],
    );
  }

  static Widget _says(StageState state) => switch (state) {
    StageReady() => const SizedBox.shrink(),
    StageWaiting(:final String text, :final double? share) => WorkLoading(
      text,
      share: share,
    ),
    StageEmpty(:final String title, :final List<Widget> actions) => WorkEmpty(
      title: title,
      icon: ArcaneIcon.eyeOff,
      actions: actions,
    ),
    StageFailed(:final String text, :final List<Widget> actions) =>
      WorkEmpty.failed(title: text, actions: actions),
  };
}
