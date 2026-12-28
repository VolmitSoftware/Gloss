import 'dart:math' as math;

import '../../model/particle_layer.dart';
import '../canvas/particle_letters.dart';
import '../gloss_particle_preview.dart';
import '../gloss_particle_text.dart';
import '../preview_card_scene.dart';

/// What [layer] follows on a card, in blocks around its middle and with a
/// pixel of [pixel] blocks (`ContainerPreview.previewTargets`).
///
/// `element-3` is the fourth of the built things: those of the frame and every
/// turn of a repeat count as well.
List<GlossParticleRect> cardParticleTargets(
  PreviewCardScene scene,
  GlossParticleLayer layer, {
  required double pixel,
}) {
  final String scope = layer.target.scope;
  if (scope == 'projection') {
    final GlossParticleRect? all = _around(scene.items, pixel);
    return <GlossParticleRect>[?all];
  }
  return <GlossParticleRect>[
    for (final (int index, CardItem item) in scene.items.indexed)
      if (scope == 'component') ...<GlossParticleRect>[
        if (layer.target.component == 'element-$index') _bounds(item, pixel),
      ] else if (item is CardLabel)
        for (final GlossParticleRect target in _written(item, layer, pixel))
          target.translate(item.x * pixel, item.y * pixel, item.z * pixel),
  ];
}

/// A pixel of the font is one of the card (`baseTextScale`).
double _textScale(double pixel) => pixel * 40;

GlossParticleRect _bounds(CardItem item, double pixel) {
  final (double width, double height) = switch (item) {
    CardPanel() => (item.width * pixel, item.height * pixel),
    CardCell(:final int size) ||
    CardSlot(:final int size) => (size * pixel, size * pixel),
    CardLabel() => _sizeOf(item, pixel),
  };
  return GlossParticleRect(
    x: item.x * pixel,
    y: item.y * pixel,
    z: item.z * pixel,
    width: width,
    height: height,
    depth: pixel,
  );
}

GlossParticleTextRendered _lettersOf(CardLabel label) =>
    particleLetters(label.renderedText, label.particleSpans);

(double, double) _sizeOf(CardLabel label, double pixel) {
  final GlossParticleRect text = glossParticleTextBounds(
    _lettersOf(label).text,
    _textScale(pixel),
  );
  return (text.width, text.height);
}

GlossParticleRect? _around(List<CardItem> items, double pixel) {
  if (items.isEmpty) return null;
  double left = double.infinity, bottom = left, back = left;
  double right = double.negativeInfinity, top = right, front = right;
  for (final CardItem item in items) {
    final GlossParticleRect it = _bounds(item, pixel);
    left = math.min(left, it.x - it.width / 2);
    right = math.max(right, it.x + it.width / 2);
    bottom = math.min(bottom, it.y - it.height / 2);
    top = math.max(top, it.y + it.height / 2);
    back = math.min(back, it.z - it.depth / 2);
    front = math.max(front, it.z + it.depth / 2);
  }
  return GlossParticleRect(
    x: (left + right) / 2,
    y: (bottom + top) / 2,
    z: (back + front) / 2,
    width: right - left,
    height: top - bottom,
    depth: front - back,
  );
}

const Set<String> _perLetter = <String>{
  'letterBounds',
  'glyphOutline',
  'glyphFill',
};

List<GlossParticleRect> _written(
  CardLabel label,
  GlossParticleLayer layer,
  double pixel,
) {
  final double scale = _textScale(pixel);
  switch (layer.target.scope) {
    case 'label' || 'text':
      return <GlossParticleRect>[
        glossParticleTextBounds(_lettersOf(label).text, scale),
      ];
    case 'line':
      final List<GlossParticleRect> lines = glossParticleLineBounds(
        _lettersOf(label).text,
        scale,
      );
      final int at = (layer.target.line ?? 0) - 1;
      return at < 0 || at >= lines.length
          ? const <GlossParticleRect>[]
          : <GlossParticleRect>[lines[at]];
    case 'span':
      return glossParticleSpanBounds(
        _lettersOf(label),
        layer.target.name ?? '',
        scale,
        perLetter: _perLetter.contains(layer.geometry.type),
      );
  }
  return const <GlossParticleRect>[];
}
