import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

typedef Gl = web.WebGL2RenderingContext;

/// A pair of shaders with the places of its uniforms, built when it is needed
/// or a little before.
final class Program {
  Program(this.gl, this._vertex, this._fragment, {this._defines = ''});

  /// Begins to build it. The browser builds several side by side when nothing
  /// is asked of them in between.
  void start() {
    if (_begun) return;
    _begun = true;
    // Asked for before the program is linked, or [ready] has to wait too.
    final bool tells = gl.getExtension('KHR_parallel_shader_compile') != null;
    for (final (int kind, String source) in <(int, String)>[
      (Gl.VERTEX_SHADER, _vertex),
      (Gl.FRAGMENT_SHADER, _fragment),
    ]) {
      final web.WebGLShader shader = gl.createShader(kind)!;
      gl
        ..shaderSource(
          shader,
          '#version 300 es\nprecision highp float;\nprecision highp int;\n'
          '$_defines\n$source',
        )
        ..compileShader(shader)
        ..attachShader(_program, shader);
      _shaders.add(shader);
    }
    gl.linkProgram(_program);
    if (!tells) _sent = gl.fenceSync(Gl.SYNC_GPU_COMMANDS_COMPLETE, 0);
  }

  /// COMPLETION_STATUS_KHR
  static const int _completion = 0x91B1;

  final Gl gl;
  final String _vertex;
  final String _fragment;
  final String _defines;
  late final web.WebGLProgram _program = gl.createProgram()!;
  final List<web.WebGLShader> _shaders = <web.WebGLShader>[];
  final Map<String, web.WebGLUniformLocation?> _places =
      <String, web.WebGLUniformLocation?>{};
  bool _begun = false;

  /// For a browser that does not tell when a program is built.
  web.WebGLSync? _sent;
  bool _checked = false;

  /// Whether [use] would not hold up the page. Asks for nothing that waits.
  bool get ready {
    if (_checked) return true;
    start();
    final web.WebGLSync? sent = _sent;
    if (sent != null) {
      final JSAny? state = gl.getSyncParameter(sent, Gl.SYNC_STATUS);
      return (state as JSNumber?)?.toDartInt != Gl.UNSIGNALED;
    }
    return (gl.getProgramParameter(
          _program,
          _completion,
        ) as JSBoolean?)?.toDart ??
        true;
  }

  void use() {
    if (!_checked) {
      start();
      _checked = true;
      final bool linked =
          (gl.getProgramParameter(
            _program,
            Gl.LINK_STATUS,
          ) as JSBoolean?)?.toDart ??
          false;
      if (!linked && !gl.isContextLost()) {
        throw StateError(
          <String?>[
            gl.getProgramInfoLog(_program),
            for (final web.WebGLShader shader in _shaders)
              gl.getShaderInfoLog(shader),
          ].nonNulls.join('\n'),
        );
      }
      for (final web.WebGLShader shader in _shaders) {
        gl.deleteShader(shader);
      }
      _shaders.clear();
    }
    gl.useProgram(_program);
  }

  web.WebGLUniformLocation? _at(String name) =>
      _places.putIfAbsent(name, () => gl.getUniformLocation(_program, name));

  void image(String name, int unit) => gl.uniform1i(_at(name), unit);
  void number(String name, double x) => gl.uniform1f(_at(name), x);
  void pair(String name, double x, double y) => gl.uniform2f(_at(name), x, y);
  void triple(String name, double x, double y, double z) =>
      gl.uniform3f(_at(name), x, y, z);
  void four(String name, double x, double y, double z, double w) =>
      gl.uniform4f(_at(name), x, y, z, w);
  void matrices(String name, Float32List values) =>
      gl.uniformMatrix4fv(_at(name), false, values.toJS);

  /// Red, green, blue and alpha of `0xAARRGGBB`.
  void colour(String name, int argb, [double alpha = 1]) => gl.uniform4f(
    _at(name),
    ((argb >> 16) & 0xFF) / 255,
    ((argb >> 8) & 0xFF) / 255,
    (argb & 0xFF) / 255,
    (argb >>> 24) / 255 * alpha,
  );
}

/// One vertex attribute.
final class Field {
  const Field(
    this.place,
    this.count,
    this.type,
    this.at, {
    this.unit = false,
    this.each = 0,
  });

  final int place;
  final int count;
  final int type;

  /// Byte in the vertex.
  final int at;

  /// Whole numbers stand for 0 to 1.
  final bool unit;

  /// 1 when every instance has its own.
  final int each;
}

extension Buffers on Gl {
  web.WebGLBuffer bufferOf(int target, Uint8List bytes, int usage) {
    final web.WebGLBuffer buffer = createBuffer()!;
    bindBuffer(target, buffer);
    bufferData(target, bytes.toJS, usage);
    return buffer;
  }

  /// Describes the bound array buffer to the bound vertex array.
  void fields(List<Field> fields, int stride) {
    for (final Field field in fields) {
      enableVertexAttribArray(field.place);
      vertexAttribPointer(
        field.place,
        field.count,
        field.type,
        field.unit,
        stride,
        field.at,
      );
      if (field.each > 0) vertexAttribDivisor(field.place, field.each);
    }
  }
}
