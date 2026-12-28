import '../../l10n/hui_localizations.dart';
import '../../logic/canvas_tags.dart';
import '../../logic/viewport_math.dart';
import '../../model/vec3.dart';
import '../../stage/brush.dart';
import '../../stage/stage_palette.dart';
import '../../state/editor_store.dart' show HuiBackdropMode;

/// Why a menu at `y 1.7` reads at the height of the face.
const double playerEyeHeight = 1.62;

/// The size of the small texts that stand on the canvas.
const double tagFontPx = 10.5;
const double tagHeightPx = tagFontPx + 8;

/// What lies behind the world where that has no sky.
void paintBackdrop(Brush brush, HuiBackdropMode mode) {
  switch (mode) {
    case HuiBackdropMode.sky:
      return;
    case HuiBackdropMode.dark:
      brush.fillAll(brush.palette.background);
    case HuiBackdropMode.checker:
      _checker(brush);
  }
}

/// The squares of an empty layer, for a text whose colour has to be judged.
void _checker(Brush brush) {
  const double side = 12;
  final bool dark = brush.palette.dark;
  brush
    ..save()
    ..fillAll(dark ? '#33363b' : '#ffffff')
    ..fill = dark ? '#2a2d31' : '#e4e6e8';
  for (double y = 0; y < brush.heightPx; y += side) {
    final double from = (y / side).round().isEven ? 0 : side;
    for (double x = from; x < brush.widthPx; x += side * 2) {
      brush.fillRectPx(x, y, side, side);
    }
  }
  brush.restore();
}

/// The grid in blocks with lines in between where there is room, and its
/// numbers along the edges.
void paintGrid(Brush brush) {
  final StagePalette palette = brush.palette;
  final WorldBounds view = brush.viewport.visibleWorld;
  final double block = brush.px(1);
  final double step = block >= 26
      ? 1
      : block >= 6
      ? 5
      : 25;
  brush
    ..save()
    ..dash(const <double>[])
    ..lineWidth = 1;
  if (brush.px(0.25) >= 13) {
    brush.stroke = palette.gridMinor;
    _rules(brush, view, 0.25);
  }
  brush.stroke = palette.gridMajor;
  _rules(brush, view, step);
  brush
    ..stroke = palette.axis
    ..lineWidth = 1.4
    ..verticalRule(0)
    ..restore();
  if (brush.px(step) >= 46) _rulers(brush, view, step);
}

/// More lines than this are no grid any more.
const int _mostRules = 400;
const int _mostNumbers = 120;

void _rules(Brush brush, WorldBounds view, double step) {
  void lines(double from, double to, void Function(double at) draw) {
    final int first = (from / step).floor(), last = (to / step).ceil();
    if (last - first > _mostRules) return;
    for (int index = first; index <= last; index++) {
      draw(index * step);
    }
  }

  lines(view.minX, view.maxX, brush.verticalRule);
  lines(view.minY, view.maxY, brush.horizontalRule);
}

void _rulers(Brush brush, WorldBounds view, double step) {
  void numbers(double from, double to, void Function(double at) draw) {
    final int first = (from / step).floor(), last = (to / step).ceil();
    if (last - first > _mostNumbers) return;
    for (int index = first; index <= last; index++) {
      if (index != 0) draw(index * step);
    }
  }

  brush
    ..save()
    ..setUiFont(10)
    ..fill = brush.palette.labelMuted
    ..textBaseline = BrushBaseline.middle
    ..textAlign = BrushAlign.left;
  numbers(
    view.minY,
    view.maxY,
    (double at) => brush.fillTextPx(_signed(at), 6, brush.sy(at)),
  );
  brush.textAlign = BrushAlign.center;
  numbers(
    view.minX,
    view.maxX,
    (double at) =>
        brush.fillTextPx(_signed(at), brush.sx(at), brush.heightPx - 12),
  );
  brush.restore();
}

String _signed(double value) {
  final String text = value.abs() >= 1 && value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);
  return value > 0 ? '+$text' : text;
}

/// Where the player stands and how high he looks from. Answers where the tags
/// are.
List<TagBox> paintHeights(Brush brush) {
  final StagePalette palette = brush.palette;
  brush
    ..save()
    ..dash(const <double>[])
    ..stroke = palette.ground
    ..lineWidth = 1.8
    ..horizontalRule(0)
    ..dash(const <double>[6, 5])
    ..stroke = palette.eyeLine
    ..lineWidth = 1.2
    ..horizontalRule(playerEyeHeight)
    ..restore();
  final double right = brush.widthPx - 10;
  TagBox tag(String text, double middle) {
    final double width = brush.chip(
      text,
      right,
      middle,
      color: palette.label,
      alignRight: true,
    );
    return TagBox(
      left: right - width,
      top: middle - tagHeightPx / 2,
      width: width,
      height: tagHeightPx,
      pinned: true,
    );
  }

  return <TagBox>[
    tag(
      huiText('eye {height}', <String, Object?>{'height': '$playerEyeHeight'}),
      brush.sy(playerEyeHeight) - 11,
    ),
    tag(huiText('y 0, feet'), brush.sy(0) + 12),
  ];
}

/// The middle of the menu. Its tag takes the first corner beside the mark
/// where it covers none of [taken], and is left out when there is none. Answers
/// where the tag stands.
TagBox? paintMenuCentre(
  Brush brush,
  Vec3 offset, {
  required bool tagged,
  required List<TagBox> Function() taken,
}) {
  final StagePalette palette = brush.palette;
  brush
    ..save()
    ..dash(const <double>[])
    ..stroke = palette.menuCenter
    ..lineWidth = 1.4
    ..crosshair(offset.x, offset.y, 9)
    ..ring(offset.x, offset.y, 4.5)
    ..restore();
  if (!tagged) return null;
  final String text = huiText('menu center');
  brush
    ..save()
    ..setUiFont(tagFontPx, bold: true);
  final double width = brush.measure(text) + 10;
  brush.restore();
  final double x = brush.sx(offset.x), y = brush.sy(offset.y);
  final List<(double, double, bool)> corners = <(double, double, bool)>[
    (x + 12, y - 12, false),
    (x + 12, y + 12, false),
    (x - 12, y - 12, true),
    (x - 12, y + 12, true),
  ];
  final List<TagBox> spots = <TagBox>[
    for (final (double left, double middle, bool before) in corners)
      TagBox(
        left: before ? left - width : left,
        top: middle - tagHeightPx / 2,
        width: width,
        height: tagHeightPx,
        pinned: true,
      ),
  ];
  final int? free = clearSpot(spots, taken());
  if (free == null) return null;
  final (double left, double middle, bool before) = corners[free];
  brush.chip(text, left, middle, color: palette.menuCenter, alignRight: before);
  return spots[free];
}
