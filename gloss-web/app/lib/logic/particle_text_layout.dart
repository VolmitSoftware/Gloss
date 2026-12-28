part of 'gloss_particle_preview.dart';

/// A pixel of a text display in blocks, and the pixels of a row.
final double displayPixel = javaFloat(0.025);
const int displayRowPixels = 10;

final class GlossParticleRect {
  const GlossParticleRect({
    required this.x,
    required this.y,
    required this.z,
    required this.width,
    required this.height,
    required this.depth,
  });

  const GlossParticleRect.plane(double width, double height)
    : this(x: 0, y: 0, z: 0, width: width, height: height, depth: 0);

  final double x;
  final double y;
  final double z;
  final double width;
  final double height;
  final double depth;

  GlossParticleRect translate(double dx, double dy, double dz) =>
      GlossParticleRect(
        x: x + dx,
        y: y + dy,
        z: z + dz,
        width: width,
        height: height,
        depth: depth,
      );
}

enum ParticleTextAlign { center, left, right }

typedef _Draft = ({int sourceIndex, int line, int column, int width});
typedef _Cell = ({int sourceIndex, GlossParticleRect bounds});
typedef _Layout = ({
  List<_Cell> cells,
  GlossParticleRect bounds,
  int lineCount,
  double lineHeight,
});

/// How a display breaks and aligns its text.
final class ParticleTextStyle {
  const ParticleTextStyle({
    this.lineWidth = 16384,
    this.align = ParticleTextAlign.center,
  });

  factory ParticleTextStyle.of({int? lineWidth, String? alignment}) =>
      ParticleTextStyle(
        lineWidth: lineWidth ?? 16384,
        align: switch (alignment?.toLowerCase()) {
          'left' => ParticleTextAlign.left,
          'right' => ParticleTextAlign.right,
          _ => ParticleTextAlign.center,
        },
      );

  final int lineWidth;
  final ParticleTextAlign align;
}

GlossParticleRect glossParticleTextBounds(
  String rendered,
  double scale, {
  ParticleTextStyle style = const ParticleTextStyle(),
}) => _layout(rendered, scale, style).bounds;

List<GlossParticleRect> glossParticleLineBounds(
  String rendered,
  double scale, {
  ParticleTextStyle style = const ParticleTextStyle(),
}) {
  final _Layout layout = _layout(rendered, scale, style);
  final List<GlossParticleRect> lines = <GlossParticleRect>[];
  for (int line = 0; line < layout.lineCount; line++) {
    double low = double.infinity, high = double.negativeInfinity;
    final double y =
        layout.bounds.height / 2 - (line + 0.5) * layout.lineHeight;
    for (final _Cell cell in layout.cells) {
      if ((cell.bounds.y - y).abs() > 1e-9) continue;
      low = math.min(low, cell.bounds.x - cell.bounds.width / 2);
      high = math.max(high, cell.bounds.x + cell.bounds.width / 2);
    }
    final double width = low == double.infinity ? 0 : high - low;
    lines.add(
      GlossParticleRect(
        x: width == 0 ? 0 : (low + high) / 2,
        y: y,
        z: 0,
        width: width,
        height: layout.lineHeight,
        depth: 0,
      ),
    );
  }
  return lines;
}

List<GlossParticleRect> glossParticleSpanBounds(
  GlossParticleTextRendered rendered,
  String spanName,
  double scale, {
  required bool perLetter,
  ParticleTextStyle style = const ParticleTextStyle(),
}) {
  final List<GlossParticleTextSpan> spans = rendered.named(spanName);
  if (spans.isEmpty) return const <GlossParticleRect>[];
  final _Layout layout = _layout(rendered.text, scale, style);
  final List<GlossParticleRect> bounds = <GlossParticleRect>[];
  for (final GlossParticleTextSpan span in spans) {
    final List<GlossParticleRect> cells = <GlossParticleRect>[
      for (final _Cell cell in layout.cells)
        if (cell.sourceIndex >= span.start && cell.sourceIndex < span.end)
          cell.bounds,
    ];
    if (perLetter) {
      bounds.addAll(cells);
    } else if (cells.isNotEmpty) {
      bounds.add(_union(cells));
    }
  }
  return bounds;
}

_Layout _layout(String rendered, double scale, ParticleTextStyle style) {
  final double safeScale = scale.isFinite ? math.max(0, scale) : 1;
  final double pixel = displayPixel * safeScale;
  final double lineHeight = displayRowPixels * displayPixel * safeScale;
  final List<_Draft> drafts = <_Draft>[];
  final List<int> lineWidths = <int>[];
  int column = 0, lineStart = 0, lastSpace = -1, index = 0;
  bool bold = false;

  void breakLine() {
    lineWidths.add(column);
    column = 0;
    lineStart = drafts.length;
    lastSpace = -1;
  }

  // The space that a line breaks at is dropped, and what follows moves down.
  void breakAtSpace() {
    final _Draft space = drafts.removeAt(lastSpace);
    final int next = space.column + space.width;
    lineWidths.add(space.column);
    for (int cell = lastSpace; cell < drafts.length; cell++) {
      final _Draft moved = drafts[cell];
      drafts[cell] = (
        sourceIndex: moved.sourceIndex,
        line: lineWidths.length,
        column: moved.column - next,
        width: moved.width,
      );
    }
    column -= next;
    lineStart = lastSpace;
    lastSpace = -1;
  }

  while (index < rendered.length) {
    final int value = rendered.codeUnitAt(index);
    final String? code = _legacyCode(rendered, index);
    if (code != null) {
      if (code == 'l') {
        bold = true;
      } else if ('0123456789abcdefrx'.contains(code)) {
        bold = false;
      }
      index += code == 'x' && index + 13 < rendered.length ? 14 : 2;
      continue;
    }
    if (_isLineBreak(value)) {
      breakLine();
      final bool pair =
          value == 0x0d &&
          index + 1 < rendered.length &&
          rendered.codeUnitAt(index + 1) == 0x0a;
      index += pair ? 2 : 1;
      continue;
    }
    if (!_isControl(value)) {
      final int advance = mapLetterAdvance(value, bold: bold);
      if (column > 0 && column + advance > style.lineWidth) {
        lastSpace >= lineStart ? breakAtSpace() : breakLine();
        if (value == 0x20) {
          index++;
          continue;
        }
      }
      if (value == 0x20) lastSpace = drafts.length;
      drafts.add((
        sourceIndex: index,
        line: lineWidths.length,
        column: column,
        width: advance,
      ));
      column += advance;
    }
    index++;
  }
  lineWidths.add(column);

  final int lineCount = lineWidths.length;
  final double widest = lineWidths.reduce(math.max) * pixel;
  double startOf(int line) => switch (style.align) {
    ParticleTextAlign.center => -lineWidths[line] * pixel / 2,
    ParticleTextAlign.left => -widest / 2,
    ParticleTextAlign.right => widest / 2 - lineWidths[line] * pixel,
  };
  return (
    cells: <_Cell>[
      for (final _Draft draft in drafts)
        (
          sourceIndex: draft.sourceIndex,
          bounds: GlossParticleRect(
            x:
                startOf(draft.line) +
                pixel * (1 + draft.column + draft.width / 2),
            y: lineCount * lineHeight / 2 - (draft.line + 0.5) * lineHeight,
            z: 0,
            width: draft.width * pixel,
            height: lineHeight,
            depth: 0,
          ),
        ),
    ],
    bounds: GlossParticleRect(
      x: pixel / 2,
      y: 0,
      z: 0,
      width: widest + pixel,
      height: lineCount * lineHeight,
      depth: 0,
    ),
    lineCount: lineCount,
    lineHeight: lineHeight,
  );
}

String? _legacyCode(String text, int index) {
  final int marker = text.codeUnitAt(index);
  if (marker != 0xa7 && marker != 0x26 || index + 1 >= text.length) return null;
  final String code = text[index + 1].toLowerCase();
  return '0123456789abcdefklmnorx'.contains(code) ? code : null;
}

bool _isLineBreak(int value) =>
    value == 0x0a || value == 0x0d || value == 0x2028 || value == 0x2029;

bool _isControl(int value) => value <= 0x1f || value >= 0x7f && value <= 0x9f;

GlossParticleRect _union(List<GlossParticleRect> boxes) {
  double left = double.infinity, bottom = double.infinity;
  double right = double.negativeInfinity, top = double.negativeInfinity;
  for (final GlossParticleRect box in boxes) {
    left = math.min(left, box.x - box.width / 2);
    bottom = math.min(bottom, box.y - box.height / 2);
    right = math.max(right, box.x + box.width / 2);
    top = math.max(top, box.y + box.height / 2);
  }
  return GlossParticleRect(
    x: (left + right) / 2,
    y: (bottom + top) / 2,
    z: 0,
    width: right - left,
    height: top - bottom,
    depth: 0,
  );
}
