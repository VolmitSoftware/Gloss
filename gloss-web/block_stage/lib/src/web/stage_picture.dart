import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// A picture of a stage as a file.
final class StagePicture {
  const StagePicture(this.png, this.width, this.height, this.missing);

  final Uint8List png;
  final int width;
  final int height;

  /// Textures that did not come in time. What wears them is not in the picture.
  final Set<String> missing;
}

/// Packs pixels as the graphics card gives them: from the bottom row up, with
/// colours already multiplied by their opacity.
Future<Uint8List> packPng(Uint8List pixels, int width, int height) async {
  final Uint8ClampedList turned = Uint8ClampedList(pixels.length);
  final int row = width * 4;
  for (int y = 0; y < height; y++) {
    final int from = (height - 1 - y) * row;
    turned.setRange(y * row, (y + 1) * row, pixels, from);
  }
  for (int at = 0; at < turned.length; at += 4) {
    final int alpha = turned[at + 3];
    if (alpha == 0 || alpha == 255) continue;
    for (int c = at; c < at + 3; c++) {
      turned[c] = (turned[c] * 255 / alpha).round();
    }
  }
  final web.HTMLCanvasElement canvas = web.HTMLCanvasElement()
    ..width = width
    ..height = height;
  (canvas.getContext('2d')! as web.CanvasRenderingContext2D).putImageData(
    web.ImageData(turned.toJS, width),
    0,
    0,
  );
  final Completer<web.Blob?> packed = Completer<web.Blob?>();
  void take(web.Blob? file) => packed.complete(file);
  canvas.toBlob(take.toJS, 'image/png');
  final web.Blob? file = await packed.future;
  if (file == null) throw StateError('The browser made no picture');
  return (await file.arrayBuffer().toDart).toDart.asUint8List();
}
