import 'package:arcane_ui/arcane_ui.dart' show PageFile;
import 'package:gloss_editor/host/host_images.dart';
import 'package:image/image.dart' as img;

/// Reads PNG files, as the browser does.
final class ReadImages implements HostImages {
  const ReadImages();

  @override
  Future<DecodedImageBatch?> decode(PageFile file) async => null;

  @override
  Future<DecodedPixels?> pixels(String dataUri) async {
    final img.Image picture = img.decodePng(
      Uri.parse(dataUri).data!.contentAsBytes(),
    )!;
    return (
      width: picture.width,
      height: picture.height,
      argb: <int>[
        for (final img.Pixel pixel in picture)
          0xFF << 24 |
              pixel.r.toInt() << 16 |
              pixel.g.toInt() << 8 |
              pixel.b.toInt(),
      ],
    );
  }
}
