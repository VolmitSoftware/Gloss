import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../mesh/mesh.dart';
import 'gl.dart';

/// Vertices on the graphics card.
final class CardMesh {
  CardMesh(this.array, this.buffer, this.quads, this.made);

  final web.WebGLVertexArrayObject array;
  final web.WebGLBuffer buffer;
  final int quads;

  /// The meshes in it, in their order.
  final List<Mesh> made;
  int used = 0;
}

/// Keeps every mesh on the graphics card for as long as it is drawn.
final class CardMeshes {
  CardMeshes(this._gl);

  final Gl _gl;
  Map<Mesh, List<CardMesh>> _known = Map<Mesh, List<CardMesh>>.identity();
  web.WebGLBuffer? _corners;
  int _room = 0;
  int _picture = 0;

  static const int _patience = 300;

  static const List<Field> _fields = <Field>[
    Field(0, 3, Gl.FLOAT, 0),
    Field(1, 2, Gl.FLOAT, 12),
    Field(2, 4, Gl.UNSIGNED_SHORT, 20, unit: true),
    Field(3, 3, Gl.BYTE, 28, unit: true),
    Field(4, 1, Gl.UNSIGNED_BYTE, 31, unit: true),
    Field(5, 4, Gl.UNSIGNED_BYTE, 32, unit: true),
    Field(6, 4, Gl.UNSIGNED_BYTE, 36),
  ];

  void draw(List<Mesh> meshes) {
    final CardMesh card = _cardOf(meshes);
    card.used = _picture;
    if (card.quads == 0) return;
    _gl
      ..bindVertexArray(card.array)
      ..drawElements(Gl.TRIANGLES, card.quads * 6, Gl.UNSIGNED_INT, 0);
  }

  CardMesh _cardOf(List<Mesh> meshes) {
    final List<CardMesh> cards = _known[meshes.first] ??= <CardMesh>[];
    for (final CardMesh card in cards) {
      if (_same(card.made, meshes)) return card;
    }
    final CardMesh card = _upload(meshes);
    cards.add(card);
    return card;
  }

  static bool _same(List<Mesh> a, List<Mesh> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  CardMesh _upload(List<Mesh> meshes) {
    final Uint8List bytes = meshes.length == 1
        ? meshes.first.vertices
        : _joined(meshes);
    final int quads = bytes.length ~/ (Mesh.stride * 4);
    final web.WebGLVertexArrayObject array = _gl.createVertexArray()!;
    _gl.bindVertexArray(array);
    final web.WebGLBuffer buffer = _gl.bufferOf(
      Gl.ARRAY_BUFFER,
      bytes,
      Gl.STATIC_DRAW,
    );
    _gl.fields(_fields, Mesh.stride);
    _bindCorners(quads);
    return CardMesh(array, buffer, quads, meshes);
  }

  /// Every corner learns which mesh it belongs to.
  static Uint8List _joined(List<Mesh> meshes) {
    final Uint8List out = Uint8List(
      meshes.fold(0, (int sum, Mesh mesh) => sum + mesh.vertices.length),
    );
    int at = 0;
    for (int part = 0; part < meshes.length; part++) {
      final Uint8List one = meshes[part].vertices;
      out.setAll(at, one);
      final int end = at + one.length;
      for (int i = at + Mesh.stride - 1; i < end; i += Mesh.stride) {
        out[i] = part;
      }
      at = end;
    }
    return out;
  }

  void _bindCorners(int quads) {
    _corners ??= _gl.createBuffer();
    _gl.bindBuffer(Gl.ELEMENT_ARRAY_BUFFER, _corners);
    if (quads <= _room) return;
    _room = math.max(quads, math.max(1024, _room * 2));
    final Uint32List corners = Uint32List(_room * 6);
    for (int i = 0; i < _room; i++) {
      final int at = i * 6, first = i * 4;
      corners[at] = first;
      corners[at + 1] = first + 1;
      corners[at + 2] = first + 2;
      corners[at + 3] = first;
      corners[at + 4] = first + 2;
      corners[at + 5] = first + 3;
    }
    _gl.bufferData(Gl.ELEMENT_ARRAY_BUFFER, corners.toJS, Gl.STATIC_DRAW);
  }

  /// Lets go of what was not drawn for a while.
  void tidy() {
    if (++_picture % _patience != 0) return;
    _known.removeWhere((Mesh first, List<CardMesh> cards) {
      cards.removeWhere((CardMesh card) {
        if (_picture - card.used < _patience) return false;
        _delete(card);
        return true;
      });
      return cards.isEmpty;
    });
  }

  void _delete(CardMesh card) => _gl
    ..deleteVertexArray(card.array)
    ..deleteBuffer(card.buffer);

  void forget() {
    _known = Map<Mesh, List<CardMesh>>.identity();
    _corners = null;
    _room = 0;
  }

  void dispose() {
    for (final CardMesh card in _known.values.expand(
      (List<CardMesh> cards) => cards,
    )) {
      _delete(card);
    }
    _gl.deleteBuffer(_corners);
    forget();
  }
}
