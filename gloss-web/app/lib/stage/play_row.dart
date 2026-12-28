import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../l10n/hui_localizations.dart';
import '../logic/number_value.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import 'playback.dart';

/// The row under a stage: play, the time line with its marks, the time, the
/// speed, and once more from the start. Nothing while the picture has no end.
///
/// It is the same control as in the Animus editor.
class PlayRow extends StatelessWidget {
  const PlayRow(this.playback, {required this.id, super.key});

  final Playback playback;
  final String id;

  static const BoxStyle _row = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(6),
    padding: Insets.symmetric(horizontal: Length.px(8), vertical: Length.px(4)),
    minWidth: Length.zero,
    shrink: 0,
  );
  static const BoxStyle _figures = BoxStyle(
    tabularFigures: true,
    whiteSpace: WhiteSpace.nowrap,
    shrink: 0,
  );

  @override
  Widget build(BuildContext context) => Watch<(bool, double, double?, bool)>(
    on: <Listenable>[playback],
    pick: () =>
        (playback.playing, playback.speed, playback.length, playback.rolls),
    builder: _build,
  );

  Widget _build(BuildContext context, (bool, double, double?, bool) now) {
    final (bool playing, double speed, double? length, bool rolls) = now;
    if (length == null || length <= 0) return const SizedBox.shrink();
    final WorkColors c = WorkColors.of(context);
    final String rate = '${formatNumber(speed)}x';
    final bool narrow = PageWindow.of(context).width <= WorkSize.narrow;
    return StyledBox(
      semantics: BoxSemantics(role: BoxRole.group, label: huiText('Playback')),
      styles: <BoxStyle>[
        _row,
        BoxStyle(
          background: c.panel,
          border: BoxLines.only(top: BoxLine(1, c.divider)),
        ),
      ],
      children: <Widget>[
        IconButton(
          id: '$id-play',
          icon: playing
              ? ArcaneIcon.pause(size: IconSize.sm)
              : ArcaneIcon.play(size: IconSize.sm),
          tooltip: playing ? huiText('Pause') : huiText('Play'),
          size: ButtonSize.iconSm,
          onPressed: playback.toggle,
        ),
        _TimeLine(playback, id: '$id-time'),
        Watch<int>(
          on: <Listenable>[playback],
          pick: () => playback.tick.floor(),
          builder: (BuildContext context, int tick) {
            final String time = '$tick / ${formatNumber(length)}';
            return StyledBox.text(
              narrow
                  ? time
                  : huiText('{ticks} ticks', <String, Object?>{'ticks': time}),
              styles: const <BoxStyle>[_figures],
            );
          },
        ),
        ArcaneDropdownMenu(
          menuLabel: huiText('Speed'),
          alignment: DropdownAlignment.right,
          trigger: Button.ghost(
            label: rate,
            semanticLabel: huiText('Speed, {rate}', <String, Object?>{
              'rate': rate,
            }),
            icon: ArcaneIcon.chevronDown(size: IconSize.sm),
            iconPosition: ButtonIconPosition.trailing,
            size: ButtonSize.sm,
          ),
          items: <ArcaneMenuItem>[
            for (final double each in playSpeeds)
              MenuItemRadio(
                label: '${formatNumber(each)}x',
                group: 'speed',
                value: '$each',
                selected: each == speed,
                onChanged: (String next) => playback.speed = double.parse(next),
              ),
          ],
        ),
        IconButton(
          id: '$id-again',
          icon: ArcaneIcon.rotateCcw(size: IconSize.sm),
          tooltip: huiText('Again'),
          size: ButtonSize.iconSm,
          onPressed: playback.again,
        ),
        if (rolls)
          IconButton(
            id: '$id-roll',
            icon: ArcaneIcon.dices(size: IconSize.sm),
            tooltip: huiText('New roll'),
            size: ButtonSize.iconSm,
            onPressed: playback.roll,
          ),
      ],
    );
  }
}

/// The time line. A press jumps, a drag goes along whole ticks or takes the
/// mark under it along.
class _TimeLine extends StatefulWidget {
  const _TimeLine(this.playback, {required this.id});

  final Playback playback;
  final String id;

  @override
  State<_TimeLine> createState() => _TimeLineState();
}

class _TimeLineState extends State<_TimeLine> {
  /// Half of the grip, which stays inside of the line at both ends.
  static const double _half = 7;

  late final BoxDrag _drag = BoxDrag(
    slack: 0,
    along: Axis.horizontal,
    onPress: _press,
    onMove: _move,
    onRelease: _release,
  );

  /// How far beside a mark a press still takes it.
  static const double _reach = 12;

  _Taken? _taken;

  /// Pixels for a tick, and where the line begins.
  ({double left, double scale})? get _line {
    final BoxArea? box = PageWindow.of(context).areaOf(widget.id);
    final double? length = widget.playback.length;
    if (box == null || length == null || box.width <= _half * 2) return null;
    return (left: box.left + _half, scale: (box.width - _half * 2) / length);
  }

  void _press(PointerSpot spot) {
    _taken = null;
    final ({double left, double scale})? line = _line;
    if (line == null) return;
    double least = _reach;
    for (final PlayMark mark in widget.playback.marks) {
      final double off = (line.left + mark.tick * line.scale - spot.x).abs();
      if (mark.onMove == null || off > least) continue;
      least = off;
      _taken = _Taken(mark, spot.x, line.scale);
    }
    if (_taken == null) _to(spot);
  }

  void _move(PointerSpot spot) =>
      _taken == null ? _to(spot) : _taken!.to(spot.x);

  void _release(PointerSpot? spot) {
    final _Taken? taken = _taken;
    _taken = null;
    if (taken == null) return;
    if (taken.moved) {
      taken.mark.onDone?.call(spot != null);
    } else if (spot != null) {
      widget.playback.seek(taken.mark.tick);
    }
  }

  void _to(PointerSpot spot) {
    final ({double left, double scale})? line = _line;
    if (line == null) return;
    widget.playback.seek(((spot.x - line.left) / line.scale).roundToDouble());
  }

  /// Space plays. The arrows go by a tick, with Shift by a second, Home and
  /// End to the ends.
  bool _key(KeyPress press) {
    if (press.control || press.meta || press.alt || press.typing) return false;
    if (press.key == BoxKey.escape && _taken != null) {
      _release(null);
      return true;
    }
    final Playback playback = widget.playback;
    final double step = press.shift ? 1000 / millisecondsPerTick : 1;
    switch (press.key) {
      case BoxKey.space:
        playback.toggle();
      case BoxKey.arrowLeft:
        playback.seek(playback.tick - step);
      case BoxKey.arrowRight:
        playback.seek(playback.tick + step);
      case BoxKey.home:
        playback.seek(0);
      case BoxKey.end:
        playback.seek(playback.length ?? 0);
      default:
        return false;
    }
    return true;
  }

  static const BoxStyle _bar = BoxStyle(
    position: BoxPosition.relative,
    height: Length.px(WorkSize.row),
    grow: 1,
    basis: Length.px(80),
    minWidth: Length.zero,
    cursor: BoxCursor.pointer,
    touchPanning: TouchPanning.vertical,
    corners: BoxCorners.all(Length.px(6)),
    textPicking: TextPicking.none,
    on: <BoxOn>[BoxOn(BoxWhen.coarsePointer, BoxStyle(height: Length.px(44)))],
  );
  static const BoxStyle _inside = BoxStyle(
    position: BoxPosition.absolute,
    left: Length.px(_half),
    right: Length.px(_half),
    top: Length.zero,
    bottom: Length.zero,
  );
  static const BoxStyle _track = BoxStyle(
    position: BoxPosition.absolute,
    left: Length.zero,
    right: Length.zero,
    top: Length.percent(50),
    height: Length.px(4),
    margin: Insets.only(top: Length.px(-2)),
    corners: BoxCorners.all(Length.px(2)),
  );
  static const BoxStyle _mark = BoxStyle(
    position: BoxPosition.absolute,
    top: Length.percent(50),
    width: Length.px(3),
    height: Length.px(14),
    margin: Insets.only(left: Length.px(-1.5), top: Length.px(-7)),
    corners: BoxCorners.all(Length.px(1.5)),
  );
  static const BoxStyle _moves = BoxStyle(
    width: Length.px(5),
    margin: Insets.only(left: Length.px(-2.5), top: Length.px(-7)),
    cursor: BoxCursor.resizeColumn,
  );
  static const BoxStyle _grip = BoxStyle(
    position: BoxPosition.absolute,
    top: Length.percent(50),
    width: Length.px(12),
    height: Length.px(12),
    margin: Insets.only(left: Length.px(-6), top: Length.px(-6)),
    corners: BoxCorners.all(Length.px(6)),
  );

  @override
  Widget build(BuildContext context) => Watch<(double, List<PlayMark>)>(
    on: <Listenable>[widget.playback],
    pick: () => (widget.playback.tick, widget.playback.marks),
    builder: _build,
  );

  Widget _build(BuildContext context, (double, List<PlayMark>) now) {
    final (double tick, List<PlayMark> marks) = now;
    final WorkColors c = WorkColors.of(context);
    final double length = widget.playback.length ?? 0;
    double at(double tick) =>
        length <= 0 ? 0 : (tick / length * 100).clamp(0, 100);
    final List<String> here = <String>[
      for (final PlayMark each in marks)
        if (each.tick.floor() == tick.floor()) each.words,
    ];
    return StyledBox(
      id: widget.id,
      tabIndex: 0,
      reading: BoxReading.leftToRight,
      semantics: BoxSemantics(
        role: BoxRole.slider,
        label: huiText('Time'),
        axis: Axis.horizontal,
        range: BoxRange(
          tick.floorToDouble(),
          max: length <= 0 ? 1 : length,
          text: <String>[
            huiText('{tick} of {length} ticks', <String, Object?>{
              'tick': tick.floor(),
              'length': formatNumber(length),
            }),
            ...here,
          ].join(', '),
        ),
      ),
      drag: _drag,
      onKey: _key,
      styles: <BoxStyle>[
        _bar,
        BoxStyle(
          on: <BoxOn>[
            BoxOn(BoxWhen.focused, BoxStyle(outline: BoxLine(2, c.ring))),
          ],
        ),
      ],
      children: <Widget>[
        StyledBox(
          styles: const <BoxStyle>[_inside],
          children: <Widget>[
            StyledBox(
              styles: <BoxStyle>[
                _track,
                BoxStyle(background: c.muted.withOpacity(.4)),
              ],
            ),
            for (final PlayMark each in marks)
              StyledBox(
                title: each.words,
                styles: <BoxStyle>[
                  _mark,
                  if (each.onMove != null) _moves,
                  switch (each.tone) {
                    PlayTone.event => BoxStyle(background: c.link),
                    PlayTone.wait => BoxStyle(background: c.muted),
                    PlayTone.speech => BoxStyle(background: c.success),
                    PlayTone.unsent => BoxStyle(
                      background: c.panel,
                      border: BoxLines.all(BoxLine(1, c.link)),
                    ),
                  },
                ],
                moving: BoxStyle(left: Length.percent(at(each.tick))),
              ),
            StyledBox(
              styles: <BoxStyle>[
                _grip,
                BoxStyle(
                  background: c.ink,
                  border: BoxLines.all(BoxLine(2, c.panel)),
                  catchesPointer: false,
                ),
              ],
              moving: BoxStyle(left: Length.percent(at(tick))),
            ),
          ],
        ),
      ],
    );
  }
}

/// A mark that the pointer drags. The scale stays the one of the press, or the
/// line would run away under it.
final class _Taken {
  _Taken(this.mark, this._from, this._scale) : _at = mark.tick.roundToDouble();

  final PlayMark mark;
  final double _from, _scale;
  double _at;
  bool moved = false;

  void to(double x) {
    final double next = math.max(
      0,
      (mark.tick + (x - _from) / _scale).roundToDouble(),
    );
    if (next == _at) return;
    _at = next;
    moved = true;
    mark.onMove!(next);
  }
}
