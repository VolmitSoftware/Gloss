import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../../logic/text/glyph_sheet.dart';
import '../../services/image_library.dart';
import 'hud_font.dart';

/// A cell of a picture of the workspace that stands in a text.
final class HudCell {
  const HudCell(
    this.address,
    this.source,
    this.left,
    this.width,
    this.height, {
    required this.down,
    required this.scale,
  });

  final String address;
  final img.Image source;

  /// In pixels of the picture.
  final int left, width, height;

  /// From the top of the line, in pixels of the game.
  final double down;
  final double scale;
}

/// The letters that the glyph documents of the workspace bring, as the client
/// reads them from the resource pack.
final class HudGlyphs {
  HudGlyphs(this.sheet, this._addressOf, {this.version})
    : _letters = <(String, int), (SheetGlyph, int)>{
        for (final SheetGlyph glyph in <SheetGlyph>[
          ...sheet.glyphs.values,
          ...sheet.overlays.values,
        ])
          for (final (int frame, int letter) in glyph.letters.indexed)
            ('${glyph.namespace}:${glyph.font}', letter): (glyph, frame),
      },
      _spaces = <int, int>{
        for (final MapEntry<int, int> space in sheet.spaces.entries)
          space.value: space.key,
      };

  factory HudGlyphs.from(GlyphSheet sheet, ImageLibrary? images) => HudGlyphs(
    sheet,
    (String path) => images?.byPath(path)?.dataUri,
    version: (images, images?.revision),
  );

  final GlyphSheet sheet;

  /// The data address of an image of the workspace.
  final String? Function(String path) _addressOf;

  /// The images it was made with.
  final Object? version;

  final Map<(String, int), (SheetGlyph, int)> _letters;
  final Map<int, int> _spaces;
  final Map<(String, int), HudGlyph> _read = <(String, int), HudGlyph>{};
  static final Map<String, img.Image?> _decoded = <String, img.Image?>{};

  /// Whether they still belong to [sheet] and [images].
  bool belongTo(GlyphSheet sheet, ImageLibrary? images) =>
      identical(this.sheet, sheet) && version == (images, images?.revision);

  /// Null for a letter that is not in the pack: the client looks for it in no
  /// other font.
  HudGlyph? of(String font, int rune) {
    final (String, int) key = (font, rune);
    if (_read[key] case final HudGlyph known) return known;
    if (_letters[key] case (final SheetGlyph glyph, final int frame)) {
      return _read[key] = _glyph(glyph, frame);
    }
    if (_spaces[rune] case final int px) {
      return _read[key] = HudGlyph(px.toDouble());
    }
    return null;
  }

  HudGlyph _glyph(SheetGlyph glyph, int frame) {
    final String? address = _addressOf(glyph.image);
    final img.Image? image = address == null ? null : pixelsOf(address);
    if (image == null) return HudGlyph(glyph.advance.toDouble());
    final int width = image.width ~/ glyph.letters.length;
    final int left = frame * width;
    final double scale = glyph.height / image.height;
    // `BitmapProvider.getActualGlyphWidth`: up to the last column with ink.
    int ink = width;
    while (ink > 0 && !_inked(image, left + ink - 1)) {
      ink--;
    }
    return HudGlyph(
      (.5 + ink * scale).floorToDouble() + 1,
      cell: HudCell(
        address!,
        image,
        left,
        width,
        image.height,
        down: 7.0 - glyph.ascent,
        scale: scale,
      ),
    );
  }

  static bool _inked(img.Image image, int x) {
    for (int y = 0; y < image.height; y++) {
      if (image.getPixel(x, y).a != 0) return true;
    }
    return false;
  }

  /// The pixels of a data address, null when it is no picture.
  static img.Image? pixelsOf(String address) =>
      _decoded.putIfAbsent(address, () {
        final Uint8List? bytes = decodeDataUriBytes(address);
        final img.Image? image = bytes == null ? null : img.decodePng(bytes);
        return image?.convert(numChannels: 4);
      });
}
