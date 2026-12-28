import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../l10n/hui_localizations.dart';
import '../../logic/gloss_text.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../session/watch.dart';
import '../../stage/mc_text_view.dart';
import '../../stage/playback.dart';
import '../../state/notifier.dart';
import '../scoreboard/game_text.dart';
import 'animation_stage.dart';

/// All frames in a row. A press or an arrow key lets the clock stand on one, a
/// drag or Alt with an arrow key takes it to another place.
///
/// It is one stop of the Tab key.
class FrameStrip extends StatefulWidget {
  const FrameStrip(this.frame, {super.key});

  final ShownFrame frame;

  @override
  State<FrameStrip> createState() => _FrameStripState();
}

class _FrameStripState extends State<FrameStrip> {
  late final Playback _playback = widget.frame.context.session.playback;
  late final List<Listenable> _clock = <Listenable>[_playback.everyTick];

  /// The frame that the Tab key goes to.
  int _stop = 0;

  /// The frame under the pointer, and the gap it would go into.
  int? _held, _gap;

  late final BoxDrag _drag = BoxDrag(
    along: Axis.horizontal,
    onPress: _press,
    onMove: _move,
    onRelease: _release,
  );

  PropertyContext get _part => widget.frame.context;

  @override
  void initState() {
    super.initState();
    _playback.everyTick.addListener(_follow);
  }

  @override
  void dispose() {
    _playback.everyTick.removeListener(_follow);
    super.dispose();
  }

  static String _id(int index) => 'animation-frame-$index';

  /// While the clock stands, the frame it stands on is in sight. A strip that
  /// ran along with every frame would only flicker.
  void _follow() {
    if (_playback.playing || !mounted) return;
    final int index = widget.frame.index;
    if (index == _stop) return;
    setState(() => _stop = index);
    PageWindow.of(context).reveal(_id(index), nearest: true);
  }

  void _show(int index) {
    widget.frame.show(index);
    setState(() => _stop = index);
  }

  /// The middle of a tile, from the left edge of the window.
  double? _middleOf(int index) =>
      switch (PageWindow.of(context).areaOf(_id(index))) {
        final BoxArea area => area.left + area.width / 2,
        null => null,
      };

  /// How many tiles lie to the left of [x].
  int _gapAt(double x) {
    int gap = 0;
    while (gap < widget.frame.count && (_middleOf(gap) ?? x) < x) {
      gap++;
    }
    return gap;
  }

  /// A finger scrolls the strip.
  void _press(PointerSpot spot) {
    _held = null;
    if (spot.touch || _part.locked) return;
    final PageWindow window = PageWindow.of(context);
    for (int index = 0; index < widget.frame.count; index++) {
      final BoxArea? area = window.areaOf(_id(index));
      if (area == null || spot.x < area.left) continue;
      if (spot.x <= area.left + area.width) _held = index;
    }
  }

  void _move(PointerSpot spot) {
    if (_held == null || !spot.drags) return;
    final int gap = _gapAt(spot.x);
    if (gap != _gap) setState(() => _gap = gap);
  }

  void _release(PointerSpot? spot) {
    final int? held = _held, gap = _gap;
    _held = null;
    if (gap == null) return;
    setState(() => _gap = null);
    if (held != null && spot != null) _take(held, gap > held ? gap - 1 : gap);
  }

  void _take(int from, int to) {
    if (from == to || to < 0 || to >= widget.frame.count) return;
    final String? problem = _part.document.move(
      const JsonPath('frames'),
      from,
      to,
      step: 'move frame',
    );
    if (problem == null) _goTo(to);
  }

  void _goTo(int index) {
    _show(index);
    final PageWindow window = PageWindow.of(context);
    window.afterBuild(() => window.focus(_id(index)));
  }

  bool _key(KeyPress press) {
    if (press.key == BoxKey.escape && _gap != null) {
      _release(null);
      return true;
    }
    if (press.alt && !_part.locked) {
      switch (press.key) {
        case BoxKey.arrowLeft:
          _take(_stop, _stop - 1);
        case BoxKey.arrowRight:
          _take(_stop, _stop + 1);
        default:
          return false;
      }
      return true;
    }
    final int last = widget.frame.count - 1;
    final int? to = switch (press.key) {
      BoxKey.arrowLeft => _stop == 0 ? last : _stop - 1,
      BoxKey.arrowRight => _stop >= last ? 0 : _stop + 1,
      BoxKey.home => 0,
      BoxKey.end => last,
      _ => null,
    };
    if (to == null) return false;
    _goTo(to);
    return true;
  }

  static const BoxStyle _strip = BoxStyle(
    display: BoxDisplay.flex,
    shrink: 0,
    columnGap: Length.px(4),
    padding: Insets.all(Length.px(6)),
    overflowX: BoxOverflow.auto,
  );

  @override
  Widget build(BuildContext context) {
    final List<String> frames =
        widget.frame.document?.frames ?? const <String>[];
    if (_stop >= frames.length) _stop = 0;
    final GameText text = GameText(_part, 0);
    final WorkColors colors = WorkColors.of(context);
    return StyledBox(
      semantics: BoxSemantics(role: BoxRole.group, label: huiText('Frames')),
      onKey: _key,
      drag: _drag,
      styles: <BoxStyle>[
        _strip,
        BoxStyle(
          background: colors.panel,
          border: BoxLines.only(top: BoxLine(1, colors.divider)),
        ),
      ],
      children: <Widget>[
        for (final (int index, String frame) in frames.indexed)
          Watch<bool>(
            key: ValueKey<int>(index),
            on: _clock,
            pick: () => widget.frame.index == index,
            builder: (BuildContext context, bool shown) => _FrameTile(
              id: _id(index),
              number: index + 1,
              count: frames.length,
              line: ShownFrame.draw(text, frame, '${index + 1}'),
              stop: index == _stop,
              shown: shown,
              held: _gap != null && _held == index,
              before: _gap == index,
              after: _gap == frames.length && index == frames.length - 1,
              onTap: () => _show(index),
            ),
          ),
      ],
    );
  }
}

class _FrameTile extends StatelessWidget {
  const _FrameTile({
    required this.id,
    required this.number,
    required this.count,
    required this.line,
    required this.stop,
    required this.shown,
    required this.held,
    required this.before,
    required this.after,
    required this.onTap,
  });

  final String id;
  final int number;
  final int count;
  final GlossLineRender line;
  final bool stop;
  final bool shown;

  /// Whether the pointer has it, and whether it would drop [before] or [after]
  /// this one.
  final bool held, before, after;
  final VoidCallback onTap;

  static const BoxStyle _drop = BoxStyle(
    position: BoxPosition.absolute,
    top: Length.zero,
    bottom: Length.zero,
    width: Length.px(2),
    catchesPointer: false,
  );
  static const BoxStyle _place = BoxStyle(
    position: BoxPosition.relative,
    shrink: 0,
  );
  static const BoxStyle _tile = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    justify: BoxAlign.center,
    shrink: 0,
    minWidth: Length.px(36),
    maxWidth: Length.px(140),
    height: Length.px(30),
    padding: Insets.symmetric(horizontal: Length.px(6)),
    corners: BoxCorners.all(Length.px(4)),
    background: mcTextGround,
    overflowX: BoxOverflow.hidden,
    overflowY: BoxOverflow.hidden,
    on: <BoxOn>[
      BoxOn(
        BoxWhen.coarsePointer,
        BoxStyle(minWidth: Length.px(44), height: Length.px(44)),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final WorkColors colors = WorkColors.of(context);
    final Widget tile = StyledBox(
      tag: BoxTag.button,
      id: id,
      tabIndex: stop ? 0 : -1,
      semantics: BoxSemantics(
        label: huiText('Frame {number} of {count}', <String, Object?>{
          'number': number,
          'count': count,
        }),
        pressed: shown,
      ),
      title: plainGlossLine(line).trim(),
      onTap: onTap,
      styles: <BoxStyle>[
        _tile,
        if (shown)
          BoxStyle(
            shadows: <Shade>[
              Shade(colors.panel, spread: 1),
              Shade(colors.accent, spread: 3),
            ],
          ),
      ],
      children: <Widget>[
        McTextView(<GlossLineRender>[line], pixel: 1.5),
      ],
    );
    return StyledBox(
      styles: <BoxStyle>[_place, if (held) const BoxStyle(opacity: .5)],
      children: <Widget>[
        tile,
        if (before || after)
          StyledBox(
            styles: <BoxStyle>[
              _drop,
              BoxStyle(
                background: colors.accent,
                left: before ? const Length.px(-3) : null,
                right: before ? null : const Length.px(-3),
              ),
            ],
          ),
      ],
    );
  }
}
