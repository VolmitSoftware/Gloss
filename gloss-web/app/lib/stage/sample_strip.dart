import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

/// Where a value lies on a strip.
final class StripScale {
  const StripScale(this.min, this.max, {this.roomBelow = false});

  final double min, max;

  /// Whether small values get more room than large ones.
  final bool roomBelow;

  double _bent(double value) => roomBelow ? math.sqrt(value) : value;

  /// 0 at the left end, 1 at the right one.
  double shareOf(double value) =>
      ((_bent(value) - _bent(min)) / (_bent(max) - _bent(min))).clamp(0, 1);

  double valueAt(double share) {
    final double bent =
        _bent(min) + (_bent(max) - _bent(min)) * share.clamp(0, 1);
    return (roomBelow ? bent * bent : bent).clamp(min, max);
  }
}

/// A place on a strip. [written] stands below it, [words] are its tooltip.
final class StripMark {
  const StripMark(this.at, {this.words, this.written, this.onDrag});

  final double at;
  final String? words, written;

  /// Null for a mark that nobody moves.
  final StripDrag? onDrag;
}

/// What a mark does while it is dragged, as one step. [end] with false gives
/// the old value back.
abstract interface class StripDrag {
  void move(double value);
  void end({required bool keeps});
}

/// A track with a grip, and with marks that can have grips of their own.
class SampleStrip extends StatefulWidget {
  const SampleStrip({
    required this.id,
    required this.label,
    required this.value,
    required this.text,
    required this.scale,
    required this.onValue,
    this.step = 1,
    this.stride = 10,
    this.marks = const <StripMark>[],
    this.colours = const <Color>[],
    super.key,
  });

  final String id, label;
  final double value;

  /// The value as it is read out.
  final String text;
  final StripScale scale;
  final ValueChanged<double> onValue;

  /// What an arrow key adds, alone and with Shift.
  final double step, stride;
  final List<StripMark> marks;

  /// Of the track, from left to right in equal parts.
  final List<Color> colours;

  @override
  State<SampleStrip> createState() => _SampleStripState();
}

class _SampleStripState extends State<SampleStrip> {
  /// Half of the grip, which stays inside of the strip at both ends.
  static const double _half = 7;

  /// How near to a mark a press takes it, in pixels.
  static const double _near = 9;

  /// The mark that is dragged, null for the value itself.
  StripDrag? _held;

  late final BoxDrag _drag = BoxDrag(
    slack: 0,
    along: Axis.horizontal,
    onPress: _press,
    onMove: _move,
    onRelease: (PointerSpot? spot) => _drop(keeps: spot != null),
  );

  @override
  void dispose() => _drop(keeps: true);

  void _drop({required bool keeps}) {
    final StripDrag? held = _held;
    _held = null;
    held?.end(keeps: keeps);
  }

  (double x, double width)? _along(PointerSpot spot) {
    final BoxArea? box = PageWindow.of(context).areaOf(widget.id);
    if (box == null || box.width <= _half * 2) return null;
    return (spot.x - box.left - _half, box.width - _half * 2);
  }

  void _press(PointerSpot spot) {
    final (double, double)? along = _along(spot);
    if (along == null) return;
    final (double x, double width) = along;
    double off(double value) => (x - widget.scale.shareOf(value) * width).abs();
    double nearest = math.min(_near, off(widget.value));
    for (final StripMark mark in widget.marks) {
      if (mark.onDrag == null || off(mark.at) >= nearest) continue;
      nearest = off(mark.at);
      _held = mark.onDrag;
    }
    if (_held == null) _move(spot);
  }

  void _move(PointerSpot spot) {
    final (double, double)? along = _along(spot);
    if (along == null) return;
    final double value = widget.scale.valueAt(along.$1 / along.$2);
    final double stepped = (value / widget.step).round() * widget.step;
    if (_held case final StripDrag held) {
      held.move(stepped);
    } else {
      widget.onValue(stepped);
    }
  }

  bool _key(KeyPress press) {
    if (press.control || press.meta || press.alt || press.typing) return false;
    final double by = press.shift ? widget.stride : widget.step;
    final double? next = switch (press.key) {
      BoxKey.arrowLeft || BoxKey.arrowDown => widget.value - by,
      BoxKey.arrowRight || BoxKey.arrowUp => widget.value + by,
      BoxKey.home => widget.scale.min,
      BoxKey.end => widget.scale.max,
      _ => null,
    };
    if (next == null) return false;
    widget.onValue(next.clamp(widget.scale.min, widget.scale.max));
    return true;
  }

  static const BoxStyle _bar = BoxStyle(
    position: BoxPosition.relative,
    height: Length.px(WorkSize.row),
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
  static const BoxStyle _painted = BoxStyle(
    height: Length.px(14),
    margin: Insets.only(top: Length.px(-7)),
    corners: BoxCorners.all(Length.px(3)),
  );
  static const BoxStyle _mark = BoxStyle(
    position: BoxPosition.absolute,
    top: Length.percent(50),
    width: Length.px(1),
    height: Length.px(10),
    margin: Insets.only(top: Length.px(-5)),
  );
  static const BoxStyle _handle = BoxStyle(
    width: Length.px(5),
    height: Length.px(18),
    margin: Insets.only(left: Length.px(-2.5), top: Length.px(-9)),
    corners: BoxCorners.all(Length.px(2)),
    cursor: BoxCursor.resizeColumn,
  );
  static const BoxStyle _grip = BoxStyle(
    position: BoxPosition.absolute,
    top: Length.percent(50),
    width: Length.px(12),
    height: Length.px(12),
    margin: Insets.only(left: Length.px(-6), top: Length.px(-6)),
    corners: BoxCorners.all(Length.px(6)),
    catchesPointer: false,
  );
  static const BoxStyle _figures = BoxStyle(
    position: BoxPosition.relative,
    height: Length.px(14),
    margin: Insets.symmetric(horizontal: Length.px(_half)),
    fontSize: Length.px(11),
    tabularFigures: true,
    whiteSpace: WhiteSpace.nowrap,
  );

  BoxStyle _at(double value) =>
      BoxStyle(left: Length.percent(widget.scale.shareOf(value) * 100));

  @override
  Widget build(BuildContext context) {
    final WorkColors c = WorkColors.of(context);
    final List<Color> colours = widget.colours;
    final Iterable<StripMark> written = widget.marks.where(
      (StripMark mark) => mark.written != null,
    );
    return StyledBox(
      styles: const <BoxStyle>[BoxStyle(minWidth: Length.zero)],
      children: <Widget>[
        StyledBox(
          id: widget.id,
          tabIndex: 0,
          reading: BoxReading.leftToRight,
          semantics: BoxSemantics(
            role: BoxRole.slider,
            label: widget.label,
            axis: Axis.horizontal,
            range: BoxRange(
              widget.value,
              min: widget.scale.min,
              max: widget.scale.max,
              text: widget.text,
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
                    if (colours.isEmpty)
                      BoxStyle(background: c.muted.withOpacity(.4))
                    else ...<BoxStyle>[
                      _painted,
                      BoxStyle(
                        fills: <BoxFill>[
                          LinearFill(90, <ColorStop>[
                            for (final (int at, Color colour)
                                in colours.indexed)
                              ColorStop(
                                colour,
                                Length.percent(at / (colours.length - 1) * 100),
                              ),
                          ]),
                        ],
                      ),
                    ],
                  ],
                ),
                for (final StripMark mark in widget.marks)
                  StyledBox(
                    title: mark.words,
                    styles: <BoxStyle>[
                      _mark,
                      BoxStyle(background: c.muted),
                      if (mark.onDrag != null) ...<BoxStyle>[
                        _handle,
                        BoxStyle(background: c.link),
                      ],
                    ],
                    moving: _at(mark.at),
                  ),
                StyledBox(
                  styles: <BoxStyle>[
                    _grip,
                    BoxStyle(
                      background: c.ink,
                      border: BoxLines.all(BoxLine(2, c.panel)),
                    ),
                  ],
                  moving: _at(widget.value),
                ),
              ],
            ),
          ],
        ),
        if (written.isNotEmpty)
          StyledBox(
            semantics: const BoxSemantics(hidden: true),
            styles: <BoxStyle>[
              _figures,
              BoxStyle(color: c.muted),
            ],
            children: <Widget>[
              for (final StripMark mark in written)
                StyledBox.text(
                  mark.written!,
                  styles: <BoxStyle>[
                    const BoxStyle(
                      position: BoxPosition.absolute,
                      shift: Shift(x: Length.percent(-50)),
                    ),
                    _at(mark.at),
                  ],
                ),
            ],
          ),
      ],
    );
  }
}
