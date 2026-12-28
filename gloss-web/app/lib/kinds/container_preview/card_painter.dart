import 'dart:math' as math;

import 'package:block_stage/block_stage.dart' show FigurePart;

import '../../logic/cards/card_particles.dart';
import '../../logic/color_value.dart';
import '../../logic/gloss_particle_preview.dart';
import '../../logic/gloss_show.dart' show glossShowMatches;
import '../../logic/mc_text.dart';
import '../../logic/preview_card_edit.dart';
import '../../logic/preview_card_scene.dart';
import '../../logic/preview_sim.dart';
import '../../mc/assets/mc_display_pose.dart';
import '../../model/gloss_hologram_box.dart';
import '../../model/hui_icons.dart';
import '../../model/particle_layer.dart';
import '../../model/vec3.dart';
import '../../stage/brush.dart';
import '../../stage/playback.dart' show millisecondsPerTick;
import '../../stage/stage_pictures.dart';
import '../../stage/text_painter.dart';
import '../../stage/world_pack.dart';
import 'card_edges.dart';
import 'flat_item.dart';

/// Half the side of a grip.
const double cardGripPx = 4;

/// The grid counts in pixels of the card: 8 is half a slot, 24 three of them.
const int _gridMinor = 8;
const int _gridMajor = 24;

/// Below this zoom the lines are closer than what they measure.
const int _gridFromZoom = 3;

/// The pixels of the card in one block, as the plugin scales it.
const double _pixelsPerBlock = 160;

/// What the editor draws over the card itself.
final class CardMarks {
  const CardMarks({
    this.grid = false,
    this.selected,
    this.hovered,
    this.grips = const <PreviewHandleSpot>[],
    this.edge,
    this.slots = false,
  });

  final bool grid;

  /// An element. Every box that it draws gets the frame, so a repeated one
  /// reads as the one thing that it is.
  final int? selected;

  /// A box of the scene.
  final int? hovered;
  final List<PreviewHandleSpot> grips;

  /// A line of the frame that can be dragged.
  final CardEdge? edge;

  /// Whether every empty slot is marked, and not only those of [selected].
  final bool slots;
}

/// Draws one frame of a card.
final class CardPainter {
  CardPainter(this.pictures, this.pack);

  final StagePictures pictures;

  /// The models of the items.
  final WorldPack pack;
  final McFontMetrics _font = McFontMetrics();

  /// The width of every label in pixels of the card, 0 for anything else. The
  /// document does not say how wide a text is, so the last paint does.
  List<double> labelWidths = const <double>[];

  void paint(
    Brush brush, {
    required PreviewCardView view,
    required PreviewCardScene scene,
    required String? Function(String material) textureFor,
    CardMarks marks = const CardMarks(),
    int tick = 0,
  }) {
    if (marks.grid) _grid(brush, view);
    final List<double> widths = List<double>.filled(scene.items.length, 0);
    _particles(brush, view, scene, tick, behind: true);
    for (final int index in previewPaintOrder(scene)) {
      final CardItem item = scene.items[index];
      brush.save();
      if (item is! CardSlot) _style(brush, view, item.x, item.y, item.style);
      switch (item) {
        case CardPanel():
          _box(brush, view, item, item.width, item.height, item.color);
        case CardCell():
          _box(brush, view, item, item.size, item.size, item.color);
        case CardSlot():
          _slot(brush, view, item, textureFor, tick);
        case CardLabel():
          widths[index] = _label(brush, view, item, tick);
      }
      brush.restore();
    }
    _particles(brush, view, scene, tick, behind: false);
    labelWidths = widths;
    _marks(brush, view, scene, marks);
  }

  // --- the card -----------------------------------------------------------------

  void _style(
    Brush brush,
    PreviewCardView view,
    int x,
    int y,
    HuiIconStyle? style,
  ) {
    if (style == null) return;
    final double middleX = view.toScreenX(x), middleY = view.toScreenY(y);
    brush
      ..translate(middleX, middleY)
      ..scale(style.scaleX, style.scaleY)
      ..translate(-middleX, -middleY)
      ..alpha = style.textOpacity.clamp(0, 255) / 255;
  }

  static double _pixel(PreviewCardView view) => view.zoom.toDouble();

  void _box(
    Brush brush,
    PreviewCardView view,
    CardItem item,
    int width,
    int height,
    int color,
  ) {
    if (width <= 0 || height <= 0 || _alphaOf(color) == 0) return;
    brush
      ..fill = cardColor(color)
      ..fillRectPx(
        view.toScreenX(item.x - width / 2),
        view.toScreenY(item.y + height / 2),
        width * _pixel(view),
        height * _pixel(view),
      );
  }

  void _slot(
    Brush brush,
    PreviewCardView view,
    CardSlot slot,
    String? Function(String material) textureFor,
    int tick,
  ) {
    brush.save();
    _style(brush, view, slot.x, slot.y, slot.wellStyle);
    _box(brush, view, slot, slot.size, slot.size, slot.wellColor);
    brush.restore();
    final SimSlotItem? item = slot.item;
    if (item == null || item.isEmpty) return;
    final double size = _itemPx * _pixel(view);
    brush.save();
    _style(brush, view, slot.x, slot.y, slot.style);
    final double x = view.toScreenX(slot.x), y = view.toScreenY(slot.y);
    final List<FigurePart> model = pack.models.item(
      item.material,
      pose: McDisplayPose.fixed,
    );
    if (model.isNotEmpty) {
      final Map<String, String> textures =
          pack.index?.textures ?? const <String, String>{};
      paintFlat(
        brush,
        pictures,
        model,
        addressOf: (String name) => textures[name] ?? name,
        x: x,
        y: y,
        size: size,
      );
    } else {
      _picture(brush, item.material, textureFor, x, y, size);
    }
    brush.restore();
    if (item.count <= 1) return;
    brush.save();
    _style(brush, view, slot.x, slot.y, slot.wellStyle);
    final TextPen pen = TextPen(brush, _font, _pixel(view));
    final McSpan count = McSpan(
      text: '${item.count}',
      rgb: 0xFFFFFF,
      bold: true,
    );
    final double wide = pen.widthOf(count);
    _run(
      pen,
      count,
      x: view.toScreenX(slot.x + slot.size / 2 - 4) - wide / 2,
      baseline: _baselineOf(view, slot.y - slot.size / 2 + 4.5),
      width: wide,
      tick: tick,
      shadow: slot.wellStyle?.shadow ?? false,
    );
    brush.restore();
  }

  /// How large the server makes an item, in pixels of the card.
  static const double _itemPx = 15;

  /// The picture of the catalog, or the letters of an item without any.
  void _picture(
    Brush brush,
    String material,
    String? Function(String material) textureFor,
    double x,
    double y,
    double size,
  ) {
    final String? texture = textureFor(material.toLowerCase());
    final StagePicture? picture = texture == null ? null : pictures.of(texture);
    final double left = x - size / 2, top = y - size / 2;
    if (picture != null) {
      brush
        ..smoothing = false
        ..image(picture, left, top, size, size);
      return;
    }
    if (size < 18 || texture != null && !pictures.failed(texture)) return;
    brush
      ..fill = brush.palette.labelBackground
      ..fillRectPx(left, top, size, size)
      ..setUiFont(math.min(11, size / 3.4), bold: true)
      ..textAlign = BrushAlign.center
      ..textBaseline = BrushBaseline.middle
      ..fill = brush.palette.label
      ..fillTextPx(itemInitials(material), x, y);
  }

  /// The client draws the shadow of a letter one pixel aside in a quarter of
  /// its colour.
  static void _run(
    TextPen pen,
    McSpan span, {
    required double x,
    required double baseline,
    required double width,
    required int tick,
    required bool shadow,
  }) {
    if (shadow) {
      pen.run(
        span,
        x: x + pen.pixel,
        baseline: baseline + pen.pixel,
        width: width,
        tick: tick,
        color: (span.color & 0xFCFCFC) >> 2,
      );
    }
    pen.run(span, x: x, baseline: baseline, width: width, tick: tick);
  }

  /// The foot of the letters of a line whose middle is at [y].
  static double _baselineOf(PreviewCardView view, double y) =>
      view.toScreenY(y) + huiBaselineOffsetPixels * _pixel(view);

  /// Draws the lines of a label around its place and answers how wide they
  /// are. One pixel of the game font is one pixel of the card.
  double _label(Brush brush, PreviewCardView view, CardLabel label, int tick) {
    if (label.text.isEmpty) return 0;
    final double pixel = _pixel(view);
    final TextPen pen = TextPen(brush, _font, pixel);
    final List<List<McSpan>> lines = previewLabelLines(label);
    final List<List<double>> advances = <List<double>>[
      for (final List<McSpan> line in lines)
        <double>[for (final McSpan span in line) pen.widthOf(span)],
    ];
    final List<double> widths = <double>[
      for (final List<double> line in advances)
        line.fold<double>(0, (double sum, double one) => sum + one),
    ];
    final double width = widths.fold<double>(0, math.max);
    final double height = lines.length * previewLabelLineHeightPx * pixel;
    final double left = view.toScreenX(label.x) - width / 2;
    final double top = view.toScreenY(label.y) - height / 2;
    brush
      ..save()
      ..textAlign = BrushAlign.left
      ..textBaseline = BrushBaseline.alphabetic;
    _labelBox(brush, label.box, left, top, width, height, pixel);
    if (_alphaOf(label.background) != 0) {
      brush
        ..fill = cardColor(label.background)
        ..fillRectPx(left - pixel, top, width + pixel * 2, height);
    }
    for (final (int index, List<McSpan> line) in lines.indexed) {
      double x =
          left +
          switch (label.style?.textAlignment) {
            'left' => 0.0,
            'right' => width - widths[index],
            _ => (width - widths[index]) / 2,
          };
      final double baseline =
          top +
          (index * previewLabelLineHeightPx +
                  previewLabelLineHeightPx / 2 +
                  huiBaselineOffsetPixels) *
              pixel;
      for (final (int run, McSpan span) in line.indexed) {
        final double advance = advances[index][run];
        _run(
          pen,
          span,
          x: x,
          baseline: baseline,
          width: advance,
          tick: tick,
          shadow: label.style?.shadow ?? false,
        );
        x += advance;
      }
    }
    brush.restore();
    return width / pixel;
  }

  void _labelBox(
    Brush brush,
    GlossHologramBox? box,
    double left,
    double top,
    double width,
    double height,
    double pixel,
  ) {
    if (box == null || !box.enabled) return;
    final double padding = box.padding.clamp(0, 64) * pixel;
    final double border = box.borderWidth.clamp(0, 16) * pixel;
    final double x = left - padding, y = top - padding;
    final double across = width + padding * 2, down = height + padding * 2;
    brush
      ..fill = huiParseHexColor(box.backgroundArgb)?.css ?? 'transparent'
      ..fillRectPx(x, y, across, down)
      ..fill = huiParseHexColor(box.borderArgb)?.css ?? 'transparent'
      ..fillRectPx(x - border, y - border, across + border * 2, border)
      ..fillRectPx(x - border, y + down, across + border * 2, border)
      ..fillRectPx(x - border, y, border, down)
      ..fillRectPx(x + across, y, border, down);
  }

  // --- particles ----------------------------------------------------------------

  void _particles(
    Brush brush,
    PreviewCardView view,
    PreviewCardScene scene,
    int tick, {
    required bool behind,
  }) {
    if (scene.particleLayers.isEmpty) return;
    brush
      ..save()
      ..alpha = behind ? 0.62 : 0.9;
    for (final GlossParticleLayer layer in scene.particleLayers) {
      if ((layer.placement.layer == 'behind') != behind ||
          !glossShowMatches(layer.show, nowMs: tick * millisecondsPerTick)) {
        continue;
      }
      _dots(
        brush,
        view,
        layer,
        cardParticleTargets(scene, layer, pixel: 1 / _pixelsPerBlock),
        tick,
      );
    }
    brush.restore();
  }

  /// Where a layer spawns, in its colour.
  void _dots(
    Brush brush,
    PreviewCardView view,
    GlossParticleLayer layer,
    List<GlossParticleRect> targets,
    int tick,
  ) {
    if (layer.target.scope != 'local' && targets.isEmpty) return;
    final double blocks = _pixelsPerBlock * view.zoom;
    final double size = ((layer.particle.size ?? 1) * 3.4).clamp(2.4, 8);
    final String? colour = layer.particle.color;
    brush.fill = colour != null && huiParseHexColor(colour) != null
        ? colour
        : '#8bd5ff';
    for (final Vec3 point in glossParticlePreviewPoints(layer, targets, tick)) {
      brush.circlePx(
        view.originX + (point.x + layer.placement.offset.x) * blocks,
        view.originY - (point.y + layer.placement.offset.y) * blocks,
        size / 2,
      );
    }
  }

  // --- what the editor adds -----------------------------------------------------

  void _grid(Brush brush, PreviewCardView view) {
    if (view.zoom < _gridFromZoom) return;
    brush
      ..save()
      ..lineWidth = 1
      ..stroke = brush.palette.gridMinor;
    _lines(brush, view, _gridMinor);
    brush.stroke = brush.palette.gridMajor;
    _lines(brush, view, _gridMajor);
    final double x = _crisp(view.originX), y = _crisp(view.originY);
    brush
      ..stroke = brush.palette.axis
      ..linePx(x, 0, x, view.heightPx)
      ..linePx(0, y, view.widthPx, y)
      ..restore();
  }

  static void _lines(Brush brush, PreviewCardView view, int every) {
    final double step = every * _pixel(view);
    for (double x = view.originX % step; x < view.widthPx; x += step) {
      brush.linePx(_crisp(x), 0, _crisp(x), view.heightPx);
    }
    for (double y = view.originY % step; y < view.heightPx; y += step) {
      brush.linePx(0, _crisp(y), view.widthPx, _crisp(y));
    }
  }

  void _marks(
    Brush brush,
    PreviewCardView view,
    PreviewCardScene scene,
    CardMarks marks,
  ) {
    PreviewBox boxOf(int index) => previewItemBox(
      scene.items[index],
      labelWidth: labelWidths[index] > 0 ? labelWidths[index] : null,
    );
    final int? hovered = marks.hovered;
    if (hovered != null &&
        hovered < scene.items.length &&
        previewElementIndexOf(scene, hovered) != marks.selected) {
      brush
        ..save()
        ..lineWidth = 1
        ..alpha = 0.7
        ..stroke = brush.palette.label;
      _frame(brush, view, boxOf(hovered));
      brush.restore();
    }
    final int? selected = marks.selected;
    for (final (int index, CardItem item) in scene.items.indexed) {
      if (item is! CardSlot || !(item.item?.isEmpty ?? true)) continue;
      if (!marks.slots && previewElementIndexOf(scene, index) != selected) {
        continue;
      }
      _emptySlot(brush, view, item);
    }
    if (marks.edge case final CardEdge edge) _edge(brush, view, edge);
    if (selected == null) return;
    brush
      ..save()
      ..dash(const <double>[6, 4])
      ..lineWidth = 1.6
      ..stroke = brush.palette.selection;
    for (final int index in previewItemsForElement(scene, selected)) {
      _frame(brush, view, boxOf(index));
    }
    brush
      ..dash(const <double>[])
      ..lineWidth = 1.5
      ..fill = brush.palette.background;
    for (final PreviewHandleSpot grip in marks.grips) {
      final double x = view.toScreenX(grip.x) - cardGripPx;
      final double y = view.toScreenY(grip.y) - cardGripPx;
      brush
        ..fillRectPx(x, y, cardGripPx * 2, cardGripPx * 2)
        ..strokeRectPx(x, y, cardGripPx * 2, cardGripPx * 2);
    }
    brush.restore();
  }

  static void _emptySlot(Brush brush, PreviewCardView view, CardSlot slot) {
    final double size = slot.size * _pixel(view);
    if (size < 10) return;
    brush
      ..save()
      ..alpha = 0.5
      ..lineWidth = 1
      ..stroke = brush.palette.placeholder
      ..strokeRectPx(
        view.toScreenX(slot.x - slot.size / 2) + 2.5,
        view.toScreenY(slot.y + slot.size / 2) + 2.5,
        size - 5,
        size - 5,
      )
      ..restore();
  }

  static void _edge(Brush brush, PreviewCardView view, CardEdge edge) {
    brush
      ..save()
      ..lineWidth = 2
      ..stroke = brush.palette.selection
      ..linePx(
        view.toScreenX(edge.x),
        view.toScreenY(edge.y),
        view.toScreenX(edge.acrossTo ?? edge.x),
        view.toScreenY(edge.upTo ?? edge.y),
      )
      ..restore();
  }

  static void _frame(Brush brush, PreviewCardView view, PreviewBox box) {
    final double left = _crisp(view.toScreenX(box.left)) - 1;
    final double top = _crisp(view.toScreenY(box.top)) - 1;
    brush.strokeRectPx(
      left,
      top,
      _crisp(view.toScreenX(box.right)) + 1 - left,
      _crisp(view.toScreenY(box.bottom)) + 1 - top,
    );
  }

  static double _crisp(double value) => value.roundToDouble() + 0.5;
}

/// `GSG` for a green stained glass, for an item without a picture. Two
/// letters of a name of one word.
String itemInitials(String material) {
  final String name = material.split(':').last;
  final List<String> words = <String>[
    for (final String word in name.split('_'))
      if (word.isNotEmpty) word,
  ];
  if (words.isEmpty) return '?';
  if (words.length == 1) {
    return words.single
        .substring(0, math.min(2, words.single.length))
        .toUpperCase();
  }
  return words.take(3).map((String word) => word[0]).join().toUpperCase();
}

/// An unsigned colour of the card for a [Brush]. The page has no shifts for
/// 32 bits without a sign, so it divides.
String cardColor(int argb) =>
    'rgba(${(argb ~/ 0x10000) % 256}, ${(argb ~/ 0x100) % 256}, '
    '${argb % 256}, ${(_alphaOf(argb) / 255).toStringAsFixed(3)})';

int _alphaOf(int argb) => (argb ~/ 0x1000000) % 256;
