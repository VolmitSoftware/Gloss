import '../../logic/gloss_text.dart';
import '../../logic/mc_text.dart';

/// Letters that look the same.
final class HudRun {
  const HudRun(
    this.text, {
    this.color = mcDefaultTextColor,
    this.bold = false,
    this.italic = false,
    this.underlined = false,
    this.struck = false,
    this.scrambles = false,
    this.marked = false,
    this.font,
    this.tag,
  });

  HudRun.span(McSpan span)
    : this(
        span.text,
        color: span.color,
        bold: span.bold,
        italic: span.italic,
        underlined: span.underlined,
        struck: span.strikethrough,
        scrambles: span.obfuscated,
        font: span.font,
      );

  final String text;

  /// `0xRRGGBB`.
  final int color;
  final bool bold, italic, underlined, struck, scrambles;

  /// What only the server knows stands there with its token.
  final bool marked;

  /// A font of the resource pack, null for the one of the game.
  final String? font;

  /// What answers the pointer on these letters: a link, an item, a name.
  final Object? tag;

  HudRun withText(String text) => _copy(text, tag);
  HudRun tagged(Object? tag) => _copy(text, tag);

  HudRun _copy(String text, Object? tag) => HudRun(
    text,
    color: color,
    bold: bold,
    italic: italic,
    underlined: underlined,
    struck: struck,
    scrambles: scrambles,
    marked: marked,
    font: font,
    tag: tag,
  );

  bool _looksLike(HudRun other) =>
      other.color == color &&
      other.bold == bold &&
      other.italic == italic &&
      other.underlined == underlined &&
      other.struck == struck &&
      other.scrambles == scrambles &&
      other.marked == marked &&
      other.font == font &&
      other.tag == tag;

  @override
  bool operator ==(Object other) =>
      other is HudRun && other.text == text && _looksLike(other);

  @override
  int get hashCode => Object.hash(text, color, bold, italic, underlined);
}

/// One line of the game's text.
final class HudLine {
  const HudLine(this.runs);

  HudLine.plain(String text, {int color = mcDefaultTextColor})
    : this(<HudRun>[HudRun(text, color: color)]);

  HudLine.spans(List<McSpan> spans)
    : this(<HudRun>[for (final McSpan span in spans) HudRun.span(span)]);

  HudLine.of(GlossLineRender line)
    : this(<HudRun>[
        for (final GlossTextPiece piece in line.pieces)
          switch (piece) {
            GlossTextRun(:final McSpan span) => HudRun.span(span),
            GlossPlaceholderChip(:final String token) => HudRun(
              token,
              color: _markColor,
              marked: true,
            ),
            GlossMetricChip(:final String token) => HudRun(
              token,
              color: _markColor,
              marked: true,
            ),
          },
      ]);

  static const HudLine empty = HudLine(<HudRun>[]);
  static const int _markColor = 0xE4D6FF;

  final List<HudRun> runs;

  String get plain => <String>[for (final HudRun run in runs) run.text].join();

  /// The game sends nothing for a text without letters.
  bool get isEmpty => runs.every((HudRun run) => run.text.isEmpty);

  bool get scrambles => runs.any((HudRun run) => run.scrambles);

  HudLine tagged(Object? tag) =>
      HudLine(<HudRun>[for (final HudRun run in runs) run.tagged(tag)]);

  HudLine followedBy(HudLine other) =>
      HudLine(<HudRun>[...runs, ...other.runs]);

  /// The lines of a text whose style goes on from one to the next.
  List<HudLine> get split {
    final List<HudLine> lines = <HudLine>[];
    List<HudRun> line = <HudRun>[];
    for (final HudRun run in runs) {
      final List<String> parts = run.text.split('\n');
      for (int i = 0; i < parts.length; i++) {
        if (i > 0) {
          lines.add(HudLine(line));
          line = <HudRun>[];
        }
        if (parts[i].isNotEmpty) line.add(run.withText(parts[i]));
      }
    }
    return lines..add(HudLine(line));
  }

  @override
  bool operator ==(Object other) =>
      other is HudLine &&
      other.runs.length == runs.length &&
      Iterable<int>.generate(runs.length)
          .every((int i) => other.runs[i] == runs[i]);

  @override
  int get hashCode => Object.hashAll(runs);

  @override
  String toString() => plain;
}
