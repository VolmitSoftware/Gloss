import 'dart:convert';
import 'dart:typed_data';

import 'package:arcane_ui/arcane_ui.dart' show PageFile;
import 'package:gloss_editor/host/host_images.dart';

/// A picture of one pixel.
final Uint8List onePixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4z8DwHwAFAAH/iZk9HQAAAABJRU5ErkJggg==',
);

/// Reads PNG files as a browser does, all of them as [onePixel]. A file with
/// other bytes cannot be read.
final class PngImages implements HostImages {
  const PngImages();

  @override
  Future<DecodedImageBatch?> decode(PageFile file) async {
    final Uint8List bytes = await file.read();
    if (bytes.length < 2 || bytes[1] != 0x50) return null;
    return (
      name: file.name,
      frames: <DecodedImageFile>[
        (
          dataUri: 'data:image/png;base64,${base64Encode(onePixel)}',
          width: 1,
          height: 1,
        ),
      ],
      totalFrames: 1,
    );
  }

  @override
  Future<DecodedPixels?> pixels(String dataUri) async =>
      (width: 1, height: 1, argb: const <int>[0xFFFFFFFF]);
}
