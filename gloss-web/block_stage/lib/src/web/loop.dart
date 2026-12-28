import 'dart:js_interop';
import 'dart:math' as math;

import 'package:web/web.dart' as web;

import '../camera/eye.dart';
import '../stage/stage.dart';
import '../stage/stage_clock.dart';
import '../stage/stage_frame.dart';
import 'painter.dart';
import 'stage_picture.dart';

/// Asks for a picture when there is something new to see, and for none when
/// there is not.
final class StageLoop {
  StageLoop({
    required this.painter,
    required this.stage,
    required this.rig,
    StageClock? clock,
    this.before,
    this.after,
  }) : clock = clock ?? StageClock() {
    painter.onReturn = touch;
  }

  final StagePainter painter;
  Stage stage;
  CameraRig rig;
  StageClock clock;

  /// Moves what the editor moves itself, before each picture. True asks for
  /// another picture as long as the clock runs.
  bool Function(double ticks)? before;

  /// The picture is on the canvas: time to move press areas along.
  void Function(StageFrame frame)? after;

  double _width = 0;
  double _height = 0;
  double _density = 1;
  int? _request;
  double? _last;
  bool _asleep = false;
  bool _stopped = false;
  bool _resting = true;
  int? _timer;
  int _slow = 0;
  int _quick = 0;

  /// The last picture.
  StageFrame? frame;

  /// How many pictures were painted.
  int pictures = 0;

  void resize(double width, double height, [double? density]) {
    if (width <= 0 || height <= 0) return;
    _width = width;
    _height = height;
    _density = math.min(density ?? web.window.devicePixelRatio, 3);
    touch();
  }

  /// Something changed.
  void touch() {
    if (_stopped || _asleep || _width == 0 || _request != null) return;
    _wake();
    _request = web.window.requestAnimationFrame(_paint.toJS);
  }

  void _wake() {
    final int? timer = _timer;
    if (timer != null) web.window.clearTimeout(timer);
    _timer = null;
  }

  /// Stands still while nobody sees the canvas.
  set seen(bool value) {
    _asleep = !value;
    _last = null;
    if (value) {
      touch();
    } else {
      _wake();
    }
  }

  /// What the canvas shows as a file, made smaller where it is larger than
  /// [StagePainter.widest] by [StagePainter.highest]. A hidden page paints
  /// nothing, so this shows the stage as it is now, not the last picture.
  Future<StagePicture> picture({
    Duration patience = const Duration(seconds: 10),
  }) {
    final bool laid = _width > 0;
    final double width = laid ? _width : 1280, height = laid ? _height : 720;
    return painter.pictureOf(
      () {
        before?.call(clock.ticks);
        return StageFrame.of(
          stage,
          eye: rig.eye,
          time: clock.ticks,
          width: width,
          height: height,
        );
      },
      density: math.min(
        _density,
        math.min(StagePainter.widest / width, StagePainter.highest / height),
      ),
      patience: patience,
    );
  }

  void _paint(double now) {
    _request = null;
    if (_stopped || _asleep || painter.lost) return;
    if (!painter.ready) return touch();
    final double passed = _last == null ? 0 : (now - _last!) / 1000;
    _last = now;
    if (_resting) {
      clock.advance(passed);
      rig.advance(1 / 60);
    } else {
      _judge(passed);
      // A page that was hidden goes on from where it was.
      final double shown = math.min(passed, 0.25);
      clock.advance(shown);
      rig.advance(shown);
    }
    final bool moves = before?.call(clock.ticks) ?? false;
    painter.resize(_width, _height, _density);
    final StageFrame next = StageFrame.of(
      stage,
      eye: rig.eye,
      time: clock.ticks,
      width: _width,
      height: _height,
    );
    frame = next;
    painter.paint(next, quick: true);
    pictures++;
    after?.call(next);
    _goOn(next, moves: moves);
  }

  void _goOn(StageFrame shown, {required bool moves}) {
    double ticks = double.infinity;
    if (clock.plays && clock.rate > 0) {
      ticks = moves
          ? 0
          : math.min(shown.changesIn, painter.textures.changesIn) / clock.rate;
    }
    _resting = rig.rests && ticks > 1;
    if (!_resting || painter.unfinished) {
      touch();
      return;
    }
    // At rest there is time for every pixel.
    if (painter.fineness < 1) {
      painter.fineness = 1;
      touch();
    }
    if (ticks.isFinite) {
      _timer = web.window.setTimeout(touch.toJS, (ticks * 50).ceil().toJS);
    }
  }

  void _judge(double passed) {
    if (passed > 0.1) return;
    if (passed > 1 / 42) {
      _slow++;
      _quick = 0;
    } else {
      _quick++;
    }
    if (_slow > 12) {
      _slow = 0;
      if (painter.fineness * _density > 1) {
        painter.fineness = math.max(1 / _density, painter.fineness * 0.8);
      } else if (painter.samples > 2) {
        painter.samples = 2;
      }
    }
    if (_quick > 120) _slow = 0;
  }

  void dispose() {
    _stopped = true;
    _wake();
    final int? request = _request;
    if (request != null) web.window.cancelAnimationFrame(request);
    painter.onReturn = null;
  }
}
