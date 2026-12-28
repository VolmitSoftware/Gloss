/// The lines of a hologram and where they hang over its anchor, in blocks.
///
/// Gloss puts all lines of the usual size into one text display
/// (`PersistentHologram.composeViewerText`), whose lower edge is at the
/// anchor. A pixel of its letters is 1/40 of a block and a row ten of them.
library;

import 'dart:math' as math;

import '../model/gloss_hologram.dart';
import '../model/gloss_presentation_variant.dart';
import '../model/json_codec.dart';
import 'gloss_particle_preview.dart' show displayPixel, displayRowPixels;
import 'gloss_show.dart';
import 'gloss_text.dart';
import 'java_numbers.dart';
import 'presentation_variants.dart';

/// Blocks per vanilla text pixel.
const double glossTextBlocksPerPixel = 1 / 40;

/// One `TextDisplay` text line, in blocks, at display scale 1: a 10 px
/// advance at 1/40 block per pixel.
const double glossHologramLineHeightBlocks = 10 * glossTextBlocksPerPixel;

/// A row as the plugin counts it, whose pixel is a Java float.
final double _rowBlocks = displayRowPixels * displayPixel;

double hologramBoxInsetBlocks(GlossHologramDoc doc) => doc.box.enabled
    ? (doc.box.padding.clamp(0, 64) + doc.box.borderWidth.clamp(0, 16)) *
          glossTextBlocksPerPixel *
          doc.style.scaleY
    : 0;

/// Every line rendered through the Gloss text pipeline at [nowMs], in
/// document order — index 0 is the TOP of the stack, exactly like the joined
/// `TextDisplay` string.
GlossHologramDoc resolveHologramPreview(GlossHologramDoc doc, {int nowMs = 0}) {
  final GlossPresentationVariant? variant = resolvePresentationVariant(
    doc.variants,
    nowMs: nowMs,
  );
  final Map<String, Object?> resolved = <String, Object?>{
    ...doc.toJson(),
    ...?variant?.presentation,
    'variants': <Object?>[],
  };
  if (variant?.presentation.containsKey('lines') != true &&
      doc.extras['pages'] is List) {
    resolved['lines'] = <Object?>[];
    for (final Object? raw in huiReadList(doc.extras['pages'])) {
      final Map<String, Object?> page = huiReadObject(raw, 'pages');
      if (glossShowMatches(page['show'], nowMs: nowMs)) {
        resolved['lines'] = page['lines'];
        break;
      }
    }
  }
  resolved.remove('pages');
  resolved['lines'] = <Object?>[
    for (final Object? raw in huiReadList(resolved['lines']))
      if (raw is! Map || glossShowMatches(raw['show'], nowMs: nowMs)) raw,
  ];
  return GlossHologramDoc.fromJson(resolved);
}

final class HologramPreviewLine {
  const HologramPreviewLine({
    required this.source,
    required this.kind,
    required this.rows,
    required this.height,
    required this.centerY,
  });
  final Object? source;
  final String kind;
  final int rows;
  final double height;
  final double centerY;
  bool get isText => kind == 'text';
  bool get isScaledText => isText && scale != 1;
  String get value =>
      source is Map ? (source as Map)[kind]?.toString() ?? '' : '';
  double get scale => source is Map && (source as Map)['scale'] is num
      ? ((source as Map)['scale'] as num).toDouble()
      : 1;
}

List<HologramPreviewLine> hologramPreviewLines(
  GlossHologramDoc doc, {
  int nowMs = 0,
  double Function(String entity)? entityHeight,
  double Function(String entity)? entityWidth,
  double Function(String entity)? entityDepth,
}) {
  if (!glossShowMatches(doc.extras['show'], nowMs: nowMs)) {
    return const <HologramPreviewLine>[];
  }
  final GlossHologramDoc resolved = resolveHologramPreview(doc, nowMs: nowMs);
  final double rowHeight = math.max(
    .0001,
    _rowBlocks * javaFloat(resolved.style.scaleY),
  );
  final List<({Object? source, String kind, int rows, double height})>
  measured = <({Object? source, String kind, int rows, double height})>[];
  int totalRows = 0;
  for (final Object? source in resolved.lines) {
    final String kind = source is Map
        ? <String>[
            'text',
            'item',
            'head',
            'block',
            'entity',
          ].firstWhere(source.containsKey, orElse: () => 'text')
        : 'text';
    final double scale = source is Map && source['scale'] is num
        ? (source['scale'] as num).toDouble()
        : 1;
    final int textRows = kind == 'text'
        ? glossHologramLineText(source).split('\n').length
        : 0;
    final double height = switch (kind) {
      'entity' =>
        (entityHeight?.call((source as Map)['entity'].toString()) ?? 1) *
            scale.clamp(.0625, 16),
      'text' => textRows * rowHeight * scale,
      _ => scale,
    };
    double reservedHeight = height;
    if (kind == 'entity') {
      final String entity = (source as Map)['entity'].toString();
      final double width = entityWidth?.call(entity) ?? 0;
      final double depth = entityDepth?.call(entity) ?? width;
      reservedHeight = math.sqrt(
        height * height +
            (width * width + depth * depth) *
                math.pow(scale.clamp(.0625, 16), 2),
      );
    }
    final int rows = kind != 'text'
        ? math.max(1, (reservedHeight / rowHeight).ceil())
        : scale == 1
        ? textRows
        : math.max(1, (textRows * scale - 1e-9).ceil());
    totalRows += rows;
    measured.add((source: source, kind: kind, rows: rows, height: height));
  }
  double offset = totalRows * rowHeight;
  return <HologramPreviewLine>[
    for (final ({Object? source, String kind, int rows, double height}) line
        in measured)
      (() {
        final double reserved = line.rows * rowHeight;
        offset -= reserved / 2;
        final HologramPreviewLine result = HologramPreviewLine(
          source: line.source,
          kind: line.kind,
          rows: line.rows,
          height: line.height,
          centerY: offset,
        );
        offset -= reserved / 2;
        return result;
      })(),
  ];
}

/// The rows of the hologram's main text display. Gloss joins the unscaled text
/// lines into one `TextDisplay`, with blank rows where an object or a scaled
/// line stands (`PersistentHologram.buildLineSet`), so a colour or format runs
/// on into the next row until a colour code or `&r` changes it.
List<GlossLineRender> hologramRenderedLines(
  GlossHologramDoc doc, {
  GlossAnimationResolver animations = const GlossNoAnimations(),
  GlossEmojiResolver emoji = const GlossNoEmoji(),
  int nowMs = 0,
  double Function(String entity)? entityHeight,
  double Function(String entity)? entityWidth,
}) {
  final List<String> rows = <String>[
    for (final HologramPreviewLine line in hologramPreviewLines(
      doc,
      nowMs: nowMs,
      entityHeight: entityHeight,
      entityWidth: entityWidth,
    ))
      if (line.isText && !line.isScaledText)
        glossHologramLineText(line.source)
      else
        for (int row = 0; row < line.rows; row++) '',
  ];
  if (rows.isEmpty) return const <GlossLineRender>[];
  return glossDisplayLines(
    renderGlossLine(
      rows.join('\n'),
      animations: animations,
      emoji: emoji,
      nowMs: nowMs,
      richText: true,
    ),
  );
}
