import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:arcane_ui/arcane_ui.dart' show PageFile;
import 'package:gloss_editor/host/host_images.dart';
import 'package:gloss_editor/services/gif_frame_codec.dart';
import 'package:web/web.dart' as web;

/// Reads pictures with the decoder of the browser and a canvas that is never
/// on the page. Data and blob addresses leave its pixels readable.
final class BrowserImages implements HostImages {
  const BrowserImages();

  @override
  Future<DecodedImageBatch?> decode(PageFile file) async {
    try {
      final Uint8List bytes = await file.read();
      final bool gif =
          file.mimeType?.toLowerCase() == 'image/gif' ||
          file.name.toLowerCase().endsWith('.gif');
      return gif ? _gif(file.name, bytes) : await _still(file, bytes);
    } on Object {
      return null;
    }
  }

  @override
  Future<DecodedPixels?> pixels(String dataUri) async {
    try {
      final web.CanvasRenderingContext2D? context = await _paint(dataUri);
      if (context == null) return null;
      final int width = context.canvas.width;
      final int height = context.canvas.height;
      final Uint8ClampedList rgba = context
          .getImageData(0, 0, width, height)
          .data
          .toDart;
      final List<int> argb = List<int>.filled(width * height, 0);
      for (int pixel = 0; pixel < argb.length; pixel++) {
        final int at = pixel * 4;
        argb[pixel] =
            (rgba[at + 3] << 24) |
            (rgba[at] << 16) |
            (rgba[at + 1] << 8) |
            rgba[at + 2];
      }
      return (width: width, height: height, argb: argb);
    } on Object {
      return null;
    }
  }

  static DecodedImageBatch? _gif(String name, Uint8List bytes) {
    final GifPngAnimation? decoded = decodeGifPngAnimation(bytes);
    if (decoded == null) return null;
    return (
      name: name,
      frames: <DecodedImageFile>[
        for (final GifPngFrame frame in decoded.frames)
          (
            dataUri: 'data:image/png;base64,${base64Encode(frame.bytes)}',
            width: frame.width,
            height: frame.height,
          ),
      ],
      totalFrames: decoded.totalFrames,
    );
  }

  static Future<DecodedImageBatch?> _still(
    PageFile file,
    Uint8List bytes,
  ) async {
    final String url = web.URL.createObjectURL(
      web.Blob(
        <JSUint8Array>[bytes.toJS].toJS,
        web.BlobPropertyBag(type: file.mimeType ?? ''),
      ),
    );
    try {
      final web.CanvasRenderingContext2D? context = await _paint(url);
      if (context == null) return null;
      return (
        name: file.name,
        frames: <DecodedImageFile>[
          (
            dataUri: context.canvas.toDataURL('image/png'),
            width: context.canvas.width,
            height: context.canvas.height,
          ),
        ],
        totalFrames: 1,
      );
    } finally {
      web.URL.revokeObjectURL(url);
    }
  }

  /// The picture on a canvas of its own size, or null when it is too large.
  static Future<web.CanvasRenderingContext2D?> _paint(String source) async {
    final web.HTMLImageElement image = await _load(source);
    final int width = image.naturalWidth;
    final int height = image.naturalHeight;
    if (width <= 0 || height <= 0 || width * height > maxDecodablePixels) {
      return null;
    }
    final web.HTMLCanvasElement canvas = web.HTMLCanvasElement()
      ..width = width
      ..height = height;
    final web.CanvasRenderingContext2D? context =
        canvas.getContext('2d') as web.CanvasRenderingContext2D?;
    context?.drawImage(image, 0, 0);
    return context;
  }

  static Future<web.HTMLImageElement> _load(String source) {
    final Completer<web.HTMLImageElement> loaded =
        Completer<web.HTMLImageElement>();
    final web.HTMLImageElement image = web.HTMLImageElement();
    image.onload = ((web.Event _) => loaded.complete(image)).toJS;
    image.onerror = ((JSAny? _) {
      loaded.completeError(StateError('Image could not be decoded.'));
    }).toJS;
    image.src = source;
    return loaded.future;
  }
}
