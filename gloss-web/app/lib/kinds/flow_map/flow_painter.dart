import 'dart:math' as math;

import '../../frame/document_words.dart';
import '../../l10n/hui_localizations.dart';
import '../../logic/workspace_flow_graph.dart';
import '../../stage/brush.dart';
import '../../stage/stage_pictures.dart';
import 'flow_board.dart';
import 'flow_camera.dart';
import 'flow_lines.dart';
import 'menu_stills.dart';

/// Smaller letters nobody reads. From there on a box has its name alone, which
/// keeps its size while the map gets smaller.
const double _readable = 7, _name = 11;

/// In a narrower box a name would be all ellipsis.
const double _narrowest = 28;

/// Draws the menus, their routes and the lines between them.
final class FlowPainter {
  const FlowPainter(this._stills, this._pictures);

  final MenuStills _stills;
  final StagePictures _pictures;

  void paint(
    Brush brush,
    FlowBoard board,
    FlowCamera camera, {
    String? selected,
    String? hovered,
    FlowLine? pointed,
  }) {
    brush
      ..fillAll(brush.palette.background)
      ..dash(const <double>[]);
    // The lines of the chosen menu lie over the others.
    for (final bool chosen in const <bool>[false, true]) {
      for (final FlowLine line in board.lines) {
        final bool own =
            line.key == pointed?.key ||
            selected != null &&
                (line.from.id == selected || line.to?.id == selected);
        if (own == chosen) {
          _line(brush, camera, line, chosen: chosen);
        }
      }
    }
    for (final FlowSink sink in board.sinks) {
      _sink(brush, camera, sink);
    }
    for (final FlowNode node in board.nodes) {
      if (_isInSight(brush, camera, node)) {
        _node(
          brush,
          camera,
          node,
          chosen: node.id == selected,
          hovered: node.id == hovered,
        );
      }
    }
    if (pointed != null) _words(brush, camera, pointed);
  }

  static bool _isInSight(Brush brush, FlowCamera camera, FlowNode node) =>
      camera.toScreenX(node.x + FlowNode.width) > -8 &&
      camera.toScreenX(node.x) < brush.widthPx + 8 &&
      camera.toScreenY(node.y + node.height) > -8 &&
      camera.toScreenY(node.y) < brush.heightPx + 8;

  // --- lines --------------------------------------------------------------------

  void _line(
    Brush brush,
    FlowCamera camera,
    FlowLine line, {
    required bool chosen,
  }) {
    final double scale = camera.view.scale;
    brush
      ..stroke = chosen ? brush.palette.selection : brush.palette.labelMuted
      ..lineWidth = chosen ? 2 : 1.25;
    double x = 0, y = 0;
    for (final (int index, FlowPoint point) in line.points.indexed) {
      final double nextX = camera.toScreenX(point.x);
      final double nextY = camera.toScreenY(point.y);
      if (index > 0) brush.linePx(x, y, nextX, nextY);
      x = nextX;
      y = nextY;
    }
    final double head = math.max(3, 6 * math.min(1, scale * 1.4));
    final double tail = line.forward ? x - head : x + head;
    brush
      ..linePx(x, y, tail, y - head * 0.7)
      ..linePx(x, y, tail, y + head * 0.7);
  }

  /// What leads along the line under the pointer. Its letters keep their size.
  void _words(Brush brush, FlowCamera camera, FlowLine line) {
    final List<String> words = <String>[
      for (final WorkspaceFlowEdge edge in line.routes.take(_mostWords))
        '${edge.componentId}: ${routeText(edge)}',
      if (line.routes.length > _mostWords)
        huiText('+{value} more', <String, Object?>{
          'value': line.routes.length - _mostWords,
        }),
    ];
    brush.setUiFont(_wordSize);
    final double width = math.min(
      320,
      words.map(brush.measure).reduce(math.max) + 16,
    );
    final double height = words.length * _wordLine + 8;
    final FlowPoint middle = line.points[line.points.length ~/ 2];
    double within(double at, double size, double room) =>
        math.max(4, math.min(at - size / 2, room - size - 4));
    final double x = within(camera.toScreenX(middle.x), width, brush.widthPx);
    final double y = within(camera.toScreenY(middle.y), height, brush.heightPx);
    _box(brush, x, y, width, height, radius: 6, chosen: true);
    for (final (int index, String each) in words.indexed) {
      _text(
        brush,
        each,
        x + 8,
        y + 4 + (index + .5) * _wordLine,
        size: _wordSize,
        color: brush.palette.label,
        width: width - 16,
      );
    }
  }

  static const int _mostWords = 6;
  static const double _wordSize = 12, _wordLine = 18;

  // --- boxes --------------------------------------------------------------------

  void _box(
    Brush brush,
    double x,
    double y,
    double width,
    double height, {
    required double radius,
    bool chosen = false,
    bool hovered = false,
  }) {
    brush
      ..fill = brush.palette.background
      ..roundedRectPx(x, y, width, height, radius)
      ..fill = hovered ? brush.palette.gridMajor : brush.palette.gridMinor
      ..roundedRectPx(x, y, width, height, radius)
      ..stroke = chosen ? brush.palette.selection : brush.palette.placeholder
      ..lineWidth = chosen ? 2 : 1
      ..roundedRectPx(x, y, width, height, radius, stroked: true);
  }

  void _sink(Brush brush, FlowCamera camera, FlowSink sink) {
    final double scale = camera.view.scale;
    final double x = camera.toScreenX(sink.x), y = camera.toScreenY(sink.y);
    _box(
      brush,
      x,
      y,
      FlowSink.width * scale,
      FlowSink.height * scale,
      radius: FlowSink.height / 2 * scale,
    );
    _alone(
      brush,
      sink.label,
      x,
      camera.toScreenY(sink.middle),
      width: FlowSink.width * scale,
      size: 12 * scale,
    );
  }

  void _node(
    Brush brush,
    FlowCamera camera,
    FlowNode node, {
    required bool chosen,
    required bool hovered,
  }) {
    final double scale = camera.view.scale;
    final double x = camera.toScreenX(node.x), y = camera.toScreenY(node.y);
    final double width = FlowNode.width * scale;
    _box(
      brush,
      x,
      y,
      width,
      node.height * scale,
      radius: 6 * scale,
      chosen: chosen,
      hovered: hovered,
    );
    if (11 * scale < _readable) {
      return _small(brush, node, x, y, width, node.height * scale);
    }
    final double left = x + 12 * scale;
    final double room = width - 24 * scale;
    final bool hasId = !sameWords(node.runtimeId, node.title);
    _text(
      brush,
      node.title,
      left,
      y + (hasId ? 17 : FlowNode.headHeight / 2) * scale,
      size: 13 * scale,
      color: brush.palette.label,
      width: room,
      bold: true,
    );
    if (hasId) {
      _text(
        brush,
        node.runtimeId,
        left,
        y + 34 * scale,
        size: 11 * scale,
        color: brush.palette.labelMuted,
        width: room,
      );
    }
    double line = y + FlowNode.headHeight * scale;
    _still(brush, node, x + 1, line, width - 2, FlowNode.stillHeight * scale);
    line += FlowNode.stillHeight * scale;
    if (node.marks.isNotEmpty) {
      _marks(brush, node, left, line + 9 * scale, room, scale);
      line += FlowNode.marksHeight * scale;
    }
    brush
      ..stroke = brush.palette.gridMajor
      ..lineWidth = 1
      ..linePx(x + scale, line, x + width - scale, line);
    line += 13 * scale;
    if (node.routes.isEmpty) {
      _text(
        brush,
        huiText('No navigation actions'),
        left,
        line,
        size: 11 * scale,
        color: brush.palette.labelMuted,
        width: room,
      );
      return;
    }
    for (final WorkspaceFlowEdge edge in node.routes.take(
      FlowNode.shownRoutes,
    )) {
      _route(brush, edge, left, line, room, scale);
      line += FlowNode.routeHeight * scale;
    }
    final int more = node.routes.length - FlowNode.shownRoutes;
    if (more > 0) {
      _text(
        brush,
        huiText('+{value} more', <String, Object?>{'value': more}),
        left,
        line,
        size: 11 * scale,
        color: brush.palette.labelMuted,
        width: room,
      );
    }
  }

  /// The name and under it the picture alone.
  void _small(
    Brush brush,
    FlowNode node,
    double x,
    double y,
    double width,
    double height,
  ) {
    final bool named = width >= _narrowest;
    final double top = named ? _name + 7 : 1;
    final double rest = height - top - 1;
    final bool shows = rest >= _narrowest / 2;
    _alone(
      brush,
      node.title,
      x,
      y + (shows ? top : height) / 2,
      width: width,
      size: _name,
      bold: true,
    );
    if (shows) _still(brush, node, x + 1, y + top, width - 2, rest);
  }

  /// The menu itself, on the ground that its letters are made for.
  void _still(
    Brush brush,
    FlowNode node,
    double x,
    double y,
    double width,
    double height,
  ) {
    brush
      ..fill = _ground
      ..fillRectPx(x, y, width, height);
    final MenuStill? still = _stills[node.id];
    final StagePicture? sheet = still == null
        ? null
        : _pictures.of(still.sheet);
    if (still == null || sheet == null) return;
    final double fit = math.min(
      width / MenuStills.width,
      height / MenuStills.height,
    );
    final double wide = MenuStills.width * fit, high = MenuStills.height * fit;
    brush.image(
      sheet,
      x + (width - wide) / 2,
      y + (height - high) / 2,
      wide,
      high,
      part: (
        x: still.x,
        y: still.y,
        width: MenuStills.width,
        height: MenuStills.height,
      ),
    );
  }

  /// Like `mcTextGround`, in both themes.
  static const String _ground = '#1d1d20';

  void _marks(
    Brush brush,
    FlowNode node,
    double left,
    double y,
    double room,
    double scale,
  ) {
    double at = left;
    for (final FlowMark mark in node.marks) {
      brush.setUiFont(10 * scale, bold: true);
      final double width = brush.measure(mark.label.text) + 12 * scale;
      if (at + width > left + room) return;
      final String color = mark.wrong
          ? brush.palette.overlap
          : brush.palette.labelMuted;
      brush
        ..stroke = color
        ..lineWidth = 1
        ..roundedRectPx(
          at,
          y - 8 * scale,
          width,
          16 * scale,
          4 * scale,
          stroked: true,
        );
      _text(
        brush,
        mark.label.text,
        at + 6 * scale,
        y,
        size: 10 * scale,
        color: color,
        width: width,
        bold: true,
      );
      at += width + 5 * scale;
    }
  }

  /// The component on the left and where it leads on the right.
  void _route(
    Brush brush,
    WorkspaceFlowEdge edge,
    double left,
    double y,
    double room,
    double scale,
  ) {
    brush.setUiFont(11 * scale);
    final String name = brush.ellipsize(edge.componentId, room * 0.42);
    final double used = brush.measure(name) + 8 * scale;
    _text(
      brush,
      name,
      left,
      y,
      size: 11 * scale,
      color: brush.palette.labelMuted,
      width: room,
    );
    _text(
      brush,
      routeText(edge),
      left + used,
      y,
      size: 11 * scale,
      color: isBroken(edge) ? brush.palette.overlap : brush.palette.label,
      width: room - used,
    );
  }

  /// The one text of a box, in its middle.
  void _alone(
    Brush brush,
    String text,
    double x,
    double y, {
    required double width,
    required double size,
    bool bold = false,
  }) {
    if (width < _narrowest) return;
    _text(
      brush,
      text,
      x + width / 2,
      y,
      size: math.max(size, _name),
      color: brush.palette.label,
      width: width - math.min(24, width * .12),
      bold: bold,
      align: BrushAlign.center,
    );
  }

  void _text(
    Brush brush,
    String text,
    double x,
    double y, {
    required double size,
    required String color,
    required double width,
    bool bold = false,
    BrushAlign align = BrushAlign.left,
  }) {
    brush
      ..setUiFont(size, bold: bold)
      ..textAlign = align
      ..textBaseline = BrushBaseline.middle
      ..fill = color
      ..fillTextPx(brush.ellipsize(text, width), x, y);
  }
}
