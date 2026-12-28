import '../state/notifier.dart';
import 'brush.dart';
import 'world_pack.dart';

/// The world as one picture, for backdrops and for a browser without WebGL 2.
final String worldStillAsset = '$worldPackFolder/world_still.jpg';

/// How many painted pictures are kept.
const int huiSpriteCacheCapacity = 256;

/// Limits of one painted picture. A picture of 64 rows seen from close by
/// would ask for more than a browser can hold.
const int huiSpriteMaxEdgePx = 1024;
const int huiSpriteMaxPixels = 512 * 512;

/// Something that [Brush.image] can draw.
abstract interface class StagePicture {
  double get width;
  double get height;
}

/// The pictures of all stages. Nothing is loaded while a stage paints: a
/// picture that is not ready answers null, and [ready] asks for the frame that
/// shows it.
abstract interface class StagePictures {
  /// Tells when a picture that was asked for can be drawn.
  Listenable get ready;
  bool get waiting;

  /// A shipped file or a data address. Null while it loads and when it failed.
  StagePicture? of(String address);
  bool failed(String address);

  /// 0xAARRGGBB for every pixel, for text images. The server draws a block or a
  /// space, so only a pixel that is fully opaque is drawn. Kept under [key],
  /// which has to be another one for other pixels.
  StagePicture pixels(
    String key,
    int width,
    int height,
    int Function(int x, int y) argb,
  );

  /// Drawn once and kept under [key], up to [huiSpriteCacheCapacity] of them.
  StagePicture drawn(
    String key,
    double width,
    double height,
    void Function(Brush brush) paint,
  );
}

/// `TextImageMenuIcon.MISSING`: what the game shows for a picture it does not
/// have.
StagePicture missingPicture(StagePictures pictures) => pictures.pixels(
  'missing',
  _checkerCells,
  _checkerCells,
  (int x, int y) => (x < _checkerCells ~/ 2) == (y >= _checkerCells ~/ 2)
      ? 0xFFF800F8
      : 0xFF000000,
);

const int _checkerCells = 8;
