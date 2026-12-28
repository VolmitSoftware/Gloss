import 'package:arcane_ui/arcane_ui.dart';

import '../logic/color_value.dart';
import '../logic/mc_text.dart' show mcNamedColors;

/// `#AARRGGBB` or `#RRGGBB` of a document. Null for anything else, such as an
/// expression.
Color? colorOf(String? written) => switch (huiParseHexColor(written)) {
  HuiColorParts(:final int a, :final int r, :final int g, :final int b) =>
    colorOfNumber(a << 24 | r << 16 | g << 8 | b),
  null => null,
};

/// `0xAARRGGBB`, as the game and its animations have a colour.
Color colorOfNumber(int argb) => Color(argb);

/// A colour that the game knows by name.
Color gameColor(String id) => Color(0xff000000 | mcNamedColors[id]!);
