import 'font_widths.dart';

const String _colors = '0123456789abcdef';
final RegExp _tag = RegExp(r'<(?:/\p{L}|[\p{L}#!?])[^>]*>', unicode: true);
final RegExp _legacy = RegExp(
  r'(?:([&§])(?:x|X)(?:\1[0-9a-fA-F]){6}|[&§]#[0-9a-fA-F]{6}'
  r'|[&§][0-9a-fk-orA-FK-OR])',
);

/// How wide a text is, in pixels: `FontMetrics.java`. Tags and colour codes
/// take no room and a bold letter takes one pixel more. [own] has the advance
/// of the letters that glyphs bring.
int fontTextWidth(String text, {Map<int, int> own = const <int, int>{}}) {
  int width = 0;
  bool bold = false;
  int at = 0;
  while (at < text.length) {
    final Match? code =
        _tag.matchAsPrefix(text, at) ?? _legacy.matchAsPrefix(text, at);
    if (code != null) {
      final String written = code.group(0)!;
      bold = written.startsWith('<')
          ? _boldAfterTag(written, bold)
          : switch (written[1].toLowerCase()) {
              'l' => true,
              'r' || '#' || 'x' => false,
              final String it => !_colors.contains(it) && bold,
            };
      at = code.end;
      continue;
    }
    final int unit = text.codeUnitAt(at);
    final bool pair =
        unit & 0xFC00 == 0xD800 &&
        at + 1 < text.length &&
        text.codeUnitAt(at + 1) & 0xFC00 == 0xDC00;
    final int rune = pair
        ? 0x10000 + ((unit & 0x3FF) << 10) + (text.codeUnitAt(at + 1) & 0x3FF)
        : unit;
    width += (own[rune] ?? fontLetterAdvance(rune)) + (bold ? 1 : 0);
    at += pair ? 2 : 1;
  }
  return width;
}

bool _boldAfterTag(String tag, bool bold) =>
    switch (tag.substring(1, tag.length - 1).split(':').first.toLowerCase()) {
      'bold' || 'b' => true,
      '/bold' || '/b' || 'reset' || '/reset' => false,
      _ => bold,
    };
