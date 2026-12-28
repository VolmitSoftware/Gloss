import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart' show BoxKey, KeyPress;
import 'package:gloss_editor/stage/slots.dart';
import 'package:web/web.dart' as web;

/// Turns what a pointer, two fingers, a wheel and the keys do on [element]
/// into the calls of a [StageInput].
final class StageListener {
  StageListener(this.element, this._input, {this.onDone}) {
    for (final String type in _heard) {
      element.addEventListener(
        type,
        _handler,
        web.AddEventListenerOptions(passive: false),
      );
    }
    web.document
      ..addEventListener('pointerlockchange', _lockHandler)
      ..addEventListener('pointerlockerror', _lockHandler);
  }

  static const List<String> _heard = <String>[
    'pointerdown',
    'pointermove',
    'pointerup',
    'pointercancel',
    'pointerleave',
    'contextmenu',
    'wheel',
    'keydown',
    'keyup',
    'blur',
  ];

  final web.HTMLElement element;

  /// Read for every event, because a stage gives a new one with every change.
  final StageInput Function() _input;

  /// Runs after every event, for the shape of the pointer.
  final void Function()? onDone;

  late final JSFunction _handler = _on.toJS;
  late final JSFunction _lockHandler = _onLock.toJS;

  void dispose() {
    for (final String type in _heard) {
      element.removeEventListener(type, _handler);
    }
    web.document
      ..removeEventListener('pointerlockchange', _lockHandler)
      ..removeEventListener('pointerlockerror', _lockHandler);
    if (_holds) web.document.exitPointerLock();
  }

  void _on(web.Event event) {
    switch (event.type) {
      case 'pointerdown':
        _press(event as web.PointerEvent);
      case 'pointermove':
        _move(event as web.PointerEvent);
      case 'pointerup':
        _release(event as web.PointerEvent, cancelled: false);
      case 'pointercancel':
        _release(event as web.PointerEvent, cancelled: true);
      case 'pointerleave':
        if (_drag == null) _input().onLeave?.call();
      case 'contextmenu':
        _menu(event as web.MouseEvent);
      case 'wheel':
        _wheel(event as web.WheelEvent);
      case 'keydown':
        _keyDown(event as web.KeyboardEvent);
      case 'keyup':
        _keyUp(event as web.KeyboardEvent);
      case 'blur':
        _letGo();
    }
    onDone?.call();
  }

  // --- pointers -----------------------------------------------------------------

  /// Where every finger is that touches the stage.
  final Map<int, ({double x, double y})> _fingers =
      <int, ({double x, double y})>{};

  /// The pointer that presses. The others only count for a pinch.
  int? _drag;
  int _button = 0;

  /// The last press, for a double one.
  double _pressedAt = double.negativeInfinity;
  ({double x, double y}) _pressedPlace = (x: 0, y: 0);
  int _presses = 0;

  ({double x, double y}) _place(web.Event event) {
    final web.DOMRect box = element.getBoundingClientRect();
    return (
      x: _number(event, 'clientX') - box.left,
      y: _number(event, 'clientY') - box.top,
    );
  }

  StagePoint _point(web.Event event, {int button = 0, int presses = 1}) {
    final ({double x, double y}) at = _place(event);
    final web.MouseEvent mouse = event as web.MouseEvent;
    return StagePoint(
      at.x,
      at.y,
      button: button,
      presses: presses,
      shift: mouse.shiftKey,
      alt: mouse.altKey,
      mod: mouse.ctrlKey || mouse.metaKey,
      touch:
          mouse.isA<web.PointerEvent>() &&
          (mouse as web.PointerEvent).pointerType == 'touch',
    );
  }

  void _press(web.PointerEvent event) {
    final StageInput input = _input();
    if (input.isEmpty) return;
    // The frame around the stage is for the keyboard, not for a press.
    element.focus(web.FocusOptions(preventScroll: true, focusVisible: false));
    if (event.pointerType == 'touch') {
      // Else the mouse press that a browser makes up after a tap takes the
      // focus from the field of a dialog that the tap opened.
      event.preventDefault();
      _fingers[event.pointerId] = _place(event);
      if (_fingers.length == 2) {
        // What the first finger began is not what the person wants.
        if (_drag != null) {
          _drag = null;
          input.onRelease?.call(null);
        }
        _spread = _spreadNow();
        return;
      }
      if (_fingers.length > 2) return;
    }
    if (_holds) {
      // Without a pointer there is no place and no drag, only the press.
      _button = event.button;
      input.onPress?.call(_point(event, button: _button));
      return;
    }
    if (_drag != null) return;
    final double now = event.timeStamp;
    final ({double x, double y}) at = _place(event);
    final bool again =
        now - _pressedAt < 400 &&
        (at.x - _pressedPlace.x).abs() < 6 &&
        (at.y - _pressedPlace.y).abs() < 6 &&
        event.button == _button;
    _presses = again ? _presses + 1 : 1;
    _pressedAt = now;
    _pressedPlace = at;
    _button = event.button;
    _drag = event.pointerId;
    if (element.isConnected) element.setPointerCapture(event.pointerId);
    // The wheel would start to scroll the page.
    if (event.button == 1) event.preventDefault();
    if (input.onLook != null && event.pointerType == 'mouse') {
      _askForMouse();
    }
    input.onPress?.call(_point(event, button: _button, presses: _presses));
  }

  void _move(web.PointerEvent event) {
    final StageInput input = _input();
    if (_holds) {
      input.onLook?.call(
        _number(event, 'movementX'),
        _number(event, 'movementY'),
      );
      return;
    }
    if (_fingers.containsKey(event.pointerId)) {
      _fingers[event.pointerId] = _place(event);
      if (_fingers.length == 2) {
        _pinch(event, input);
        return;
      }
    }
    if (_drag == event.pointerId) {
      input.onMove?.call(_point(event, button: _button));
    } else if (_drag == null && event.pointerType != 'touch') {
      input.onHover?.call(_point(event));
    }
  }

  void _release(web.PointerEvent event, {required bool cancelled}) {
    if (_holds) {
      _input().onRelease?.call(
        cancelled ? null : _point(event, button: _button),
      );
      return;
    }
    _fingers.remove(event.pointerId);
    if (_fingers.length < 2) _spread = null;
    if (_drag != event.pointerId) return;
    _drag = null;
    _input().onRelease?.call(
      cancelled ? null : _point(event, button: _button, presses: _presses),
    );
  }

  void _menu(web.MouseEvent event) {
    final StageInput input = _input();
    if (input.isEmpty) return;
    event.preventDefault();
    input.onMenu?.call(_point(event, button: 2));
  }

  // --- zoom ---------------------------------------------------------------------

  ({double x, double y, double distance})? _spread;

  ({double x, double y, double distance}) _spreadNow() {
    final List<({double x, double y})> two = _fingers.values
        .take(2)
        .toList(growable: false);
    final double dx = two[0].x - two[1].x, dy = two[0].y - two[1].y;
    return (
      x: (two[0].x + two[1].x) / 2,
      y: (two[0].y + two[1].y) / 2,
      distance: math.sqrt(dx * dx + dy * dy),
    );
  }

  void _pinch(web.PointerEvent event, StageInput input) {
    final ({double x, double y, double distance})? before = _spread;
    final ({double x, double y, double distance}) now = _spread = _spreadNow();
    if (before == null) return;
    input.onTravel?.call(
      StagePoint(now.x, now.y, touch: true),
      now.x - before.x,
      now.y - before.y,
      before.distance <= 0 ? 1 : now.distance / before.distance,
    );
  }

  void _wheel(web.WheelEvent event) {
    final StageInput input = _input();
    if (input.onTravel == null) return;
    event.preventDefault();
    final double pixels =
        _number(event, 'deltaY') *
        switch (event.deltaMode) {
          web.WheelEvent.DOM_DELTA_LINE => 16,
          web.WheelEvent.DOM_DELTA_PAGE => element.clientHeight,
          _ => 1,
        };
    input.onTravel!(_point(event), 0, 0, math.exp(-pixels * .0015));
  }

  // --- keys ---------------------------------------------------------------------

  final Set<String> _down = <String>{};

  static String? _nameOf(web.KeyboardEvent event) => switch (event.key) {
    ' ' => 'space',
    'Shift' => 'shift',
    'Tab' => 'tab',
    'ArrowUp' => 'up',
    'ArrowDown' => 'down',
    'ArrowLeft' => 'left',
    'ArrowRight' => 'right',
    final String key when key.length == 1 =>
      key.codeUnitAt(0) < 128
          ? key.toLowerCase()
          : _placeOf(event) ?? key.toLowerCase(),
    _ => null,
  };

  /// The letter or digit that a key has on an English keyboard. Keys with
  /// Cyrillic or Hebrew letters go by it.
  static String? _placeOf(web.KeyboardEvent event) =>
      event.code.startsWith('Key') || event.code.startsWith('Digit')
      ? event.code.substring(event.code.length - 1).toLowerCase()
      : null;

  static KeyPress _pressOf(web.KeyboardEvent event) => KeyPress(
    switch (event.key) {
      'ArrowUp' => BoxKey.arrowUp,
      'ArrowDown' => BoxKey.arrowDown,
      'ArrowLeft' => BoxKey.arrowLeft,
      'ArrowRight' => BoxKey.arrowRight,
      'Home' => BoxKey.home,
      'End' => BoxKey.end,
      'PageUp' => BoxKey.pageUp,
      'PageDown' => BoxKey.pageDown,
      'Enter' => BoxKey.enter,
      ' ' => BoxKey.space,
      'Escape' => BoxKey.escape,
      'Tab' => BoxKey.tab,
      'Delete' => BoxKey.delete,
      'Backspace' => BoxKey.backspace,
      _ => BoxKey.other,
    },
    character: event.key.length == 1 ? event.key : null,
    place: _placeOf(event),
    shift: event.shiftKey,
    control: event.ctrlKey,
    alt: event.altKey,
    meta: event.metaKey,
  );

  void _keyDown(web.KeyboardEvent event) {
    // Keys of a box inside the picture belong to that box.
    if (event.target != element) return;
    final StageInput input = _input();
    final String? name = _nameOf(event);
    // A letter that goes down with one of these never comes up on a Mac.
    if (name != null && !event.metaKey && !event.ctrlKey && _down.add(name)) {
      input.onDown?.call(Set<String>.unmodifiable(_down));
    }
    if (input.onKey?.call(_pressOf(event)) ?? false) {
      event
        ..preventDefault()
        ..stopPropagation();
    }
  }

  void _keyUp(web.KeyboardEvent event) {
    if (event.key == 'Meta' || event.key == 'Control') return _letGo();
    if (_down.remove(_nameOf(event))) {
      _input().onDown?.call(Set<String>.unmodifiable(_down));
    }
  }

  void _letGo() {
    if (_down.isEmpty) return;
    _down.clear();
    _input().onDown?.call(const <String>{});
  }

  // --- the held mouse -------------------------------------------------------------

  bool _holds = false;

  /// The answer comes as an event. What a browser also promises fails with a
  /// refusal, and nobody waits for it.
  void _askForMouse() {
    const String ask = 'requestPointerLock';
    // A tablet with a mouse has a browser that cannot hold it.
    if (!element.hasProperty(ask.toJS).toDart) {
      Timer.run(() => _input().onHeld?.call(false, refused: true));
      return;
    }
    final JSAny? promised = element.callMethod<JSAny?>(ask.toJS);
    if (promised == null || !promised.isA<JSPromise<JSAny?>>()) return;
    unawaited(
      (promised as JSPromise<JSAny?>).toDart.then<void>(
        (JSAny? _) {},
        onError: (Object _) {},
      ),
    );
  }

  /// Gives the mouse back once the stage does not look around any more.
  void follow() {
    if (_holds && _input().onLook == null) web.document.exitPointerLock();
  }

  void _onLock(web.Event event) {
    final StageInput input = _input();
    if (event.type == 'pointerlockerror') {
      if (input.onLook != null) input.onHeld?.call(false, refused: true);
      return;
    }
    final bool holds = web.document.pointerLockElement == element;
    if (holds == _holds) return;
    _holds = holds;
    if (holds) _drag = null;
    input.onHeld?.call(holds);
    onDone?.call();
  }

  /// Browsers answer fractions where `package:web` says `int`.
  static double _number(web.Event event, String name) {
    final JSAny? value = event.getProperty<JSAny?>(name.toJS);
    return value != null && value.isA<JSNumber>()
        ? (value as JSNumber).toDartDouble
        : 0;
  }
}

/// The name of [cursor] in a stylesheet.
String cursorName(StageCursor cursor) => switch (cursor) {
  StageCursor.arrow => 'default',
  StageCursor.pointer => 'pointer',
  StageCursor.text => 'text',
  StageCursor.move => 'move',
  StageCursor.grab => 'grab',
  StageCursor.grabbing => 'grabbing',
  StageCursor.crosshair => 'crosshair',
  StageCursor.resizeHorizontal => 'ew-resize',
  StageCursor.resizeVertical => 'ns-resize',
  StageCursor.resizeDown => 'nwse-resize',
  StageCursor.resizeUp => 'nesw-resize',
};
