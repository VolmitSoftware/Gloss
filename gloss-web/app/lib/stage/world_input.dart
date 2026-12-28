import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:block_stage/block_stage.dart' show WalkInput;

import 'slots.dart';
import 'world_controller.dart';

/// Moves the camera of a world with the pointer and the keys: a drag turns it,
/// a drag with Shift or another button moves it, a wheel or two fingers zoom,
/// and W A S D with Space and Shift fly or walk. A finger that stays is the
/// second button.
final class WorldInput {
  WorldInput(this.world);

  final WorldController world;

  StagePoint? _at, _from;
  bool _moves = false;
  WorldHold? _hold;
  Timer? _stays;

  static const double _yawPerPixel = .32, _pitchPerPixel = .24;

  /// A finger shakes more than a mouse.
  static const double _still = 4, _stillFinger = 10;
  static const Duration _long = Duration(milliseconds: 500);

  /// A picture that uses some of these itself gives them in [own]; what it
  /// leaves out is the camera's.
  StageInput input([StageInput own = const StageInput()]) => StageInput(
    onPress: own.onPress ?? _press,
    onMove: own.onMove ?? _move,
    onRelease: own.onRelease ?? _release,
    onHover: own.onHover ?? _hover,
    onLeave: own.onLeave ?? _leave,
    onMenu: own.onMenu,
    onTravel: own.onTravel ?? _travel,
    onLook: own.onLook,
    onHeld: own.onHeld,
    onKey: own.onKey ?? _key,
    onDown: own.onDown ?? _down,
  );

  void _hover(StagePoint at) => world.pointer = at;
  void _leave() => world.pointer = null;

  void _press(StagePoint at) {
    _at = _from = at;
    _moves = at.shift || at.button == 1;
    _hold = at.button == 0 ? world.onHold?.call(at) : null;
    _stays?.cancel();
    if (at.touch) _stays = Timer(_long, _stayed);
  }

  void _stayed() {
    final StagePoint? from = _from;
    _forget();
    if (from == null) return;
    world.onPick?.call(StagePoint(from.x, from.y, button: 2, touch: true));
  }

  void _move(StagePoint at) {
    final StagePoint? before = _at;
    if (before == null) return;
    if (_from case final StagePoint from) {
      final double dx = at.x - from.x, dy = at.y - from.y;
      final double still = at.touch ? _stillFinger : _still;
      if (dx * dx + dy * dy < still * still) return;
      _from = null;
      _stays?.cancel();
      if (from.button == 2) _moves = true;
    }
    _at = at;
    if (_hold case final WorldHold hold) return hold.move(at);
    final double dx = at.x - before.x, dy = at.y - before.y;
    if (_moves) {
      world.slideBy(dx, dy);
    } else {
      world.turnBy(dx * _yawPerPixel, dy * _pitchPerPixel);
    }
  }

  void _release(StagePoint? at) {
    final StagePoint? from = _from;
    if (from == null) _hold?.end(keeps: at != null);
    _forget();
    if (at != null && from != null) world.onPick?.call(from);
  }

  void _forget() {
    _stays?.cancel();
    _at = _from = null;
    _hold = null;
  }

  /// Whether something was held that is now as before.
  bool _giveUp() {
    final WorldHold? hold = _hold;
    if (hold == null || _from != null) return false;
    _forget();
    hold.end(keeps: false);
    return true;
  }

  void _travel(StagePoint _, double dx, double dy, double zoom) {
    if (zoom != 1) world.zoomBy(zoom);
    if (dx != 0 || dy != 0) world.slideBy(dx, dy);
  }

  // --- walking ----------------------------------------------------------------

  Set<String> _held = const <String>{};
  VoidCallback? _flight;
  Duration? _last;

  /// Gives the frames while a key is down. The view sets it.
  VoidCallback Function(ValueChanged<Duration> onFrame)? frames;

  /// Blocks in a second, as fast as a player who walks.
  static const double _speed = 4.317;

  static const Set<String> _steps = <String>{
    'w',
    'a',
    's',
    'd',
    'space',
    'shift',
  };

  bool _key(KeyPress press) =>
      press.key == BoxKey.escape ? _giveUp() : _walks(press);

  /// The arrow keys walk like the letters; both must not scroll a pane.
  static bool _walks(KeyPress press) =>
      !press.control &&
      !press.meta &&
      !press.alt &&
      (const <BoxKey>{
            BoxKey.arrowUp,
            BoxKey.arrowDown,
            BoxKey.arrowLeft,
            BoxKey.arrowRight,
            BoxKey.space,
          }.contains(press.key) ||
          const <String>{
            'w',
            'a',
            's',
            'd',
          }.contains(press.character?.toLowerCase()));

  void _down(Set<String> down) {
    _held = <String>{
      for (final String key in down)
        switch (key) {
          'up' => 'w',
          'down' => 's',
          'left' => 'a',
          'right' => 'd',
          _ => key,
        },
    }.intersection(_steps);
    if (world.asPlayer) {
      _stop();
      world.walk.input = world.holds
          ? WalkInput.none
          : WalkInput(
              forward: _axis('w', 's'),
              left: _axis('a', 'd'),
              jump: _held.contains('space'),
              sneak: _held.contains('shift'),
            );
      world.notify();
    } else if (_held.isEmpty) {
      _stop();
    } else {
      _last = null;
      _flight ??= frames?.call(_step);
    }
  }

  void _step(Duration now) {
    final Duration? last = _last;
    _last = now;
    if (last == null) return;
    final double far =
        _speed * (now - last).inMilliseconds.clamp(0, 100) / 1000;
    // Shift moves the view while a drag is on its way, so only without one it
    // lowers the camera.
    world.flyBy(
      _axis('w', 's') * far,
      _axis('d', 'a') * far,
      _axis('space', _at != null ? '' : 'shift') * far,
    );
  }

  double _axis(String more, String less) =>
      (_held.contains(more) ? 1 : 0) - (_held.contains(less) ? 1 : 0);

  void _stop() {
    _flight?.call();
    _flight = null;
  }

  void dispose() {
    _giveUp();
    _forget();
    _stop();
  }
}
