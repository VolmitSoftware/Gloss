part of '../gloss_text.dart';

/// One replacement the emoji stage can make — `EmojiEntry.java`, with the
/// glyph already resolved through `UnicodeText.parse` the way
/// `EmojiService.rebuild` resolves it at load.
final class GlossEmojiEntry {
  const GlossEmojiEntry({
    required this.id,
    required this.trigger,
    required this.glyph,
    required this.enabled,
    this.fromWorkspace = false,
    this.show,
  });

  /// The document id (its file path), which names the chat token.
  final String id;

  /// Optional second spelling; `""` means token-only (`EmojiEntry.hasTrigger`).
  final String trigger;

  /// The resolved replacement text.
  final String glyph;

  /// Disabled entries stay listed but never substitute
  /// (`EmojiReplacer` constructor).
  final bool enabled;

  /// True when a workspace emoji document backs this entry rather than the
  /// shipped catalog. Editor bookkeeping only — the plugin has one folder.
  final bool fromWorkspace;
  final Object? show;

  /// `EmojiEntry.token`.
  String get token => ':$id:';

  bool get hasTrigger => trigger.isNotEmpty;
}

/// Resolves the emoji available to text rendering: the shipped-catalog
/// entries with any workspace emoji documents layered over them. The
/// editor's stand-in for the `EmojiReplacer` the pipeline's emoji filter
/// holds.
abstract interface class GlossEmojiResolver {
  /// Every entry sorted by id — `EmojiService.rebuild` sorts the same way.
  /// Includes disabled entries; [glossApplyEmoji] skips them exactly like
  /// the `EmojiReplacer` constructor does.
  List<GlossEmojiEntry> get entries;
}

/// The empty resolver: no emoji substitute.
final class GlossNoEmoji implements GlossEmojiResolver {
  const GlossNoEmoji();

  @override
  List<GlossEmojiEntry> get entries => const <GlossEmojiEntry>[];
}

/// `EmojiReplacer.apply`: for each enabled entry in id order, replace every
/// occurrence of the trigger, then every occurrence of the `:id:` token.
/// Both presence checks read the string BEFORE either replacement for that
/// entry, exactly like the Java scan.
///
/// A viewer with the resource pack gets the glyph that stands for an emoji:
/// `GlyphSubstitution.apply`, which runs before.
String glossApplyEmoji(
  String message,
  GlossEmojiResolver emoji, {
  GlyphFunctions? glyphs,
  int nowMs = 0,
  PExprScope? scope,
  bool viewerAware = true,
}) {
  final List<GlossEmojiEntry> entries = emoji.entries;
  if (message.isEmpty || entries.isEmpty) return message;
  final List<GlossEmojiEntry> shown = <GlossEmojiEntry>[
    for (final GlossEmojiEntry entry in entries)
      if (entry.enabled &&
          glossShowMatches(
            entry.show,
            scope: scope,
            nowMs: nowMs,
            viewerAware: viewerAware,
          ))
        entry,
  ];
  String out = message;
  if (glyphs != null && glyphs.loaded) {
    for (final GlossEmojiEntry entry in shown) {
      final SheetGlyph? glyph =
          glyphs.sheet.glyphs[glyphs.sheet.emoji[entry.id]];
      if (glyph == null) continue;
      final String letters = glyph.tagged(const <int>[0]);
      if (entry.hasTrigger) {
        out = glossReplaceEmojiTrigger(out, entry.trigger, letters);
      }
      out = out.replaceAll(entry.token, letters);
    }
  }
  for (final GlossEmojiEntry entry in shown) {
    final bool hasToken = out.contains(entry.token);
    final bool hasTrigger = entry.hasTrigger && out.contains(entry.trigger);
    if (!hasToken && !hasTrigger) continue;
    if (hasTrigger) {
      out = glossReplaceEmojiTrigger(out, entry.trigger, entry.glyph);
    }
    if (hasToken) out = out.replaceAll(entry.token, entry.glyph);
  }
  return out;
}

final RegExp _glyphTag = RegExp('<font:([^>]+)>([\uE000-\uF8FF]+)</font>');

/// [message] as a player typed it, with its emoji. Codes and tags in it stay
/// letters, and only a glyph brings its font along.
List<McSpan> glossTypedSpans(
  String message,
  GlossEmojiResolver emoji, {
  McSpan style = const McSpan(text: ''),
  GlyphFunctions? glyphs,
  int nowMs = 0,
  PExprScope? scope,
}) {
  final String shown = glossApplyEmoji(
    message,
    emoji,
    glyphs: glyphs,
    nowMs: nowMs,
    scope: scope,
  );
  final List<McSpan> spans = <McSpan>[];
  void add(String text, {String? font}) {
    if (text.isNotEmpty) spans.add(style.withText(text, font: font));
  }

  int cursor = 0;
  if (glyphs?.loaded ?? false) {
    for (final Match tag in _glyphTag.allMatches(shown)) {
      add(shown.substring(cursor, tag.start));
      add(tag.group(2)!, font: tag.group(1));
      cursor = tag.end;
    }
  }
  add(shown.substring(cursor));
  return spans;
}

String glossReplaceEmojiTrigger(
  String input,
  String trigger,
  String replacement,
) {
  if (trigger.isEmpty || input.isEmpty) return input;
  final RegExp word = RegExp(r'^[\p{L}\p{Nd}\p{Mn}\p{Mc}_]$', unicode: true);
  bool wordAt(String text, int index) {
    if (index < 0 || index >= text.length) return false;
    if (text.codeUnitAt(index) >= 0xDC00 &&
        text.codeUnitAt(index) <= 0xDFFF &&
        index > 0) {
      index--;
    }
    final int length =
        text.codeUnitAt(index) >= 0xD800 &&
            text.codeUnitAt(index) <= 0xDBFF &&
            index + 1 < text.length
        ? 2
        : 1;
    return word.hasMatch(text.substring(index, index + length));
  }

  final bool leading = wordAt(trigger, 0);
  final bool trailing = wordAt(trigger, trigger.length - 1);
  return input.replaceAllMapped(RegExp(RegExp.escape(trigger)), (Match match) {
    if (leading && wordAt(input, match.start - 1) ||
        trailing && wordAt(input, match.end)) {
      return match.group(0)!;
    }
    return replacement;
  });
}
