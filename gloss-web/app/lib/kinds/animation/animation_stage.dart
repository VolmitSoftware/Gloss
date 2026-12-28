import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';
import 'package:block_stage/block_stage.dart' hide TextRun;

import '../../l10n/hui_localizations.dart';
import '../../logic/gloss_animation_playback.dart';
import '../../logic/gloss_text.dart';
import '../../model/gloss_animation.dart';
import '../../model/hui_icons.dart' show HuiIconStyle;
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../stage/playback.dart';
import '../../stage/stage_situation.dart';
import '../../stage/store_drag.dart';
import '../../stage/world_controller.dart';
import '../../stage/world_meadow.dart' show MeadowPlace;
import '../../stage/world_shot.dart';
import '../../stage/world_stage.dart';
import '../../stage/world_text.dart';
import '../../state/editor_store.dart';
import '../scoreboard/game_text.dart';
import 'frame_strip.dart';

/// Which frame of the open animation shows, on the clock of all stages.
final class ShownFrame {
  const ShownFrame(this.context);

  final PropertyContext context;

  EditorStore get _store => context.workspace.store;
  Playback get _playback => context.session.playback;

  GlossAnimationDoc? get document => _store.animationDoc;
  int get count => document?.frames.length ?? 0;
  int get index => at(_playback.ms);

  int at(int ms) => switch (document) {
    null => 0,
    final GlossAnimationDoc document => glossAnimationFrameIndexAt(
      document,
      _store.menuId,
      ms,
    ),
  };

  /// Lets the clock stand on a frame.
  void show(int index) {
    final GlossAnimationDoc? document = this.document;
    if (document == null) return;
    final int? time = glossAnimationTimeOf(
      document,
      _store.menuId,
      index,
      _playback.ms,
    );
    if (time != null) _playback.showAt(time);
  }

  /// The next frame of the list, or the one before. Behind the last one comes
  /// the first.
  void step(int by) {
    if (count > 0) show((index + by) % count);
  }

  /// The line of a frame. Most frames are only a color that a text around them
  /// takes on, so those get [sample] to show it on.
  static GlossLineRender draw(GameText text, String frame, String sample) {
    final GlossLineRender line = text.line(frame);
    return line.pieces.isEmpty || plainGlossLine(line).trim().isEmpty
        ? text.line('$frame$sample')
        : line;
  }
}

/// The frame that the game shows now, as a text display in the world, with all
/// frames in a strip under it.
class AnimationStage extends StatefulWidget {
  const AnimationStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<AnimationStage> createState() => _AnimationStageState();
}

class _AnimationStageState extends State<AnimationStage> {
  static const String _key = 'animation';
  static const JsonPath _interval = JsonPath('frameIntervalMs');

  /// The plate that a text display has by itself.
  static final HuiIconStyle _style = HuiIconStyle(
    billboard: 'center',
    backgroundArgb: '#40000000',
  );
  static final Vector3 _middle = MeadowPlace.spawn + const Vector3(0, 1.6, 0);

  StoreDrag? _drag;

  ShownFrame get _frame => ShownFrame(widget.context);

  @override
  void dispose() => _drag?.end(keeps: true);

  /// One round of the frames. Chance has none.
  StageRun? _run() {
    final GlossAnimationDoc? document = _frame.document;
    if (document == null || document.frames.length < 2) return null;
    final List<int> round = glossAnimationRound(document);
    if (round.isEmpty) return null;
    final double each = document.effectiveFrameIntervalMs / millisecondsPerTick;
    return StageRun(
      round.length * each,
      of: widget.context.workspace.store.menuId,
      loops: true,
      marks: <PlayMark>[
        for (final (int step, int index) in round.indexed)
          _mark(document, step, index, step * each),
      ],
    );
  }

  PlayMark _mark(GlossAnimationDoc document, int step, int index, double tick) {
    final bool sent = glossAnimationIsSent(document, step);
    final Map<String, Object?> number = <String, Object?>{'number': index + 1};
    final bool moves = step > 0 && !widget.context.locked;
    return PlayMark(
      tick,
      sent
          ? huiText('Frame {number}', number)
          : huiText('Frame {number}, falls between two ticks', number),
      sent ? PlayTone.event : PlayTone.unsent,
      onMove: moves ? (double to) => _pull(step, to) : null,
      onDone: moves
          ? (bool counts) {
              _drag?.end(keeps: counts);
              _drag = null;
            }
          : null,
    );
  }

  /// The mark of [step] goes to the tick [to], and the others with it.
  void _pull(int step, double to) {
    _drag ??= StoreDrag(widget.context.workspace.store);
    widget.context.document.write(
      _interval,
      (to * millisecondsPerTick / step).round().clamp(
        glossMinFrameIntervalMs,
        glossMaxFrameIntervalMs,
      ),
      step: 'change ${huiText('Frame interval')}',
    );
  }

  static const BoxStyle _column = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    grow: 1,
    minWidth: Length.zero,
    minHeight: Length.zero,
  );

  @override
  Widget build(BuildContext context) {
    final ShownFrame frame = _frame;
    final String? alone = switch (frame.count) {
      0 => huiText('No frames'),
      1 => huiText('There is only one frame.'),
      _ => null,
    };
    return StyledBox(
      styles: const <BoxStyle>[_column],
      children: <Widget>[
        WorldStage(
          part: widget.context,
          label: huiText('Animation in game'),
          draw: _draw,
          home: _home,
          run: _run(),
          person: true,
          tools: <WorkTool>[
            WorkTool(
              huiText('Previous frame'),
              icon: ArcaneIcon.skipBack,
              onPressed: () => frame.step(-1),
              disabledBecause: alone,
            ),
            WorkTool(
              huiText('Next frame'),
              icon: ArcaneIcon.skipForward,
              onPressed: () => frame.step(1),
              disabledBecause: alone,
            ),
          ],
        ),
        if (frame.count > 1) FrameStrip(frame),
      ],
    );
  }

  List<GlossLineRender> _linesOf(String frame, StageSituation now) =>
      glossDisplayLines(
        ShownFrame.draw(now.text, frame, widget.context.workspace.store.menuId),
      );

  WorldShot _draw(StageSituation now) {
    final ShownFrame frame = _frame;
    final GlossAnimationDoc? document = frame.document;
    if (document == null) return WorldShot.unreadable();
    final List<String> frames = document.frames;
    if (frames.isEmpty) return WorldShot(nothing: huiText('No frames'));
    final bool shows = now.text.shows(document.extras['show']);
    final bool moves = frames.length > 1 || now.text.moves;
    if (!shows) return WorldShot(nothing: WorldShot.hidden, moves: moves);
    final int index = frame.at(now.ms);
    final List<GlossLineRender> lines = _linesOf(frames[index], now);
    return WorldShot(
      things: textDisplay(
        _key,
        place: _middle,
        rows: rowsOf(lines),
        style: _style,
      ),
      words: <String, String>{_key: lines.map(plainGlossLine).join('\n')},
      presses: <String, void Function(WorldPress press)>{
        _key: (WorldPress _) => widget.context.session.playback.again(),
      },
      caption: frames.length > 1
          ? huiText('Frame {number} of {count}', <String, Object?>{
              'number': index + 1,
              'count': frames.length,
            })
          : null,
      moves: moves || now.text.moves,
    );
  }

  /// The camera holds the largest frame, so that it does not follow each.
  WorldHome _home(StageSituation now) {
    double wide = .25, high = .25;
    for (final String frame in _frame.document?.frames ?? const <String>[]) {
      final ({double width, double height}) size = sizeOfRows(
        rowsOf(_linesOf(frame, now)),
        now.models.font,
        _style,
      );
      if (size.width > wide) wide = size.width;
      if (size.height > high) high = size.height;
    }
    return WorldHome(
      Bounds3(
        _middle - Vector3(wide / 2, 0, .05),
        _middle + Vector3(wide / 2, high, .05),
      ),
      away: 2.5,
    );
  }
}
