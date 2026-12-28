/// Mirror of Gloss `TextPipeline.java` for the editor's authored text
/// surfaces.
///
/// The plugin renders every authored line through five ordered stages
/// (`TextPipeline.render`):
///
///  1. `|function|` substitution — registered names only; this editor build
///     registers the `animation.<id>` family for the workspace's animation
///     documents (`AnimationService.java:16,88`) and knows the `metric.<key>`
///     family the integration bridge registers
///     (`IntegrationBridgeService.java:16,102-104`). An unregistered name stays
///     literal, and the scan then treats its closing pipe as the next
///     candidate opener (`TextPipeline.applyFunctions`: `open = close`).
///     A metric reference has no editor-side value — the samples come from
///     other Volmit plugins at runtime — so it keeps its token, is scanned
///     like the registered function it is, and renders as a chip.
///  2. `{{ expression }}` evaluation with native player/server/time values,
///     PAPI and integration-metric samples.
///  3. `%placeholder%` PAPI expansion — the editor cannot run PAPI, so tokens
///     become chips instead of values.
///  4. Emoji substitution (`EmojiReplacer.apply` via the pipeline's emoji
///     filter, `EmojiService.enable`): `:id:` tokens and triggers become the
///     resolved glyphs. The editor's [GlossEmojiResolver] merges the shipped
///     catalog with the workspace's emoji documents. One honest divergence:
///     the plugin substitutes AFTER placeholders expand, but the editor
///     keeps placeholder tokens literal, so a trigger inside an expanded
///     placeholder value cannot be seen here.
///  5. Colours: `ColorFormatter.translateColors` ([glossTranslateColors]):
///     `&` codes and the `&#RRGGBB`, `&xRRGGBB` and `&x&R&R&G&G&B&B` hex
///     forms, then `[RRGGBB]` bracket hex, read by the client's `§` state
///     machine — a colour code resets the decorations, `&r` resets
///     everything, and the style runs on across the newlines of one display.
///
/// Menu text icons use this same pipeline. [glossRenderMenuText] returns its
/// string form for `TextUtils.parse`; unresolved PAPI stays literal because
/// the browser has no live PlaceholderAPI server.
///
/// Everything here is DOM-free and clock-free: the caller passes `nowMs` and
/// an animation resolver, so the whole pipeline is testable on the VM and
/// deterministic under an injected clock.
library;

import 'dart:math' as math;

import '../model/gloss_names.dart';

import 'gloss_show.dart';
import '../l10n/hui_localizations.dart';
import '../model/gloss_animation.dart';
import 'gloss_animation_playback.dart';
import 'gloss_particle_text.dart';
import 'mc_text.dart'
    show
        McSpan,
        McTextResult,
        parseMcDisplayText,
        mcDefaultTextColor,
        mcLegacyColors;
import 'preview_expr.dart';
import 'preview_expr_functions.dart';
import 'text/glyph_sheet.dart';
import 'text/strings_catalog.dart';

part 'text/emoji.dart';
part 'text/scoreboard.dart';
part 'text/expressions.dart';
part 'text/colors.dart';

/// The function-name family `AnimationService` registers per document:
/// `animation.` + the document id (its file path).
const String glossAnimationFunctionPrefix = 'animation.';

/// The function-name family `IntegrationBridgeService` registers per metric
/// key published by another Volmit plugin: `metric.` + the key
/// (`IntegrationBridgeService.java:16,102-104`). Gloss content kinds
/// (hologram, scoreboard, tablist, motd, bubble prefixes and menus) run the
/// full pipeline and therefore resolve these.
const String glossMetricFunctionPrefix = 'metric.';

bool glossTextRequiresFastRefresh(String raw) {
  int open = raw.indexOf('|');
  while (open >= 0) {
    final int close = raw.indexOf('|', open + 1);
    if (close < 0) break;
    final String name = raw.substring(open + 1, close);
    if (name.startsWith(glossAnimationFunctionPrefix) &&
        name.length > glossAnimationFunctionPrefix.length) {
      return true;
    }
    open = raw.indexOf('|', close + 1);
  }

  open = raw.indexOf('{{');
  while (open >= 0) {
    final int close = raw.indexOf('}}', open + 2);
    if (close < 0) return false;
    final String source = raw.substring(open + 2, close).trim();
    if (source.isNotEmpty) {
      final PExpr? expression = _tryParseGlossRefreshExpression(source);
      if (expression != null && _glossExpressionDependsOnTime(expression)) {
        return true;
      }
    }
    open = raw.indexOf('{{', close + 2);
  }
  return false;
}

PExpr? _tryParseGlossRefreshExpression(String source) {
  try {
    return parsePreviewExpr(source);
  } on PExprException {
    return null;
  }
}

bool _glossExpressionDependsOnTime(PExpr expression) => switch (expression) {
  PVar(:final String name) =>
    name == 'time.ms' || name == 'time.seconds' || name == 'time.ticks',
  PList(:final List<PExpr> items) => items.any(_glossExpressionDependsOnTime),
  PUnary(:final PExpr operand) => _glossExpressionDependsOnTime(operand),
  PBinary(:final PExpr left, :final PExpr right) =>
    _glossExpressionDependsOnTime(left) || _glossExpressionDependsOnTime(right),
  PTernary(:final PExpr condition, :final PExpr ifTrue, :final PExpr ifFalse) =>
    _glossExpressionDependsOnTime(condition) ||
        _glossExpressionDependsOnTime(ifTrue) ||
        _glossExpressionDependsOnTime(ifFalse),
  PCall(:final List<PExpr> args) => args.any(_glossExpressionDependsOnTime),
  _ => false,
};

/// Resolves the workspace's animation documents for text rendering. The
/// editor's stand-in for `TextPipeline`'s registered-function map.
abstract interface class GlossAnimationResolver {
  /// Ids (file paths) of every animation document, sorted.
  List<String> get ids;

  /// The animation document behind [id], or null when the workspace has none.
  GlossAnimationDoc? byId(String id);
}

/// The empty resolver: no animation functions are registered.
final class GlossNoAnimations implements GlossAnimationResolver {
  const GlossNoAnimations();

  @override
  List<String> get ids => const <String>[];

  @override
  GlossAnimationDoc? byId(String id) => null;
}

/// One styled run or placeholder chip of a rendered line.
sealed class GlossTextPiece {
  const GlossTextPiece();
}

final class GlossTextRun extends GlossTextPiece {
  const GlossTextRun(this.span);

  final McSpan span;
}

/// A `%placeholder%` the editor cannot expand, styled like the text around it
/// so the chip sits in the line's colour run.
final class GlossPlaceholderChip extends GlossTextPiece {
  const GlossPlaceholderChip({required this.token, required this.style});

  /// The raw token including both `%` signs.
  final String token;

  /// The colour/decoration state in scope where the token sat.
  final McSpan style;

  /// The token without its `%` fences, for compact chip labels.
  String get name => token.substring(1, token.length - 1);
}

/// A `|metric.<key>|` reference. The plugin substitutes the last sample the
/// integration bridge took from whichever Volmit plugin publishes [key]
/// (`IntegrationBridge.render` → `MetricFormat.compact`); the editor has no
/// sample to show, so the token stays visible as a chip.
final class GlossMetricChip extends GlossTextPiece {
  const GlossMetricChip({
    required this.key,
    required this.token,
    required this.style,
  });

  /// The metric key without the `metric.` prefix, e.g. `react.tps`.
  final String key;

  /// The raw token including both pipes, e.g. `|metric.react.tps|`.
  final String token;

  /// The colour/decoration state in scope where the token sat.
  final McSpan style;
}

/// One line rendered through the editor's pipeline mirror.
final class GlossLineRender {
  const GlossLineRender({
    required this.pieces,
    required this.usedAnimations,
    required this.missingAnimations,
    required this.placeholders,
    required this.metrics,
    required this.expressions,
    required this.expressionErrors,
    required this.renderedText,
    required this.particleSpans,
    this.particleSpanError,
  });

  final List<GlossTextPiece> pieces;

  /// Animation ids that were substituted — nonempty means the line changes
  /// over time and the surface's ticker has work to do.
  final List<String> usedAnimations;

  /// `animation.<id>` references whose id no workspace animation document
  /// carries. The plugin leaves them as literal text (the function is simply
  /// unregistered); the editor additionally reports them.
  final List<String> missingAnimations;

  /// `%placeholder%` tokens found after substitution, in order.
  final List<String> placeholders;

  /// `metric.<key>` references in the line, keys only, in order. The editor
  /// cannot sample them, so they render as chips rather than values.
  final List<String> metrics;

  final List<String> expressions;

  final List<String> expressionErrors;

  final String renderedText;
  final List<GlossParticleTextSpan> particleSpans;
  final String? particleSpanError;

  bool get isAnimated => usedAnimations.isNotEmpty || expressions.isNotEmpty;

  /// The line as plain characters: colour codes consumed, placeholder and
  /// metric tokens verbatim.
  String get plainText => <String>[
    for (final GlossTextPiece piece in pieces)
      switch (piece) {
        GlossTextRun(:final McSpan span) => span.text,
        GlossPlaceholderChip(:final String token) => token,
        GlossMetricChip(:final String token) => token,
      },
  ].join();
}

/// One display's rendered text broken into its lines. [whole] was rendered as
/// one string, so each line starts with the style the previous one ended in,
/// as the client draws a text display. Every line keeps the whole render's
/// animation, placeholder and expression lists; particle spans move to the
/// line they sit on.
List<GlossLineRender> glossDisplayLines(GlossLineRender whole) {
  final List<List<GlossTextPiece>> lines = <List<GlossTextPiece>>[
    <GlossTextPiece>[],
  ];
  for (final GlossTextPiece piece in whole.pieces) {
    if (piece is! GlossTextRun || !piece.span.text.contains('\n')) {
      lines.last.add(piece);
      continue;
    }
    final List<String> parts = piece.span.text.split('\n');
    for (int index = 0; index < parts.length; index++) {
      if (index > 0) lines.add(<GlossTextPiece>[]);
      if (parts[index].isNotEmpty) {
        lines.last.add(GlossTextRun(piece.span.withText(parts[index])));
      }
    }
  }
  final List<String> texts = whole.renderedText.split('\n');
  final List<GlossLineRender> out = <GlossLineRender>[];
  int start = 0;
  for (int index = 0; index < lines.length; index++) {
    final String text = index < texts.length ? texts[index] : '';
    final int end = start + text.length;
    out.add(
      GlossLineRender(
        pieces: List<GlossTextPiece>.unmodifiable(lines[index]),
        usedAnimations: whole.usedAnimations,
        missingAnimations: whole.missingAnimations,
        placeholders: whole.placeholders,
        metrics: whole.metrics,
        expressions: whole.expressions,
        expressionErrors: whole.expressionErrors,
        renderedText: text,
        particleSpans: <GlossParticleTextSpan>[
          for (final GlossParticleTextSpan span in whole.particleSpans)
            if (span.start < end && span.end > start)
              GlossParticleTextSpan(
                name: span.name,
                start: math.max(span.start, start) - start,
                end: math.min(span.end, end) - start,
              ),
        ],
        particleSpanError: whole.particleSpanError,
      ),
    );
    start = end + 1;
  }
  return out;
}

/// Renders [raw] at [nowMs] against the workspace's animations and emoji.
GlossLineRender renderGlossLine(
  String raw, {
  GlossAnimationResolver animations = const GlossNoAnimations(),
  GlossEmojiResolver emoji = const GlossNoEmoji(),
  int nowMs = 0,
  bool viewerAware = true,
  bool richText = false,
  int defaultColor = mcDefaultTextColor,
  String Function(String)? expressionLiteralEncoder,
  GlossTextExpressionSamples expressionSamples =
      const GlossTextExpressionSamples(),
}) => _renderGlossLine(
  raw,
  animations: animations,
  emoji: emoji,
  nowMs: nowMs,
  viewerAware: viewerAware,
  richText: richText,
  defaultColor: defaultColor,
  expressionSamples: expressionSamples,
  expressionLiteralEncoder: expressionLiteralEncoder,
);

GlossLineRender renderGlossScoreboardTitle(
  String raw, {
  GlossAnimationResolver animations = const GlossNoAnimations(),
  GlossEmojiResolver emoji = const GlossNoEmoji(),
  int nowMs = 0,
  GlossTextExpressionSamples expressionSamples =
      const GlossTextExpressionSamples(),
}) => _renderGlossLine(
  raw,
  animations: animations,
  emoji: emoji,
  nowMs: nowMs,
  expressionSamples: expressionSamples,
  richText: true,
  runtimeTransform: _scoreboardText,
);

GlossLineRender renderGlossScoreboardLine(
  String raw, {
  GlossAnimationResolver animations = const GlossNoAnimations(),
  GlossEmojiResolver emoji = const GlossNoEmoji(),
  int nowMs = 0,
  GlossTextExpressionSamples expressionSamples =
      const GlossTextExpressionSamples(),
}) => _renderGlossLine(
  raw,
  animations: animations,
  emoji: emoji,
  nowMs: nowMs,
  expressionSamples: expressionSamples,
  richText: true,
  runtimeTransform: _scoreboardText,
);

GlossLineRender _renderGlossLine(
  String raw, {
  required GlossAnimationResolver animations,
  required GlossEmojiResolver emoji,
  required int nowMs,
  bool viewerAware = true,
  bool richText = false,
  int defaultColor = mcDefaultTextColor,
  required GlossTextExpressionSamples expressionSamples,
  String Function(String value)? runtimeTransform,
  String Function(String)? expressionLiteralEncoder,
}) {
  final List<String> used = <String>[];
  final List<String> missing = <String>[];
  final List<String> metrics = <String>[];
  final List<String> expressions = <String>[];
  final List<String> expressionErrors = <String>[];
  String renderMarked(String marked) {
    final String functions = _applyFunctions(
      marked,
      animations,
      nowMs,
      used,
      missing,
      metrics: metrics,
      conditionScope: GlossTextExpressionScope(
        nowMs,
        expressionSamples,
        viewerAware: viewerAware,
      ),
      viewerAware: viewerAware,
    );
    String substituted = glossApplyEmoji(
      _applyTextExpressions(
        functions,
        nowMs,
        expressionSamples,
        expressions,
        expressionErrors,
        literalEncoder: expressionLiteralEncoder,
        viewerAware: viewerAware,
      ),
      emoji,
      glyphs: viewerAware ? expressionSamples.glyphs : null,
      nowMs: nowMs,
      viewerAware: viewerAware,
      scope: GlossTextExpressionScope(
        nowMs,
        expressionSamples,
        viewerAware: viewerAware,
      ),
    );
    if (runtimeTransform != null) {
      substituted = runtimeTransform(substituted);
    }
    return glossTranslateColors(substituted);
  }

  GlossParticleTextRendered rendered;
  String? particleSpanError;
  try {
    rendered = renderGlossParticleText(raw, renderMarked);
  } on GlossParticleTextFormatException catch (failure) {
    particleSpanError = failure.message;
    rendered = GlossParticleTextRendered(
      text: renderMarked(raw),
      spans: const <GlossParticleTextSpan>[],
    );
  }
  final List<String> placeholders = <String>[];
  // The text is translated already, so the legacy pass reads only section
  // signs: an escaped `\&c` stays the literal `&c` the client shows.
  final List<GlossTextPiece> pieces = richText
      ? _renderRichText(rendered.text, placeholders, defaultColor)
      : _renderColors(
          rendered.text,
          placeholders,
          defaultColor: defaultColor,
          alternateColors: false,
        );
  return GlossLineRender(
    pieces: List<GlossTextPiece>.unmodifiable(pieces),
    usedAnimations: List<String>.unmodifiable(used),
    missingAnimations: List<String>.unmodifiable(missing),
    placeholders: List<String>.unmodifiable(placeholders),
    metrics: List<String>.unmodifiable(metrics),
    expressions: List<String>.unmodifiable(expressions),
    expressionErrors: List<String>.unmodifiable(expressionErrors),
    renderedText: rendered.text,
    particleSpans: rendered.spans,
    particleSpanError: particleSpanError,
  );
}

/// [markup] with its codes and tags, inside a text that has [style] there.
/// Nothing else in it counts: expressions and tokens stay letters.
List<McSpan> glossMarkupSpans(
  String markup, {
  McSpan style = const McSpan(text: ''),
}) {
  final String around = <String>[
    if (style.color != mcDefaultTextColor)
      '<#${style.color.toRadixString(16).padLeft(6, '0')}>',
    if (style.bold) '<bold>',
    if (style.italic) '<italic>',
    if (style.underlined) '<underlined>',
    if (style.strikethrough) '<strikethrough>',
    if (style.obfuscated) '<obfuscated>',
    if (style.font case final String font) '<font:$font>',
  ].join();
  return <McSpan>[
    for (final GlossTextPiece piece in _renderRichText(
      '$around${glossTranslateColors(markup)}',
      <String>[],
      mcDefaultTextColor,
    ))
      switch (piece) {
        GlossTextRun(:final McSpan span) => span,
        GlossPlaceholderChip(:final String token, :final McSpan style) ||
        GlossMetricChip(
          :final String token,
          :final McSpan style,
        ) => style.withText(token),
      },
  ];
}

/// The `metric.<key>` keys [raw] references, in order — the editor's stand-in
/// for the samples `IntegrationBridge` would substitute.
List<String> glossLineMetricRefs(String raw) {
  final List<String> metrics = <String>[];
  _applyFunctions(
    raw,
    const GlossNoAnimations(),
    0,
    <String>[],
    <String>[],
    metrics: metrics,
  );
  return metrics;
}

/// `TextPipeline.renderMenuText` — the string a menu text icon hands to
/// `TextUtils.parse`. It now delegates to the full viewer-aware pipeline:
/// functions, inline expressions, raw PAPI, emoji, then colours.
///
/// The plugin's colour step also rewrites `&` codes to `§`, which is a no-op
/// here: `parseMcText` mirrors `TextUtils.translateLegacy`, which reads both
/// markers identically.
String glossRenderMenuText(
  String raw, {
  GlossAnimationResolver animations = const GlossNoAnimations(),
  GlossEmojiResolver emoji = const GlossNoEmoji(),
  int nowMs = 0,
  GlossTextExpressionSamples expressionSamples =
      const GlossTextExpressionSamples(),
}) => glossRenderMenuParticleText(
  raw,
  animations: animations,
  emoji: emoji,
  nowMs: nowMs,
  expressionSamples: expressionSamples,
).text;

GlossParticleTextRendered glossRenderMenuParticleText(
  String raw, {
  GlossAnimationResolver animations = const GlossNoAnimations(),
  GlossEmojiResolver emoji = const GlossNoEmoji(),
  int nowMs = 0,
  GlossTextExpressionSamples expressionSamples =
      const GlossTextExpressionSamples(),
}) {
  String renderMarked(String marked) => glossRenderMarkedText(
    marked,
    animations: animations,
    emoji: emoji,
    nowMs: nowMs,
    expressionSamples: expressionSamples,
  );

  try {
    return renderGlossParticleText(raw, renderMarked);
  } on GlossParticleTextFormatException {
    return GlossParticleTextRendered(
      text: renderMarked(raw),
      spans: const <GlossParticleTextSpan>[],
    );
  }
}

/// The same without a look at particle spans, whose marks stay where they are.
String glossRenderMarkedText(
  String marked, {
  required GlossAnimationResolver animations,
  required GlossEmojiResolver emoji,
  required int nowMs,
  GlossTextExpressionSamples expressionSamples =
      const GlossTextExpressionSamples(),
}) {
  final GlossTextExpressionScope scope = GlossTextExpressionScope(
    nowMs,
    expressionSamples,
  );
  final String functions = _applyFunctions(
    marked,
    animations,
    nowMs,
    <String>[],
    <String>[],
    conditionScope: scope,
  );
  final String expressions = _applyTextExpressions(
    functions,
    nowMs,
    expressionSamples,
    <String>[],
    <String>[],
  );
  return glossTranslateColors(
    glossApplyEmoji(
      expressions,
      emoji,
      glyphs: expressionSamples.glyphs,
      nowMs: nowMs,
      scope: scope,
    ),
  );
}

bool glossMenuTextNeedsRefresh(String raw) {
  if (raw.isEmpty) return false;
  final int expression = raw.indexOf('{{');
  if (expression >= 0 && raw.indexOf('}}', expression + 2) >= 0) return true;
  return _hasDelimitedToken(raw, '%') || _hasDelimitedToken(raw, '|');
}

bool _hasDelimitedToken(String raw, String marker) {
  final int opening = raw.indexOf(marker);
  return opening >= 0 && raw.indexOf(marker, opening + 1) > opening + 1;
}

/// The `animation.<id>` references in [raw] whose animation document does not
/// exist — [GlossLineRender.missingAnimations] without the colour stages.
List<String> glossLineMissingAnimationRefs(
  String raw,
  GlossAnimationResolver animations,
) {
  final List<String> missing = <String>[];
  _applyFunctions(raw, animations, 0, <String>[], missing);
  return missing;
}

/// Longest plain-character form the line can take: every known animation
/// reference replaced by its longest frame, emoji substituted, colour codes
/// consumed. What the scoreboard's visible-length validation measures.
int glossLineMaxVisibleLength(
  String raw,
  GlossAnimationResolver animations, {
  GlossEmojiResolver emoji = const GlossNoEmoji(),
}) {
  final String substituted = _applyFunctions(
    raw,
    animations,
    0,
    <String>[],
    <String>[],
    frameOf: (GlossAnimationDoc doc) {
      String longest = '';
      for (final String frame in doc.frames) {
        final String plain = _plainLength(frame);
        if (plain.length > longest.length) longest = plain;
      }
      return longest;
    },
  );
  final String expressed = _applyTextExpressions(
    substituted,
    0,
    const GlossTextExpressionSamples(),
    <String>[],
    <String>[],
  );
  return _plainLength(glossApplyEmoji(expressed, emoji)).length;
}
