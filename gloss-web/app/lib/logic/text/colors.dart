part of '../gloss_text.dart';

/// `ColorFormatter.translateColors` (VolmLib), the pipeline's colour stage.
///
/// First the `&` pass (`translateAlternateColorCodes('&', ...)`): `\&` keeps a
/// literal `&`, `&` plus a legacy code becomes `§` plus the lowercased code,
/// and the hex spellings `&#RRGGBB`, `&x&R&R&G&G&B&B` and `&xRRGGBB` become
/// `§x§r§r§g§g§b§b`. Then, for a result of 8 or more characters, the bracket
/// pass: `\[` keeps a literal `[`, and `[RRGGBB]` becomes the same hex form.
String glossTranslateColors(String input) {
  if (!input.contains('&') && !input.contains('[')) return input;
  final String translated = _translateAmpersandCodes(input);
  if (translated.length < 8 || !translated.contains('[')) return translated;
  final StringBuffer out = StringBuffer();
  int index = 0;
  while (index < translated.length) {
    final String char = translated[index];
    if (char == '\\' &&
        index + 1 < translated.length &&
        translated[index + 1] == '[') {
      out.write('[');
      index += 2;
      continue;
    }
    if (char == '[' &&
        index + 7 < translated.length &&
        translated[index + 7] == ']' &&
        _isBracketHex(translated, index + 1)) {
      out.write(_bungeeHex(translated.substring(index + 1, index + 7)));
      index += 8;
      continue;
    }
    out.write(char);
    index++;
  }
  return out.toString();
}

String _translateAmpersandCodes(String input) {
  if (!input.contains('&')) return input;
  final StringBuffer out = StringBuffer();
  final int length = input.length;
  int i = 0;
  while (i < length) {
    final String char = input[i];
    if (char == '\\' && i + 1 < length && input[i + 1] == '&') {
      out.write('&');
      i += 2;
      continue;
    }
    if (char == '&' && i + 1 < length) {
      final String next = input[i + 1];
      final String code = next.toLowerCase();
      if (mcLegacyColors.containsKey(code) ||
          _legacyDecorations.contains(code) ||
          code == 'r') {
        out.write('§$code');
        i += 2;
        continue;
      }
      if (next == '#' && i + 7 < length && _isBracketHex(input, i + 2)) {
        out.write(_bungeeHex(input.substring(i + 2, i + 8)));
        i += 8;
        continue;
      }
      if (code == 'x') {
        if (i + 13 < length && _isExpandedHex(input, i)) {
          final StringBuffer hex = StringBuffer();
          for (int pair = 0; pair < 6; pair++) {
            hex.write(input[i + 3 + pair * 2]);
          }
          out.write(_bungeeHex(hex.toString()));
          i += 14;
          continue;
        }
        if (i + 7 < length && _isBracketHex(input, i + 2)) {
          out.write(_bungeeHex(input.substring(i + 2, i + 8)));
          i += 8;
          continue;
        }
      }
    }
    out.write(char);
    i++;
  }
  return out.toString();
}

/// `ColorFormatter.isExpandedHex`: six `&<hex digit>` pairs after `&x`.
bool _isExpandedHex(String input, int offset) {
  for (int pair = 0; pair < 6; pair++) {
    final int marker = offset + 2 + pair * 2;
    if (marker + 1 >= input.length) return false;
    if (input[marker] != '&' || !_isHexDigit(input[marker + 1])) return false;
  }
  return true;
}

/// Plain visible characters of [text]: bracket hex, `&`/`§` codes and
/// Bungee hex sequences consumed, everything else verbatim.
String _plainLength(String text) {
  final StringBuffer out = StringBuffer();
  for (final GlossTextPiece piece in _renderColors(text, <String>[])) {
    switch (piece) {
      case GlossTextRun(:final McSpan span):
        out.write(span.text);
      case GlossPlaceholderChip(:final String token):
        out.write(token);
      case GlossMetricChip(:final String token):
        out.write(token);
    }
  }
  return out.toString();
}

// ---------------------------------------------------------------------------
// Stage 1 - |function| substitution (TextPipeline.applyFunctions)
// ---------------------------------------------------------------------------

String _applyFunctions(
  String input,
  GlossAnimationResolver animations,
  int nowMs,
  List<String> used,
  List<String> missing, {
  String Function(GlossAnimationDoc doc)? frameOf,
  PExprScope? conditionScope,
  bool viewerAware = true,
  List<String>? metrics,
}) {
  if (!input.contains('|')) return input;
  final StringBuffer out = StringBuffer();
  int cursor = 0;
  int open = input.indexOf('|');
  bool replaced = false;
  while (open >= 0) {
    final int close = input.indexOf('|', open + 1);
    if (close < 0) break;
    final String name = input.substring(open + 1, close);
    if (name.startsWith(glossMetricFunctionPrefix) &&
        name.length > glossMetricFunctionPrefix.length) {
      // A registered name plugin-side, so the scan consumes both pipes exactly
      // as the Java one does — but the value is a live sample the editor has
      // no way to read, so the token is written back verbatim and chipped by
      // the colour stage.
      final String key = name.substring(glossMetricFunctionPrefix.length);
      if (metrics != null && !metrics.contains(key)) metrics.add(key);
      out.write(input.substring(cursor, open));
      out.write(input.substring(open, close + 1));
      replaced = true;
      cursor = close + 1;
      open = input.indexOf('|', cursor);
      continue;
    }
    if (!name.startsWith(glossAnimationFunctionPrefix)) {
      // Not a name this build registers: literal, and the closing pipe is the
      // next candidate opener — exactly the Java scan's `open = close`.
      open = close;
      continue;
    }
    final String id = name.substring(glossAnimationFunctionPrefix.length);
    final GlossAnimationDoc? doc = animations.byId(id);
    if (doc == null) {
      // The plugin would have no function registered under this name either;
      // the text stays literal, but the dangling reference is worth a
      // warning, which is the one thing the editor adds on top of the scan.
      if (!missing.contains(name)) missing.add(name);
      open = close;
      continue;
    }
    if (!used.contains(id)) used.add(id);
    out.write(input.substring(cursor, open));
    out.write(
      doc.frames.isEmpty ||
              !glossShowMatches(
                doc.extras['show'],
                scope: conditionScope,
                nowMs: nowMs,
                viewerAware: viewerAware,
              )
          ? ''
          : frameOf != null
          ? frameOf(doc)
          : doc.frames[glossAnimationFrameIndexAt(doc, id, nowMs)],
    );
    replaced = true;
    cursor = close + 1;
    open = input.indexOf('|', cursor);
  }
  if (!replaced) return input;
  out.write(input.substring(cursor));
  return out.toString();
}

// ---------------------------------------------------------------------------
// Stages 2 + 4 - placeholder chips and colours
// ---------------------------------------------------------------------------

/// PAPI's own token shape: `%` + one or more non-`%` characters + `%`
/// (`PlaceholderAPI.PLACEHOLDER_PATTERN`).
final RegExp _placeholderPattern = RegExp('%([^%]+)%');

/// A surviving `|metric.<key>|` token — one the function stage kept because
/// the editor has no sample for it.
///
/// The scan is positional, so a token that arrived INSIDE an animation frame
/// is chipped here too even though the plugin would leave it as text (its
/// single pass never rescans what a function substituted). Both render the
/// same characters; only the chip styling differs, and
/// [GlossLineRender.metrics] still lists only the references the line itself
/// wrote.
final RegExp _metricPattern = RegExp(r'\|metric\.([^|]+)\|');

const Set<String> _legacyDecorations = <String>{'k', 'l', 'm', 'n', 'o'};

class _ColorState {
  _ColorState(this.defaultColor) : color = defaultColor;

  /// The surface's colour for uncoloured text, which `&r` returns to.
  final int defaultColor;
  int color;
  bool bold = false;
  bool italic = false;
  bool underlined = false;
  bool strikethrough = false;
  bool obfuscated = false;

  /// A colour code resets every decoration — vanilla legacy semantics, which
  /// is what a `TextDisplay` gives the translated string.
  void setColor(int rgb) {
    color = rgb;
    bold = false;
    italic = false;
    underlined = false;
    strikethrough = false;
    obfuscated = false;
  }

  void reset() => setColor(defaultColor);

  McSpan span(String text) => McSpan(
    text: text,
    rgb: color,
    bold: bold,
    italic: italic,
    underlined: underlined,
    strikethrough: strikethrough,
    obfuscated: obfuscated,
  );
}

bool _isHexDigit(String char) {
  final int code = char.codeUnitAt(0);
  return (code >= 0x30 && code <= 0x39) ||
      (code >= 0x61 && code <= 0x66) ||
      (code >= 0x41 && code <= 0x46);
}

/// True when `input[offset..offset+6)` is six hex digits —
/// `TextPipeline.isHex`.
bool _isBracketHex(String input, int offset) {
  if (offset + 6 > input.length) return false;
  for (int i = offset; i < offset + 6; i++) {
    if (!_isHexDigit(input[i])) return false;
  }
  return true;
}

/// The rich (MiniMessage) form of one component: style and open tags carry
/// across its newlines, as `TextUtils.parse` builds it and the client draws it.
List<GlossTextPiece> _renderRichText(
  String input,
  List<String> placeholders,
  int defaultColor,
) {
  final McTextResult parsed = parseMcDisplayText(
    input,
    defaultColor: defaultColor,
  );
  final List<GlossTextPiece> pieces = <GlossTextPiece>[];
  for (int line = 0; line < parsed.lines.length; line++) {
    if (line > 0) pieces.add(const GlossTextRun(McSpan(text: '\n')));
    for (final McSpan span in parsed.lines[line]) {
      int start = 0;
      int cursor = 0;
      while (cursor < span.text.length) {
        final Match? metric = span.text[cursor] == '|'
            ? _metricPattern.matchAsPrefix(span.text, cursor)
            : null;
        final Match? placeholder = span.text[cursor] == '%'
            ? _placeholderPattern.matchAsPrefix(span.text, cursor)
            : null;
        final Match? match = metric ?? placeholder;
        if (match == null) {
          cursor++;
          continue;
        }
        if (cursor > start) {
          pieces.add(
            GlossTextRun(span.withText(span.text.substring(start, cursor))),
          );
        }
        final String token = match.group(0)!;
        if (metric != null) {
          pieces.add(
            GlossMetricChip(
              key: match.group(1)!,
              token: token,
              style: span.withText(''),
            ),
          );
        } else {
          placeholders.add(token);
          pieces.add(
            GlossPlaceholderChip(token: token, style: span.withText('')),
          );
        }
        cursor = match.end;
        start = cursor;
      }
      if (start < span.text.length) {
        pieces.add(GlossTextRun(span.withText(span.text.substring(start))));
      }
    }
  }
  return pieces;
}

/// `TextUtils.renderLegacy`: [text] parsed as one component (MiniMessage and
/// `&` codes) and written back as section-sign codes. A code is written only
/// where the style changes, colour first, so the string reads the same to the
/// client's legacy state machine.
String glossRenderLegacy(String text) {
  final McTextResult parsed = parseMcDisplayText(text);
  final StringBuffer out = StringBuffer();
  McSpan? written;
  for (int line = 0; line < parsed.lines.length; line++) {
    if (line > 0) out.write('\n');
    for (final McSpan span in parsed.lines[line]) {
      final bool plain = span.color == mcDefaultTextColor && !span.isStyled;
      final bool same = written == null
          ? plain
          : written.withText('') == span.withText('');
      if (!same) out.write(plain ? '§r' : _legacyCodes(span));
      written = span;
      out.write(span.text);
    }
  }
  return out.toString();
}

String _legacyCodes(McSpan span) {
  final StringBuffer out = StringBuffer();
  String? code;
  for (final MapEntry<String, int> entry in mcLegacyColors.entries) {
    if (entry.value == span.color) {
      code = entry.key;
      break;
    }
  }
  out.write(
    code == null
        ? _bungeeHex(span.color.toRadixString(16).padLeft(6, '0'))
        : '§$code',
  );
  if (span.obfuscated) out.write('§k');
  if (span.bold) out.write('§l');
  if (span.strikethrough) out.write('§m');
  if (span.underlined) out.write('§n');
  if (span.italic) out.write('§o');
  return out.toString();
}

/// [painted] has the letters of [block] with more colours between them.
GlossLineRender renderGlossLiteralLine(
  GlossParticleTextRendered block, {
  String? painted,
}) => GlossLineRender(
  pieces: <GlossTextPiece>[
    for (final GlossTextPiece piece in _renderColors(
      painted ?? block.text,
      <String>[],
      references: false,
      alternateColors: false,
    ))
      piece,
  ],
  usedAnimations: const <String>[],
  missingAnimations: const <String>[],
  placeholders: const <String>[],
  metrics: const <String>[],
  expressions: const <String>[],
  expressionErrors: const <String>[],
  renderedText: block.text,
  particleSpans: block.spans,
);

List<McSpan> renderGlossLiteralSpans(String text, {McSpan? initial}) =>
    <McSpan>[
      for (final GlossTextPiece piece in _renderColors(
        text,
        <String>[],
        initial: initial,
        references: false,
      ))
        if (piece case GlossTextRun(:final McSpan span)) span,
    ];

List<GlossTextPiece> _renderColors(
  String input,
  List<String> placeholders, {
  McSpan? initial,
  int defaultColor = mcDefaultTextColor,
  bool references = true,
  bool alternateColors = true,
}) {
  final List<GlossTextPiece> pieces = <GlossTextPiece>[];
  final _ColorState state = _ColorState(defaultColor);
  if (initial != null) {
    state.color = initial.color;
    state.bold = initial.bold;
    state.italic = initial.italic;
    state.underlined = initial.underlined;
    state.strikethrough = initial.strikethrough;
    state.obfuscated = initial.obfuscated;
  }
  final StringBuffer run = StringBuffer();

  void flushRun() {
    if (run.isEmpty) return;
    pieces.add(GlossTextRun(state.span(run.toString())));
    run.clear();
  }

  int i = 0;
  while (i < input.length) {
    final String char = input[i];

    // `[RRGGBB]` — the guard set is exactly TextPipeline.translateBracketHex:
    // a `]` at open+7 and six hex digits between.
    if (alternateColors &&
        char == '[' &&
        i + 7 < input.length &&
        input[i + 7] == ']' &&
        _isBracketHex(input, i + 1)) {
      flushRun();
      state.setColor(int.parse(input.substring(i + 1, i + 7), radix: 16));
      i += 8;
      continue;
    }

    // Legacy codes. `&` is translated by the pipeline
    // (`ChatColor.translateAlternateColorCodes`), `§` is honoured by the
    // client directly; both land in the same state machine here.
    if (((alternateColors && char == '&') || char == '§') &&
        i + 1 < input.length) {
      final String code = input[i + 1].toLowerCase();
      final int? rgb = mcLegacyColors[code];
      if (rgb != null) {
        flushRun();
        state.setColor(rgb);
        i += 2;
        continue;
      }
      if (_legacyDecorations.contains(code)) {
        flushRun();
        switch (code) {
          case 'k':
            state.obfuscated = true;
          case 'l':
            state.bold = true;
          case 'm':
            state.strikethrough = true;
          case 'n':
            state.underlined = true;
          case 'o':
            state.italic = true;
        }
        i += 2;
        continue;
      }
      if (code == 'r') {
        flushRun();
        state.reset();
        i += 2;
        continue;
      }
      if (code == 'x') {
        // Bungee hex: `§x` followed by six `§<hex digit>` pairs.
        final String? hex = _readBungeeHex(input, i + 2);
        if (hex != null) {
          flushRun();
          state.setColor(int.parse(hex, radix: 16));
          i += 2 + 12;
          continue;
        }
      }
      // An unknown `&` code stays literal, exactly like the plugin's
      // translate step leaving `&z` alone; the client skips an unknown `§`
      // code with its character.
      if (char == '§') {
        flushRun();
        i += 2;
        continue;
      }
    }
    // The client drops a section sign that ends the text.
    if (char == '§' && i + 1 == input.length) {
      i++;
      continue;
    }

    // `|metric.<key>|` — the token the function stage wrote back.
    if (references && char == '|') {
      final Match? match = _metricPattern.matchAsPrefix(input, i);
      if (match != null) {
        flushRun();
        pieces.add(
          GlossMetricChip(
            key: match.group(1)!,
            token: match.group(0)!,
            style: state.span(''),
          ),
        );
        i = match.end;
        continue;
      }
    }

    // `%placeholder%`.
    if (references && char == '%') {
      final Match? match = _placeholderPattern.matchAsPrefix(input, i);
      if (match != null) {
        flushRun();
        final String token = match.group(0)!;
        placeholders.add(token);
        pieces.add(GlossPlaceholderChip(token: token, style: state.span('')));
        i = match.end;
        continue;
      }
    }

    run.write(char);
    i++;
  }
  flushRun();
  return pieces;
}

/// `ChatColor.of("#rrggbb").toString()` — `§x` then one `§` per hex digit.
String _bungeeHex(String hex) {
  final StringBuffer out = StringBuffer('§x');
  for (int i = 0; i < hex.length; i++) {
    out
      ..write('§')
      ..write(hex[i].toLowerCase());
  }
  return out.toString();
}

String? _readBungeeHex(String input, int start) {
  final StringBuffer hex = StringBuffer();
  int i = start;
  for (int pair = 0; pair < 6; pair++) {
    if (i + 1 >= input.length) return null;
    if (input[i] != '&' && input[i] != '§') return null;
    if (!_isHexDigit(input[i + 1])) return null;
    hex.write(input[i + 1]);
    i += 2;
  }
  return hex.toString();
}
