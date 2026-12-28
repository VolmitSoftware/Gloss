import 'package:arcane_ui/arcane_ui.dart' show PageFile;

/// A picture as a normalized `image/png` data address.
typedef DecodedImageFile = ({String dataUri, int width, int height});

typedef DecodedImageBatch = ({
  String name,
  List<DecodedImageFile> frames,
  int totalFrames,
});

/// Row-major, one 0xAARRGGBB per pixel.
typedef DecodedPixels = ({int width, int height, List<int> argb});

/// Largest picture that is decoded. Images of Gloss are a few dozen pixels
/// across; anything larger is a mistake and would freeze the page.
const int maxDecodablePixels = 2048 * 2048;

/// Decodes whatever the browser can show.
abstract interface class HostImages {
  /// The frames of a picture, or null when it cannot be read or is too large.
  Future<DecodedImageBatch?> decode(PageFile file);

  Future<DecodedPixels?> pixels(String dataUri);
}

final class NoHostImages implements HostImages {
  const NoHostImages();

  @override
  Future<DecodedImageBatch?> decode(PageFile file) async => null;

  @override
  Future<DecodedPixels?> pixels(String dataUri) async => null;
}
