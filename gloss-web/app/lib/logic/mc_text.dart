/// Minecraft text parsing for the previews.
///
/// Mirrors the plugin pipeline in `util/common/TextUtils.java`: legacy `&` and
/// `§` codes — including the `&x&r&r&g&g&b&b` hex form — are converted to valid
/// MiniMessage tags before parsing. A colour code becomes `<reset>` plus the
/// colour, exactly as `TextUtils.translateLegacy` writes it, so a colour clears
/// bold, italic, underline, strikethrough and obfuscation like the client's
/// own `§` handling; a format code adds to the current style.
///
/// This is only `TextUtils.parse`. A menu text icon reaches it through
/// `TextPipeline.menuText` first (functions, expressions, emoji, then the
/// colour stage): see `glossRenderMenuText` in `logic/gloss_text.dart`, which
/// is what [McTextCache] applies before parsing.
///
/// Two line shapes, matching what the plugin sends:
///
/// - [parseMcText]: one entity per line. `TextMenuIcon` splits on `\n` and
///   spawns one display per line, so each line starts from the default style.
///   Splitting follows Java's `String.split` semantics, which drop trailing
///   empty parts: `"a\n"` is one line, `"\n"` is zero lines, `""` is one line.
/// - [parseMcDisplayText]: one text display. The whole string is one
///   component, so style carries across newlines and only `&r` or a colour
///   code changes it, the way the client draws it.
library;

import 'dart:math' as math;

import '../l10n/hui_localizations.dart';
import 'gloss_particle_text.dart';
import 'text/font_widths.dart';

part 'text/minimessage.dart';

/// Colour applied to text with no colour tag in scope.
const int mcDefaultTextColor = 0xFFFFFF;

/// The server list draws a MOTD in grey (`ServerSelectionList`, -8355712).
const int mcMotdTextColor = 0x808080;

/// A container window draws its title in dark grey with no shadow
/// (`AbstractContainerScreen`, -12566464).
const int mcContainerTitleColor = 0x404040;

/// The 16 vanilla named colours, keyed by their MiniMessage tag name.
const Map<String, int> mcNamedColors = <String, int>{
  'black': 0x000000,
  'dark_blue': 0x0000AA,
  'dark_green': 0x00AA00,
  'dark_aqua': 0x00AAAA,
  'dark_red': 0xAA0000,
  'dark_purple': 0xAA00AA,
  'gold': 0xFFAA00,
  'gray': 0xAAAAAA,
  'dark_gray': 0x555555,
  'blue': 0x5555FF,
  'green': 0x55FF55,
  'aqua': 0x55FFFF,
  'red': 0xFF5555,
  'light_purple': 0xFF55FF,
  'yellow': 0xFFFF55,
  'white': 0xFFFFFF,
};

/// The 16 legacy colour codes (`&0`-`&f`) to their RGB.
///
/// Derived from the same tag table the parser uses, so the legacy codes and
/// the named colours can never drift apart: every entry is
/// `mcNamedColors[_legacyCodeTags[code]]`. The decoration codes (`k`-`o`) and
/// `r` name no colour and drop out.
final Map<String, int> mcLegacyColors = Map<String, int>.unmodifiable(
  <String, int>{
    for (final MapEntry<String, String> entry in _legacyCodeTags.entries)
      if (mcNamedColors[entry.value] case final int rgb) entry.key: rgb,
  },
);

/// A packed colour as a CSS hex string. Alpha is ignored: Minecraft text is
/// opaque, so `0xAARRGGBB` and `0xRRGGBB` both render the same six digits.
String mcColorCss(int rgb) =>
    '#${(rgb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// Resolves a MiniMessage colour name, honouring the `grey` spellings.
int? mcNamedColor(String name) {
  final String key = name.toLowerCase();
  final int? direct = mcNamedColors[key];
  if (direct != null) {
    return direct;
  }
  if (key == 'grey') {
    return mcNamedColors['gray'];
  }
  if (key == 'dark_grey') {
    return mcNamedColors['dark_gray'];
  }
  return null;
}

/// A run of characters that share one resolved style.
class McSpan {
  const McSpan({
    required this.text,
    this.rgb,
    this.bold = false,
    this.italic = false,
    this.underlined = false,
    this.strikethrough = false,
    this.obfuscated = false,
    this.font,
  });

  final String text;

  /// Always populated by [parseMcText]; unstyled text carries
  /// [mcDefaultTextColor]. Nullable so callers may build partial spans.
  final int? rgb;

  final bool bold;
  final bool italic;
  final bool underlined;
  final bool strikethrough;
  final bool obfuscated;

  /// The font of a resource pack, `namespace:name`. Null for the letters of the
  /// game.
  final String? font;

  /// Colour with the default already applied.
  int get color => rgb ?? mcDefaultTextColor;

  /// True when any decoration is set.
  bool get isStyled =>
      bold || italic || underlined || strikethrough || obfuscated;

  McSpan withText(String value, {String? font}) => McSpan(
    text: value,
    rgb: rgb,
    bold: bold,
    italic: italic,
    underlined: underlined,
    strikethrough: strikethrough,
    obfuscated: obfuscated,
    font: font ?? this.font,
  );

  @override
  bool operator ==(Object other) =>
      other is McSpan &&
      other.text == text &&
      other.rgb == rgb &&
      other.bold == bold &&
      other.italic == italic &&
      other.underlined == underlined &&
      other.strikethrough == strikethrough &&
      other.obfuscated == obfuscated &&
      other.font == font;

  @override
  int get hashCode => Object.hash(
    text,
    rgb,
    bold,
    italic,
    underlined,
    strikethrough,
    obfuscated,
    font,
  );

  @override
  String toString() {
    final StringBuffer flags = StringBuffer();
    if (bold) flags.write(' bold');
    if (italic) flags.write(' italic');
    if (underlined) flags.write(' underlined');
    if (strikethrough) flags.write(' strikethrough');
    if (obfuscated) flags.write(' obfuscated');
    if (font != null) flags.write(' $font');
    final String hex = color.toRadixString(16).padLeft(6, '0').toUpperCase();
    return 'McSpan("$text", #$hex$flags)';
  }
}

/// One parsed text icon: the styled lines plus authoring warnings.
class McTextResult {
  const McTextResult({
    required this.lines,
    required this.warnings,
    this.renderedText = '',
    this.particleSpans = const <GlossParticleTextSpan>[],
  });

  /// One entry per rendered `TextDisplay` line. May be empty (see the library
  /// doc for the Java split semantics).
  final List<List<McSpan>> lines;

  /// Deduplicated, human-readable authoring warnings.
  final List<String> warnings;

  final String renderedText;
  final List<GlossParticleTextSpan> particleSpans;

  int get lineCount => lines.length;

  bool get hasWarnings => warnings.isNotEmpty;

  List<String> get plainLines => lines
      .map((List<McSpan> line) => line.map((McSpan span) => span.text).join())
      .toList(growable: false);

  String get plainText => plainLines.join('\n');

  McTextResult withParticleSpans(
    String source,
    List<GlossParticleTextSpan> spans,
  ) => McTextResult(
    lines: lines,
    warnings: warnings,
    renderedText: source,
    particleSpans: List<GlossParticleTextSpan>.unmodifiable(spans),
  );

  /// Widest line in plain characters.
  int get maxLineLength {
    int widest = 0;
    for (final String line in plainLines) {
      if (line.length > widest) {
        widest = line.length;
      }
    }
    return widest;
  }

  /// Widest line in font pixels, measured like `HologramBoxLayout.measure`:
  /// each glyph's advance, one more per bold glyph, one pixel for the display
  /// background.
  int get maxLinePixels {
    int widest = 0;
    for (final List<McSpan> line in lines) {
      widest = math.max(widest, mcLinePixels(line));
    }
    return widest;
  }
}

/// One line's width in font pixels, measured like `HologramBoxLayout.measure`:
/// each glyph's advance, one more per bold glyph, one pixel for the display
/// background.
int mcLinePixels(Iterable<McSpan> line) {
  int width = 1;
  for (final McSpan span in line) {
    for (final int unit in span.text.codeUnits) {
      width += mapLetterAdvance(unit, bold: span.bold);
    }
  }
  return width;
}

/// Parses a text icon string into styled lines, one entity per line.
McTextResult parseMcText(String raw, {int defaultColor = mcDefaultTextColor}) {
  // A set literal is a LinkedHashSet, so warning order stays stable.
  final Set<String> warnings = <String>{};
  final List<List<McSpan>> lines = <List<McSpan>>[];
  for (final String line in _splitLines(raw)) {
    final String miniMessage = _legacyToMiniMessage(line);
    final List<_Node> nodes = _classify(_tokenize(miniMessage), warnings);
    lines.add(_render(nodes, warnings, defaultColor));
  }
  return McTextResult(
    lines: List<List<McSpan>>.unmodifiable(lines),
    warnings: List<String>.unmodifiable(warnings),
    renderedText: raw,
  );
}

/// Parses the text of one display: one component whose style runs on across
/// newlines. Every `\n` starts a line, trailing ones included, as the client
/// breaks a text display. [defaultColor] is the surface's own colour for
/// uncoloured text and after a reset.
McTextResult parseMcDisplayText(
  String raw, {
  int defaultColor = mcDefaultTextColor,
}) {
  final Set<String> warnings = <String>{};
  final List<_Node> nodes = _classify(
    _tokenize(_legacyToMiniMessage(raw)),
    warnings,
  );
  return McTextResult(
    lines: mcSplitSpanLines(_render(nodes, warnings, defaultColor)),
    warnings: List<String>.unmodifiable(warnings),
    renderedText: raw,
  );
}

/// Breaks styled runs at each `\n`; every piece keeps its run's style.
List<List<McSpan>> mcSplitSpanLines(List<McSpan> spans) {
  final List<List<McSpan>> lines = <List<McSpan>>[<McSpan>[]];
  for (final McSpan span in spans) {
    final List<String> parts = span.text.split('\n');
    for (int index = 0; index < parts.length; index++) {
      if (index > 0) lines.add(<McSpan>[]);
      if (parts[index].isNotEmpty) lines.last.add(span.withText(parts[index]));
    }
  }
  return List<List<McSpan>>.unmodifiable(<List<McSpan>>[
    for (final List<McSpan> line in lines) List<McSpan>.unmodifiable(line),
  ]);
}

// ---------------------------------------------------------------------------
// Stage 1 - line splitting and legacy code translation
// ---------------------------------------------------------------------------

/// Java `String.split("\n")`: no match returns the whole input, a match drops
/// trailing empty parts.
List<String> _splitLines(String raw) {
  if (!raw.contains('\n')) {
    return <String>[raw];
  }
  final List<String> parts = raw.split('\n');
  int end = parts.length;
  while (end > 0 && parts[end - 1].isEmpty) {
    end--;
  }
  return parts.sublist(0, end);
}

const Map<String, String> _legacyCodeTags = <String, String>{
  '0': 'black',
  '1': 'dark_blue',
  '2': 'dark_green',
  '3': 'dark_aqua',
  '4': 'dark_red',
  '5': 'dark_purple',
  '6': 'gold',
  '7': 'gray',
  '8': 'dark_gray',
  '9': 'blue',
  'a': 'green',
  'b': 'aqua',
  'c': 'red',
  'd': 'light_purple',
  'e': 'yellow',
  'f': 'white',
  'k': 'obfuscated',
  'l': 'bold',
  'm': 'strikethrough',
  'n': 'underlined',
  'o': 'italic',
  'r': 'reset',
};

String _legacyToMiniMessage(String line) {
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < line.length; i++) {
    // The hex form is checked first, exactly as `TextUtils.translateLegacy`
    // does: `&x&f&f&0&0&0&0` is one 14-character token, not `&x` followed by
    // six colour codes.
    final String? hex = _legacyHex(line, i);
    if (hex != null) {
      out.write(hex);
      i += 13;
      continue;
    }
    final String prefix = line[i];
    if ((prefix == '&' || prefix == '§') && i + 1 < line.length) {
      final String? tag = _legacyCodeTags[line[i + 1].toLowerCase()];
      if (tag != null) {
        out.write(_isLegacyFormat(tag) ? '<$tag>' : '<reset><$tag>');
        i++;
        continue;
      }
    }
    // The client skips a section sign and the character after it when that
    // is no code, and drops one that ends the text.
    if (prefix == '§') {
      i++;
      continue;
    }
    out.write(line[i]);
  }
  return out.toString();
}

/// `TextUtils.legacyHex`: an `&`/`§` marker, `x`, then six `&<hex digit>` pairs
/// become `<reset><#rrggbb>`. One character short of the full token and it stays
/// literal — the Java guard is `offset + 13 >= text.length()`.
String? _legacyHex(String text, int offset) {
  if (offset + 13 >= text.length) return null;
  final String marker = text[offset];
  if (marker != '&' && marker != '§') return null;
  if (text[offset + 1].toLowerCase() != 'x') return null;
  final StringBuffer hex = StringBuffer('<reset><#');
  for (int index = offset + 2; index < offset + 14; index += 2) {
    final String lead = text[index];
    final String digit = text[index + 1];
    if ((lead != '&' && lead != '§') || !_isHexDigit(digit)) return null;
    hex.write(digit);
  }
  return (hex..write('>')).toString();
}

/// The format codes add to the style; every other code (a colour, or `r`)
/// starts from a reset.
bool _isLegacyFormat(String tag) =>
    tag == 'obfuscated' ||
    tag == 'bold' ||
    tag == 'strikethrough' ||
    tag == 'underlined' ||
    tag == 'italic' ||
    tag == 'reset';

/// `Character.digit(c, 16) >= 0`.
bool _isHexDigit(String char) {
  final int code = char.codeUnitAt(0);
  return (code >= 0x30 && code <= 0x39) ||
      (code >= 0x61 && code <= 0x66) ||
      (code >= 0x41 && code <= 0x46);
}
