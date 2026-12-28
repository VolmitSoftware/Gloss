import 'dart:typed_data';

import '../image/tile_image.dart';
import 'textures.dart';

/// Width, height and pixels of a file.
typedef PixelLoader = Future<(int, int, Uint8List)> Function(String file);

/// Puts the textures the package draws with itself. [load] gets the names that
/// the extract tools write: `font.png`, `sky.png` and so on.
Future<void> putEffects(StageTextures textures, PixelLoader load) async {
  Future<void> still(
    String name, {
    int cell = 16,
    int levels = 4,
    bool repeats = false,
    bool smooth = false,
    bool letters = false,
  }) async {
    final (int width, int height, Uint8List rgba) = await load('$name.png');
    textures.put(
      name,
      letters
          ? TileImage.letters(width, height, rgba)
          : TileImage(
              width,
              height,
              rgba,
              cell: cell,
              levels: levels,
              repeats: repeats,
              smooth: smooth,
            ),
    );
  }

  Future<void> moving(
    String name,
    TileStrip Function(int width, int height, Uint8List rgba) strip,
  ) async {
    final (int width, int height, Uint8List rgba) = await load('$name.png');
    textures.putStrip(name, strip(width, height, rgba));
  }

  await Future.wait(<Future<void>>[
    still('font', letters: true),
    still('particles', cell: 8, levels: 3),
    still('sky', levels: 0),
    still('clouds', levels: 0),
    still('shadow', levels: 0, smooth: true),
    still('beam', repeats: true),
    still('glint', repeats: true, smooth: true),
    still('glint_armor', repeats: true, smooth: true),
    moving(
      'water',
      (int w, int h, Uint8List p) => TileStrip(w, h, p, ticks: 2),
    ),
    moving(
      'lava',
      (int w, int h, Uint8List p) => TileStrip.swinging(w, h, p, ticks: 2),
    ),
    moving(
      'fire',
      (int w, int h, Uint8List p) => TileStrip(w, h, p, frameHeight: 16),
    ),
  ]);
}
