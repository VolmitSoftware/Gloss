/// Where a texture lies on its sheet.
library;

final class McUvRect {
  const McUvRect(this.u0, this.v0, this.u1, this.v1);

  final double u0;
  final double v0;
  final double u1;
  final double v1;

  /// From parts of the tile (0 to 1, v downwards like the picture).
  double u(double part) => u0 + (u1 - u0) * part;
  double v(double part) => v0 + (v1 - v0) * part;

  /// The magenta and black tile every sheet keeps in its corner.
  static const McUvRect missing = McUvRect(0, 0, 0, 0);
}

typedef McUvLookup = McUvRect? Function(String textureId);

/// The colour of a face by its `tintindex`, 0xAARRGGBB.
typedef McTintLookup = int Function(int? tintIndex);
