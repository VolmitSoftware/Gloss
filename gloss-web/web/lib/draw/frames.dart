import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Draws once in the next frame of the screen, however often it is asked. A
/// picture that nobody asks about costs nothing.
final class Frames {
  Frames(this._draw);

  /// Answers whether it wants to be drawn again right away.
  final bool Function() _draw;
  late final JSFunction _frame = _run.toJS;
  bool _asked = false, _closed = false;

  void ask() {
    if (_asked || _closed) return;
    _asked = true;
    web.window.requestAnimationFrame(_frame);
  }

  void _run(JSNumber _) {
    _asked = false;
    if (!_closed && _draw()) ask();
  }

  void dispose() => _closed = true;
}

/// Tells the size of [element] in CSS pixels now and whenever it changed.
/// Call the answer to stop.
void Function() watchSize(
  web.Element element,
  void Function(double width, double height) onSize,
) {
  void tell() {
    final web.DOMRect box = element.getBoundingClientRect();
    // A picture that is made smaller on the screen keeps its own size.
    final web.HTMLElement own = element as web.HTMLElement;
    onSize(
      own.offsetWidth > 0 ? own.offsetWidth.toDouble() : box.width,
      own.offsetHeight > 0 ? own.offsetHeight.toDouble() : box.height,
    );
  }

  final web.ResizeObserver observer = web.ResizeObserver(
    ((JSAny _, JSAny _) => tell()).toJS,
  )..observe(element);
  tell();
  return () => observer.disconnect();
}
