library;

import 'gloss_show.dart';
import '../model/gloss_bubble_style.dart';
import 'bubble_lines.dart';
import 'bubble_motion.dart';
import 'bubble_shimmer.dart';
import 'gloss_particle_text.dart';
import 'gloss_text.dart';
import 'preview_expr.dart';

const List<String> glossBubblePreviewMessages = <String>[
  '§1Magic_Psycho: §7Important server news: §dSwiftSwamp smells >.< §7and I have gathered extremely scientific evidence.',
  '§bSwiftSwamp: §7I reject this allegation. That was clearly §5Cyberpwn §7testing a suspicious new particle effect nearby.',
  '§5Cyberpwn: §7The profiler says the smell started exactly when §bSwiftSwamp §7joined, but correlation is not causation.',
  '§6Puretie: §7I brought soap, flowers, and a written incident report. We can settle this responsibly at spawn.',
  '§1Magic_Psycho: §7Great. Meeting in five minutes; bring screenshots, snacks, and the animated rainbow evidence.',
  '§bSwiftSwamp: §7Fine, but when I prove it was the swamp biome, everyone owes me diamonds and a public apology.',
];

const int glossBubblePreviewMessageGapMs = 1800;

/// Something a player says, in milliseconds after the start of the talk.
typedef BubbleMessage = ({int at, String text});

/// The first [count] messages of the talk that a stage starts with.
List<BubbleMessage> glossBubbleTalk(int count) => <BubbleMessage>[
  for (int at = 0; at < count; at++)
    (
      at: at * glossBubblePreviewMessageGapMs,
      text: glossBubblePreviewMessages[at % glossBubblePreviewMessages.length],
    ),
];

final class GlossBubblePreviewBubble {
  const GlossBubblePreviewBubble({
    required this.number,
    required this.message,
    required this.text,
    required this.lineCount,
    this.at = 0,
    required this.stackY,
    required this.remainingMs,
    required this.motion,
    required this.shimmerBandIndex,
  });

  /// Its place in the talk.
  final int number;

  /// The chat message as sent, before the prefix and format wrap it.
  final String message;

  /// The wrapped block with the prefix rendered as it stands at spawn.
  final String text;
  final int lineCount;

  /// The millisecond of the talk when it was said.
  final int at;
  final double stackY;
  final int remainingMs;
  final GlossBubbleMotionFrame motion;

  final int? shimmerBandIndex;
}

final class GlossBubblePreviewTimeline {
  GlossBubblePreviewTimeline(
    GlossBubbleStyleDoc style, {
    double? spread,
    List<BubbleMessage>? said,
  }) : _show = style.extras['show'],
       _spread = spread ?? style.stackDistance.clamp(0.05, 2),
       _maxPerSender = style.maxPerSender.clamp(1, 64),
       _rejectNew = style.overflow.trim().toLowerCase() == 'reject-new',
       _maxAliveMs = style.effectiveMaxAliveMs,
       _motion = _compileMotion(style.motion),
       _shimmer = style.shimmer.copy() {
    int sequence = 0;
    for (final (:int at, text: String message)
        in said ?? glossBubbleTalk(glossBubblePreviewMessages.length)) {
      final String text = glossBubbleTextBlock(
        style.effectivePrefix,
        style.format,
        message,
        style.effectiveWordWrapChars,
      ).text;
      final int lineCount = glossBubbleWrappedLineCount(text);
      if (lineCount > 0) {
        _spawns.add((
          number: sequence,
          at: at,
          message: message,
          text: text,
          lineCount: lineCount,
          seed: _previewSeed(text, sequence),
        ));
        sequence++;
      }
    }
    int lastExpiry = 0;
    for (final _BubbleSpawn spawn in _spawns) {
      final int expiry = spawn.at + _maxAliveMs;
      if (expiry > lastExpiry) lastExpiry = expiry;
    }
    _periodMs = lastExpiry + 1000;
  }

  final Object? _show;
  final List<_BubbleSpawn> _spawns = <_BubbleSpawn>[];
  final double _spread;
  final int _maxAliveMs;
  final int _maxPerSender;
  final bool _rejectNew;
  final GlossBubbleMotionProgram? _motion;
  final GlossBubbleShimmer _shimmer;
  late final int _periodMs;

  int get periodMs => _periodMs;

  /// When the last one is gone.
  int get endMs => _periodMs - 1000;

  List<GlossBubblePreviewBubble> bubblesAt(int nowMs) {
    if (!glossShowMatches(_show, nowMs: nowMs)) {
      return const <GlossBubblePreviewBubble>[];
    }
    final int cycle = _periodMs <= 0 ? 0 : nowMs % _periodMs;
    final List<_BubbleSpawn> live = <_BubbleSpawn>[];
    for (final _BubbleSpawn spawn in _spawns) {
      if (spawn.at > cycle) break;
      live.removeWhere(
        (_BubbleSpawn prior) => spawn.at >= prior.at + _maxAliveMs,
      );
      if (live.length >= _maxPerSender) {
        if (_rejectNew) continue;
        live.removeAt(0);
      }
      live.add(spawn);
    }
    live.removeWhere((_BubbleSpawn spawn) => cycle >= spawn.at + _maxAliveMs);
    final List<int> lineCounts = <int>[
      for (final _BubbleSpawn spawn in live) spawn.lineCount,
    ];
    final int liveCount = live.length;
    return <GlossBubblePreviewBubble>[
      for (int index = 0; index < liveCount; index++)
        _bubbleAt(live[index], index, lineCounts, cycle),
    ];
  }

  GlossBubblePreviewBubble _bubbleAt(
    _BubbleSpawn spawn,
    int index,
    List<int> lineCounts,
    int cycle,
  ) {
    final int ageMs = cycle - spawn.at;
    final int remainingMs = _maxAliveMs - ageMs;
    final GlossBubbleMotionContext moment = GlossBubbleMotionContext.at(
      ageMs: ageMs,
      lifetimeMs: _maxAliveMs,
      index: index,
      lineCounts: lineCounts,
      spread: _spread,
      seed: spawn.seed,
    );
    GlossBubbleMotionFrame frame = const GlossBubbleMotionFrame.identity();
    final GlossBubbleMotionProgram? program = _motion;
    if (program != null) {
      try {
        frame = program.evaluate(moment);
      } on PExprException {
        frame = const GlossBubbleMotionFrame.identity();
      }
    }
    return GlossBubblePreviewBubble(
      number: spawn.number,
      at: spawn.at,
      message: spawn.message,
      text: spawn.text,
      lineCount: spawn.lineCount,
      stackY: moment.stackY,
      remainingMs: remainingMs,
      motion: frame,
      shimmerBandIndex: glossBubbleShimmerBandIndex(
        _shimmer,
        input: spawn.text,
        ageMs: ageMs,
        lifetimeMs: _maxAliveMs,
      ),
    );
  }

  static GlossBubbleMotionProgram? _compileMotion(GlossBubbleMotion motion) {
    try {
      return GlossBubbleMotionProgram.compile(motion);
    } on PExprException {
      return null;
    }
  }
}

/// `ChatBubblesService.renderTextBlock`: the prefix and the format run through
/// the pipeline and back to legacy codes, the chat message replaces
/// `{message}`, and the block wraps as a whole, so the prefix counts toward the
/// wrap width. Codes in the prefix and format style the message; the message
/// itself only honours legacy codes. The marks of the named spans count toward
/// the wrap width as well.
GlossParticleTextRendered glossBubbleTextBlock(
  String prefix,
  String format,
  String message,
  int wrapChars, {
  GlossAnimationResolver animations = const GlossNoAnimations(),
  GlossEmojiResolver emoji = const GlossNoEmoji(),
  int nowMs = 0,
}) {
  const String marker = '\uE000';
  String block(String marked) => glossBubbleWrap(
    glossRenderLegacy(
      glossRenderMarkedText(
        marked,
        animations: animations,
        emoji: emoji,
        nowMs: nowMs,
      ),
    ).replaceAll(marker, message),
    wrapChars,
  );

  final String written = prefix + format.replaceAll('{message}', marker);
  try {
    return renderGlossParticleText(written, block);
  } on GlossParticleTextFormatException {
    return GlossParticleTextRendered(
      text: block(written),
      spans: const <GlossParticleTextSpan>[],
    );
  }
}

GlossLineRender renderGlossBubblePreviewText(
  GlossBubbleStyleDoc style,
  GlossBubblePreviewBubble bubble, {
  GlossAnimationResolver animations = const GlossNoAnimations(),
  GlossEmojiResolver emoji = const GlossNoEmoji(),
  required int nowMs,
}) {
  final GlossParticleTextRendered block = glossBubbleTextBlock(
    style.effectivePrefix,
    style.format,
    bubble.message,
    style.effectiveWordWrapChars,
    animations: animations,
    emoji: emoji,
    nowMs: nowMs,
  );
  return renderGlossLiteralLine(
    block,
    painted: glossBubbleApplyShimmer(
      block.text,
      style.shimmer,
      bubble.shimmerBandIndex,
    ),
  );
}

typedef _BubbleSpawn = ({
  int number,
  int at,
  String message,
  String text,
  int lineCount,
  double seed,
});

double _previewSeed(String text, int sequence) {
  int hash = 0x811C9DC5 ^ sequence;
  for (final int unit in text.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xFFFFFFFF;
  }
  return hash / 0xFFFFFFFF;
}
