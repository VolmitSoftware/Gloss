import 'package:arcane_ui/arcane_ui.dart';

import '../l10n/hui_localizations.dart';
import '../logic/gloss_text.dart';
import '../logic/mc_text.dart';
import '../session/editor_scope.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import 'text_painter.dart';

/// Lines of text as the game draws them.
///
/// [pixel] is one pixel of the game's font in CSS pixels: 2 in a game screen
/// of the usual size. What the server puts in for a placeholder is not known
/// here, so the placeholder stands there as a mark.
class McTextView extends StatelessWidget {
  const McTextView(
    this.lines, {
    this.pixel = 2,
    this.lineHeight = 9,
    this.shadow = true,
    this.align = TextAlign.start,
    this.wraps = false,
    super.key,
  });

  /// For text that did not go through the text pipeline of Gloss.
  McTextView.spans(
    List<List<McSpan>> lines, {
    double pixel = 2,
    double lineHeight = 9,
    bool shadow = true,
    TextAlign align = TextAlign.start,
    bool wraps = false,
    Key? key,
  }) : this(
         <GlossLineRender>[
           for (final List<McSpan> line in lines) plainLine(line),
         ],
         pixel: pixel,
         lineHeight: lineHeight,
         shadow: shadow,
         align: align,
         wraps: wraps,
         key: key,
       );

  final List<GlossLineRender> lines;
  final double pixel;

  /// From one line to the next, in pixels of the font. The game has 9 in chat
  /// and on the sidebar, 10 on a text display.
  final double lineHeight;
  final bool shadow;
  final TextAlign align;

  /// Whether a line that is too long goes on in the next one. The game wraps
  /// chat and displays, never the sidebar or the tab list.
  final bool wraps;

  /// The game's font, from `page.css`. The code font stands in while a page
  /// has not loaded it.
  static const List<String> fonts = <String>['Minecraftia', 'monospace'];

  /// The height of a letter with its space, in pixels of the font.
  static const double em = 8;

  /// Whether some text of [lines] changes by itself, for `StageFrame.plays`.
  static bool moves(Iterable<GlossLineRender> lines) =>
      lines.any((GlossLineRender line) => line.isAnimated || _scrambles(line));

  static bool _scrambles(GlossLineRender line) => line.pieces.any(
    (GlossTextPiece piece) => piece is GlossTextRun && piece.span.obfuscated,
  );

  static GlossLineRender plainLine(List<McSpan> spans) => GlossLineRender(
    pieces: <GlossTextPiece>[
      for (final McSpan span in spans) GlossTextRun(span),
    ],
    usedAnimations: const <String>[],
    missingAnimations: const <String>[],
    placeholders: const <String>[],
    metrics: const <String>[],
    expressions: const <String>[],
    expressionErrors: const <String>[],
    renderedText: spans.map((McSpan span) => span.text).join(),
    particleSpans: const <Never>[],
  );

  @override
  Widget build(BuildContext context) {
    if (!lines.any(_scrambles)) return _text(null);
    final session = EditorScope.of(context);
    return Watch<int>(
      on: <Listenable>[session.playback.everyTick],
      pick: () => session.playback.ticks.floor(),
      builder: (BuildContext context, int tick) => _text(tick),
    );
  }

  Widget _text(int? tick) => StyledBox(
    // The game starts every line on the left, whatever the page does.
    reading: BoxReading.leftToRight,
    styles: <BoxStyle>[
      const BoxStyle(position: BoxPosition.relative, fonts: fonts),
      BoxStyle(
        fontSize: Length.px(em * pixel),
        leading: lineHeight / em,
        textAlign: align,
        whiteSpace: wraps ? WhiteSpace.preWrap : WhiteSpace.pre,
        wordBreaking: wraps ? WordBreaking.anywhere : null,
      ),
    ],
    children: <Widget>[
      // Under the text, one pixel further, in a quarter of its light.
      if (shadow)
        StyledBox(
          semantics: BoxSemantics.decoration,
          styles: <BoxStyle>[
            const BoxStyle(
              position: BoxPosition.absolute,
              right: Length.zero,
              left: Length.zero,
              top: Length.zero,
              catchesPointer: false,
              textPicking: TextPicking.none,
            ),
            BoxStyle(
              shift: Shift(x: Length.px(pixel), y: Length.px(pixel)),
            ),
          ],
          children: _lines(tick, shaded: true),
        ),
      StyledBox(
        styles: const <BoxStyle>[BoxStyle(position: BoxPosition.relative)],
        children: _lines(tick, shaded: false),
      ),
    ],
  );

  List<Widget> _lines(int? tick, {required bool shaded}) => <Widget>[
    for (final GlossLineRender line in lines)
      StyledBox(
        children: line.pieces.isEmpty
            ? const <Widget>[TextRun(' ')]
            : <Widget>[
                for (final GlossTextPiece piece in line.pieces)
                  switch (piece) {
                    GlossTextRun(:final McSpan span) => _run(
                      span,
                      tick ?? 0,
                      shaded: shaded,
                    ),
                    GlossPlaceholderChip(:final String token) => _mark(
                      token,
                      huiText(
                        '{token}: the server puts in what it stands for, for every viewer.',
                        <String, Object?>{'token': token},
                      ),
                      shaded: shaded,
                    ),
                    GlossMetricChip(:final String token, :final String key) =>
                      _mark(
                        token,
                        huiText(
                          '{token}: the "{key}" metric of another Volmit plugin.',
                          <String, Object?>{'token': token, 'key': key},
                        ),
                        shaded: shaded,
                      ),
                  },
              ],
      ),
  ];

  static Widget _run(McSpan span, int tick, {required bool shaded}) {
    final int rgb = shaded ? (span.color >> 2) & 0x3F3F3F : span.color;
    final Widget text = StyledBox.text(
      span.obfuscated ? scrambled(span.text, tick) : span.text,
      tag: BoxTag.span,
      styles: <BoxStyle>[
        BoxStyle(
          color: Color(0xFF000000 | rgb),
          weight: span.bold ? 700 : 400,
          slant: span.italic ? FontStyle.italic : null,
          decoration: span.strikethrough
              ? TextDecoration.lineThrough
              : span.underlined
              ? TextDecoration.underline
              : null,
        ),
      ],
    );
    // One box draws one line; the second one comes from a box around it.
    return span.underlined && span.strikethrough
        ? StyledBox(
            tag: BoxTag.span,
            styles: <BoxStyle>[
              BoxStyle(
                color: Color(0xFF000000 | rgb),
                decoration: TextDecoration.underline,
              ),
            ],
            children: <Widget>[text],
          )
        : text;
  }

  static const BoxStyle _marked = BoxStyle(
    display: BoxDisplay.inlineBlock,
    padding: Insets.symmetric(horizontal: Length.em(.35)),
    fontSize: Length.em(.82),
    whiteSpace: WhiteSpace.nowrap,
    corners: BoxCorners.all(Length.px(2)),
    color: Color(0xFFE4D6FF),
    background: Color(0xB3402A66),
    outline: BoxLine(1, Color(0xFFA98BE0), LineStyle.dashed),
    outlineGap: -1,
  );

  static Widget _mark(String token, String title, {required bool shaded}) =>
      StyledBox.text(
        token,
        tag: BoxTag.span,
        title: shaded ? null : title,
        styles: <BoxStyle>[_marked, if (shaded) const BoxStyle(visible: false)],
      );
}

/// What stands behind a text of the game outside of the world, so that all of
/// its colours can be read in both themes.
const Color mcTextGround = Color(0xFF1D1D20);
