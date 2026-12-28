import '../../model/gloss_glyph.dart';

/// The private letters of a resource pack, from its first to its last.
const int _firstLetter = 0xE000;
const int _lastLetter = 0xF8FF;

/// A glyph with its letters, one for each frame.
final class SheetGlyph {
  const SheetGlyph({
    required this.id,
    required this.image,
    required this.height,
    required this.ascent,
    required this.advance,
    required this.letters,
    required this.namespace,
    required this.font,
    this.fallback = '',
    this.anchor,
  });

  final String id, image, namespace, font;

  /// Pixels to the next letter.
  final int height, ascent, advance;
  final List<int> letters;

  /// What a player without the pack reads.
  final String fallback;

  /// The place of an overlay on the screen, null for a glyph.
  final String? anchor;

  /// The text that shows [frames] of it.
  String tagged(Iterable<int> frames) => tagFont(
    namespace,
    font,
    String.fromCharCodes(<int>[for (final int frame in frames) letters[frame]]),
  );
}

String tagFont(String namespace, String font, String letters) =>
    '<font:$namespace:$font>$letters</font>';

/// All glyphs of a workspace as a pack that is built for the first time has
/// them: `GlyphRegistry.java` and `GlyphLedger.java`.
///
/// A server keeps the letter of a glyph for good, so there the letters can
/// differ from these. The widths do not.
final class GlyphSheet {
  const GlyphSheet({
    this.namespace = 'gloss',
    this.font = 'glyphs',
    this.glyphs = const <String, SheetGlyph>{},
    this.overlays = const <String, SheetGlyph>{},
    this.emoji = const <String, String>{},
    this.spaces = const <int, int>{},
  });

  /// [sizeOf] knows the pixels of an image of the workspace.
  factory GlyphSheet.of(
    Map<String, GlossGlyphDoc> documents, {
    ({int width, int height})? Function(String image)? sizeOf,
  }) {
    if (documents.isEmpty) return const GlyphSheet();
    final List<GlossGlyphDoc> ordered = <GlossGlyphDoc>[
      for (final String id in documents.keys.toList()..sort()) documents[id]!,
    ];
    int next = _firstLetter;
    List<int> letters(int count) => <int>[
      for (int at = 0; at < count && next <= _lastLetter; at++) next++,
    ];

    final Map<String, SheetGlyph> glyphs = <String, SheetGlyph>{};
    final Map<String, SheetGlyph> overlays = <String, SheetGlyph>{};
    final Map<String, String> emoji = <String, String>{};
    int least = 0, most = -1;
    for (final GlossGlyphDoc doc in ordered) {
      int advance(String image, int height, int frames) {
        final ({int width, int height})? size = sizeOf?.call(image);
        if (size == null || size.width <= 0 || size.height <= 0) {
          return height + 1;
        }
        final int cell = size.width < frames ? 1 : size.width ~/ frames;
        return (cell * height / size.height + 0.5).floor() + 1;
      }

      for (final GlossGlyph glyph in doc.glyphs) {
        final int frames = glyph.frames < 1 ? 1 : glyph.frames;
        final List<int> own = glyphs.containsKey(glyph.id)
            ? const <int>[]
            : letters(frames);
        if (own.length < frames) continue;
        glyphs[glyph.id] = SheetGlyph(
          id: glyph.id,
          image: glyph.image,
          height: glyph.height,
          ascent: glyph.ascent,
          advance: glyph.width ?? advance(glyph.image, glyph.height, frames),
          letters: own,
          fallback: glyph.fallback,
          namespace: doc.namespace,
          font: doc.font,
        );
        if (glyph.emoji.isNotEmpty) emoji[glyph.emoji] = glyph.id;
      }
      for (final GlossGlyphOverlay overlay in doc.overlays) {
        final List<int> own = overlays.containsKey(overlay.id)
            ? const <int>[]
            : letters(1);
        if (own.isEmpty) continue;
        overlays[overlay.id] = SheetGlyph(
          id: overlay.id,
          image: overlay.image,
          height: overlay.height,
          ascent: overlay.ascent,
          advance: advance(overlay.image, overlay.height, 1),
          letters: own,
          namespace: doc.namespace,
          font: doc.font,
          anchor: overlay.anchor,
        );
      }
      if (doc.space.enabled) {
        final [int low, int high, ...] = doc.space.range;
        least = most < least ? low : (low < least ? low : least);
        most = most < high ? high : most;
      }
    }
    return GlyphSheet(
      namespace: ordered.first.namespace,
      font: ordered.first.font,
      glyphs: glyphs,
      overlays: overlays,
      emoji: emoji,
      spaces: <int, int>{
        for (int px = least; px <= most && next <= _lastLetter; px++)
          px: next++,
      },
    );
  }

  /// Of the first document, for the letters that move the text.
  final String namespace, font;
  final Map<String, SheetGlyph> glyphs, overlays;

  /// The glyph that stands for an emoji when a player has the pack.
  final Map<String, String> emoji;

  /// The letter for each move, in pixels.
  final Map<int, int> spaces;

  /// The advance of every letter of the pack.
  Map<int, int> get advances => <int, int>{
    for (final SheetGlyph glyph in <SheetGlyph>[
      ...glyphs.values,
      ...overlays.values,
    ])
      for (final int letter in glyph.letters) letter: glyph.advance,
    for (final MapEntry<int, int> space in spaces.entries)
      space.value: space.key,
  };

  /// The letters that move the text by [px], from several moves where one is
  /// not enough. Empty without letters for it.
  String shift(int px) {
    if (px == 0 || spaces.isEmpty) return '';
    final List<int> letters = <int>[];
    final int step = px > 0 ? spaces.keys.last : spaces.keys.first;
    int rest = px;
    while (step != 0 && rest.abs() > step.abs()) {
      letters.add(spaces[step]!);
      rest -= step;
    }
    if (spaces[rest] case final int letter) letters.add(letter);
    return letters.isEmpty
        ? ''
        : tagFont(namespace, font, String.fromCharCodes(letters));
  }
}
