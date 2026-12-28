import '../../l10n/words.dart';
import '../../logic/preview_card_scene.dart';
import '../../model/preview_doc.dart';

/// An inner line of the frame of a card that can be dragged, with the setting
/// that it stands for. Lengths are in pixels of the card, up is positive.
final class CardEdge {
  const CardEdge._(
    this.key,
    this.label,
    this._measure, {
    required this.now,
    required this.most,
    required this.x,
    required this.y,
    this.acrossTo,
    this.upTo,
  });

  /// Its name below `card`.
  final String key;
  final Words label;

  /// What the setting is at the moment, and the largest value of it.
  final int now, most;

  /// Where it begins. It runs to [acrossTo], or up to [upTo].
  final double x, y;
  final double? acrossTo, upTo;
  final double Function(double x, double y) _measure;

  bool get isUpright => upTo != null;

  /// The setting after a drag from one place to another.
  int dragged({
    required double fromX,
    required double fromY,
    required double x,
    required double y,
  }) => (now + _measure(x, y) - _measure(fromX, fromY))
      .round()
      .clamp(0, most)
      .toInt();

  /// How far a place is from it.
  double farFrom(double px, double py) {
    final double endX = acrossTo ?? x, endY = upTo ?? y;
    final double dx = px < x
        ? x - px
        : px > endX
        ? px - endX
        : 0;
    final double dy = py < y
        ? y - py
        : py > endY
        ? py - endY
        : 0;
    return dx > dy ? dx : dy;
  }
}

/// The lines of the frame that the server drew around [scene]. Empty for a card
/// without one.
List<CardEdge> cardEdges(PreviewCardScene scene, HuiPreviewCard? card) {
  if (card == null || scene.sources.firstOrNull != -1) {
    return const <CardEdge>[];
  }
  CardPanel? panel, bar;
  for (final (int index, CardItem item) in scene.items.indexed) {
    if (scene.sources[index] >= 0 || item is! CardPanel) continue;
    if (item.z == 1) panel = item;
    if (item.z == 3) bar = item;
  }
  if (panel == null || bar == null) return const <CardEdge>[];
  final double right = panel.x + panel.width / 2,
      left = panel.x - panel.width / 2;
  final double top = panel.y + panel.height / 2;
  final double bottom = panel.y - panel.height / 2;
  final double barBottom = top - bar.height;
  int side(int? value, int standard) =>
      (value ?? standard).clamp(0, 256).toInt();
  final int border = side(card.borderWidth, 3);
  return <CardEdge>[
    CardEdge._(
      'borderWidth',
      const Words('Border width'),
      (double x, double y) => -x,
      now: border,
      most: 256,
      x: left - border,
      y: bottom,
      upTo: top,
    ),
    CardEdge._(
      'minHalfWidth',
      const Words('Min half width'),
      (double x, double y) => x,
      now: panel.width ~/ 2,
      most: 2000,
      x: right,
      y: bottom,
      upTo: top,
    ),
    CardEdge._(
      'titleHeight',
      const Words('Title height'),
      (double x, double y) => y,
      now: bar.height,
      most: 256,
      x: left,
      y: top,
      acrossTo: right,
    ),
    CardEdge._(
      'titleGap',
      const Words('Title gap'),
      (double x, double y) => y,
      now: side(card.titleGap, 6),
      most: 256,
      x: left,
      y: barBottom,
      acrossTo: right,
    ),
    CardEdge._(
      'padding',
      const Words('Padding'),
      (double x, double y) => -y,
      now: side(card.padding, 7),
      most: 256,
      x: left,
      y: bottom,
      acrossTo: right,
    ),
  ];
}
