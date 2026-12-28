/// Colour values as Gloss documents store them: `#RRGGBB` or `#AARRGGBB`
/// text, which may also be an expression the picker cannot show. Pure Dart.
library;

/// One parsed colour. Alpha is 255 for a source that carried none.
class HuiColorParts {
  const HuiColorParts(this.a, this.r, this.g, this.b);

  final int a;
  final int r;
  final int g;
  final int b;

  /// CSS, with the alpha applied: the swatch has to show a transparent
  /// colour as transparent rather than as a washed-out solid.
  String get css => 'rgba($r, $g, $b, ${(a / 255).toStringAsFixed(3)})';
}

/// Parses `#RGB`, `#RRGGBB` and `#AARRGGBB`, with or without the leading hash.
/// Anything else is null: an expression, a placeholder, a half-typed value.
HuiColorParts? huiParseHexColor(String? raw) {
  if (raw == null) return null;
  final String text = raw.trim().replaceFirst('#', '');
  if (!RegExp(r'^[0-9A-Fa-f]+$').hasMatch(text)) return null;
  switch (text.length) {
    case 3:
      final int r = int.parse(text[0], radix: 16);
      final int g = int.parse(text[1], radix: 16);
      final int b = int.parse(text[2], radix: 16);
      return HuiColorParts(255, r * 17, g * 17, b * 17);
    case 6:
      return HuiColorParts(
        255,
        int.parse(text.substring(0, 2), radix: 16),
        int.parse(text.substring(2, 4), radix: 16),
        int.parse(text.substring(4, 6), radix: 16),
      );
    case 8:
      return HuiColorParts(
        int.parse(text.substring(0, 2), radix: 16),
        int.parse(text.substring(2, 4), radix: 16),
        int.parse(text.substring(4, 6), radix: 16),
        int.parse(text.substring(6, 8), radix: 16),
      );
    default:
      return null;
  }
}
