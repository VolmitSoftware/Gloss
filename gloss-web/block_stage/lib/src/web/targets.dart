import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'gl.dart';

/// What a picture is drawn into before it goes to the canvas: several samples
/// for each pixel, resolved at the end.
final class SampledTarget {
  SampledTarget(this._gl);

  final Gl _gl;
  web.WebGLFramebuffer? _frame;
  web.WebGLRenderbuffer? _colour;
  web.WebGLRenderbuffer? _depth;
  int _wide = 0;
  int _high = 0;
  int _samples = 0;

  int get samples => _samples;

  void begin(int wide, int high, int wanted) {
    _frame ??= _gl.createFramebuffer();
    _gl.bindFramebuffer(Gl.FRAMEBUFFER, _frame);
    if (wide != _wide || high != _high || wanted != _samples) {
      _samples = wanted;
      _wide = wide;
      _high = high;
      final int most =
          (_gl.getParameter(Gl.MAX_SAMPLES) as JSNumber?)?.toDartInt ?? 0;
      final int count = math.min(wanted, most);
      _gl
        ..deleteRenderbuffer(_colour)
        ..deleteRenderbuffer(_depth);
      _colour = _store(Gl.RGBA8, Gl.COLOR_ATTACHMENT0, count);
      _depth = _store(Gl.DEPTH_COMPONENT24, Gl.DEPTH_ATTACHMENT, count);
    }
    _gl.viewport(0, 0, wide, high);
  }

  web.WebGLRenderbuffer _store(int format, int slot, int samples) {
    final web.WebGLRenderbuffer store = _gl.createRenderbuffer()!;
    _gl
      ..bindRenderbuffer(Gl.RENDERBUFFER, store)
      ..renderbufferStorageMultisample(
        Gl.RENDERBUFFER,
        samples,
        format,
        _wide,
        _high,
      )
      ..framebufferRenderbuffer(Gl.FRAMEBUFFER, slot, Gl.RENDERBUFFER, store);
    return store;
  }

  /// Puts the picture on the canvas.
  void show() => _gl
    ..bindFramebuffer(Gl.READ_FRAMEBUFFER, _frame)
    ..bindFramebuffer(Gl.DRAW_FRAMEBUFFER, null)
    ..blitFramebuffer(
      0,
      0,
      _wide,
      _high,
      0,
      0,
      _wide,
      _high,
      Gl.COLOR_BUFFER_BIT,
      Gl.NEAREST,
    )
    ..invalidateFramebuffer(
      Gl.READ_FRAMEBUFFER,
      <JSNumber>[Gl.COLOR_ATTACHMENT0.toJS, Gl.DEPTH_ATTACHMENT.toJS].toJS,
    )
    ..bindFramebuffer(Gl.FRAMEBUFFER, null);

  /// The picture as pixels, from the bottom row up.
  Uint8List read(FlatTarget through) {
    through.begin(_wide, _high);
    _gl
      ..bindFramebuffer(Gl.READ_FRAMEBUFFER, _frame)
      ..bindFramebuffer(Gl.DRAW_FRAMEBUFFER, through.frame)
      ..blitFramebuffer(
        0,
        0,
        _wide,
        _high,
        0,
        0,
        _wide,
        _high,
        Gl.COLOR_BUFFER_BIT,
        Gl.NEAREST,
      )
      ..bindFramebuffer(Gl.FRAMEBUFFER, through.frame);
    final JSUint8Array pixels = JSUint8Array.withLength(_wide * _high * 4);
    _gl
      ..readPixels(0, 0, _wide, _high, Gl.RGBA, Gl.UNSIGNED_BYTE, pixels)
      ..bindFramebuffer(Gl.FRAMEBUFFER, null);
    return pixels.toDart;
  }

  void forget() {
    _frame = null;
    _colour = null;
    _depth = null;
    _wide = _high = _samples = 0;
  }

  void dispose() {
    _gl
      ..deleteRenderbuffer(_colour)
      ..deleteRenderbuffer(_depth)
      ..deleteFramebuffer(_frame);
    forget();
  }
}

/// A texture that can be drawn into and read in the next step.
final class FlatTarget {
  FlatTarget(this._gl);

  final Gl _gl;
  web.WebGLFramebuffer? frame;
  web.WebGLTexture? texture;
  int _wide = 0;
  int _high = 0;

  void begin(int wide, int high) {
    // The other units keep the light and the glint.
    _gl.activeTexture(Gl.TEXTURE0);
    if (frame == null) {
      frame = _gl.createFramebuffer();
      texture = _gl.createTexture();
      _gl
        ..bindTexture(Gl.TEXTURE_2D, texture)
        ..texParameteri(Gl.TEXTURE_2D, Gl.TEXTURE_MIN_FILTER, Gl.LINEAR)
        ..texParameteri(Gl.TEXTURE_2D, Gl.TEXTURE_WRAP_S, Gl.CLAMP_TO_EDGE)
        ..texParameteri(Gl.TEXTURE_2D, Gl.TEXTURE_WRAP_T, Gl.CLAMP_TO_EDGE);
    }
    _gl.bindFramebuffer(Gl.FRAMEBUFFER, frame);
    if (wide != _wide || high != _high) {
      _wide = wide;
      _high = high;
      _gl
        ..bindTexture(Gl.TEXTURE_2D, texture)
        ..texImage2D(
          Gl.TEXTURE_2D,
          0,
          Gl.RGBA8,
          wide.toJS,
          high.toJS,
          0.toJS,
          Gl.RGBA,
          Gl.UNSIGNED_BYTE,
          null,
        )
        ..framebufferTexture2D(
          Gl.FRAMEBUFFER,
          Gl.COLOR_ATTACHMENT0,
          Gl.TEXTURE_2D,
          texture,
          0,
        );
    }
    _gl.viewport(0, 0, wide, high);
  }

  void forget() {
    frame = null;
    texture = null;
    _wide = _high = 0;
  }

  void dispose() {
    _gl
      ..deleteTexture(texture)
      ..deleteFramebuffer(frame);
    forget();
  }
}
