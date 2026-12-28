import 'package:arcane_ui/arcane_ui.dart';

import '../../model/hui_component.dart';
import '../../preview/menu_place.dart' show hoverEasing, hoverShare;
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../session/editor_scope.dart';
import '../../stage/brush.dart';
import '../../stage/playback.dart';
import '../../stage/slots.dart';
import '../../state/notifier.dart';

/// Tick for tick how a component comes forward. It runs while somebody points
/// at it, and once after another easing or duration.
class EasingCurve extends StatefulWidget {
  const EasingCurve(this.easing, this.ticks, {super.key});

  EasingCurve.of(PropertyContext part, Object? value, {super.key})
    : easing = value is String
          ? HuiHoverEasing.fromJson(value)
          : huiRuntimeDefaultHoverEasing,
      ticks = switch (part.value(const JsonPath('data.hoverDurationTicks'))) {
        final num ticks => ticks.toInt().clamp(0, 40),
        _ => huiRuntimeDefaultHoverDurationTicks,
      };

  final HuiHoverEasing easing;
  final int ticks;

  @override
  State<EasingCurve> createState() => _EasingCurveState();
}

class _EasingCurveState extends State<EasingCurve> {
  final CurveRun _run = CurveRun();

  @override
  void didUpdateWidget(EasingCurve oldWidget) {
    if (oldWidget.easing == widget.easing && oldWidget.ticks == widget.ticks) {
      return;
    }
    _run.start(widget.ticks);
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _run.frames = EditorScope.of(context).playback.frames;
    return StyledBox(
      semantics: BoxSemantics.decoration,
      styles: const <BoxStyle>[_box],
      onTap: () => _run.start(widget.ticks),
      onHover: (bool isOver) =>
          isOver ? _run.point(widget.ticks) : _run.leave(),
      children: <Widget>[
        PlatformSlot<DrawnPicture>(
          pictureSlot,
          DrawnPicture(label: '', repaint: _run, paint: _paint),
          fallback: const SizedBox.shrink(),
        ),
      ],
    );
  }

  static const BoxStyle _box = BoxStyle(
    position: BoxPosition.relative,
    width: Length.px(64),
    height: Length.px(32),
    shrink: 0,
    corners: BoxCorners.all(Length.px(3)),
    overflowX: BoxOverflow.hidden,
    overflowY: BoxOverflow.hidden,
  );

  static const String _ground = '#1d1d20', _way = '#7f7f8a', _here = '#ffd75e';

  /// The way goes a tenth beyond its end with "Back out".
  static const double _air = 5, _most = 1.12;

  void _paint(Brush brush, double width, double height) {
    brush
      ..fill = _ground
      ..fillRectPx(0, 0, width, height);
    final int ticks = widget.ticks < 1 ? 1 : widget.ticks;
    double x(double tick) => _air + tick / ticks * (width - _air * 2);
    double y(double share) =>
        height - _air - share / _most * (height - _air * 2);
    double share(int tick) => hoverShare(tick, widget.ticks, widget.easing);
    brush
      ..stroke = _way
      ..lineWidth = 1.5;
    const int pieces = 24;
    double before = 0;
    for (int at = 1; at <= pieces; at++) {
      final double now = hoverEasing(at / pieces, widget.easing);
      brush.linePx(
        x((at - 1) / pieces * ticks),
        y(before),
        x(at / pieces * ticks),
        y(now),
      );
      before = now;
    }
    brush.fill = _way;
    if (ticks <= 10) {
      for (int tick = 0; tick <= ticks; tick++) {
        brush.circlePx(x(tick.toDouble()), y(share(tick)), 2);
      }
    }
    final int at = _run.tick.clamp(0, ticks);
    brush
      ..fill = _here
      ..circlePx(x(at.toDouble()), y(share(at)), 3);
  }
}

/// The ticks of a curve that runs. It stands at its end.
final class CurveRun extends ChangeNotifier {
  CurveRun({int Function()? clock}) : _clock = clock ?? _now;

  static int _now() => DateTime.now().millisecondsSinceEpoch;

  final int Function() _clock;
  FrameSource? frames;

  /// Milliseconds before the first tick, and at the end before it runs again.
  static const int _before = 250, _behind = 700;

  int _since = 0, _ticks = 0;
  bool _isPointed = false;
  void Function()? _stop;

  /// Far behind the end while nothing runs.
  int get tick => _tick;
  int _tick = 1 << 20;

  bool get runs => _stop != null;

  void start(int ticks) {
    _ticks = ticks;
    _since = _clock();
    _set(0);
    _stop ??= frames?.call(_frame);
    if (_stop == null) _set(ticks);
  }

  void point(int ticks) {
    if (_isPointed) return;
    _isPointed = true;
    start(ticks);
  }

  /// What has begun goes on to its end.
  void leave() => _isPointed = false;

  void _frame() {
    final int past = _clock() - _since - _before;
    final int tick = past < 0 ? 0 : past ~/ millisecondsPerTick;
    if (tick < _ticks) return _set(tick);
    _set(_ticks);
    if (past < _ticks * millisecondsPerTick + _behind) return;
    if (_isPointed) return start(_ticks);
    _stop?.call();
    _stop = null;
  }

  void _set(int tick) {
    if (tick == _tick) return;
    _tick = tick;
    notifyListeners();
  }

  @override
  void dispose() {
    _stop?.call();
    _stop = null;
    super.dispose();
  }
}
