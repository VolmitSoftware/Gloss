import 'dart:math' as math;

import '../../logic/workspace_flow_graph.dart';
import '../menu/menu_tour.dart';
import '../../session/editor_session.dart';
import 'flow_board.dart';

typedef FlowPoint = ({double x, double y});

/// From a menu to another menu or to a sink. Several routes to the same place
/// are one line.
final class FlowLine {
  FlowLine(this.from, {this.to, this.sink, required this.routes});

  final FlowNode from;
  final FlowNode? to;
  final FlowSink? sink;
  final List<WorkspaceFlowEdge> routes;

  /// The same for the same line of a board that was read anew.
  late final (String, Object) key = (from.id, to?.id ?? sink!.kind);

  double get _toX => to?.x ?? sink!.x;
  double get _toWidth => to == null ? FlowSink.width : FlowNode.width;

  /// Whether it runs to the right, and whether it runs back to the left. It
  /// does neither between menus that stand over each other.
  late final bool forward = _toX >= from.x + FlowNode.width;
  late final bool _back = _toX + _toWidth <= from.x;

  /// Its curve on the board, from the menu that it leaves.
  late final List<FlowPoint> points = _curve();

  static const int _steps = 36;

  List<FlowPoint> _curve() {
    // A line ends on the side of the menu that it comes from. The way back
    // runs a little lower, so that it lies beside the way there.
    final double lower = forward ? 0 : 10;
    final double fromX = _back ? from.x : from.x + FlowNode.width;
    final double fromY = from.middle + lower;
    final double endX = forward ? _toX : _toX + _toWidth;
    final double endY = (to?.middle ?? sink!.middle) + lower;
    final double bend = ((_toX - from.x).abs() / 2).clamp(40, 220);
    final double leaving = fromX + (_back ? -bend : bend);
    final double arriving = endX + (forward ? -bend : bend);
    return <FlowPoint>[
      for (int step = 0; step <= _steps; step++)
        _at(step / _steps, fromX, leaving, arriving, endX, fromY, endY),
    ];
  }

  static FlowPoint _at(
    double at,
    double fromX,
    double leaving,
    double arriving,
    double endX,
    double fromY,
    double endY,
  ) {
    final double rest = 1 - at;
    final double a = rest * rest * rest, b = 3 * rest * rest * at;
    final double c = 3 * rest * at * at, d = at * at * at;
    return (
      x: a * fromX + b * leaving + c * arriving + d * endX,
      y: (a + b) * fromY + (c + d) * endY,
    );
  }

  double distanceTo(double x, double y) {
    double least = double.infinity;
    for (int index = 1; index < points.length; index++) {
      final FlowPoint a = points[index - 1], b = points[index];
      final double alongX = b.x - a.x, alongY = b.y - a.y;
      final double length = alongX * alongX + alongY * alongY;
      final double share = length == 0
          ? 0
          : (((x - a.x) * alongX + (y - a.y) * alongY) / length).clamp(0, 1);
      final double offX = a.x + alongX * share - x;
      final double offY = a.y + alongY * share - y;
      least = math.min(least, offX * offX + offY * offY);
    }
    return math.sqrt(least);
  }
}

/// Opens the menu of [edge] in Play, where the player takes that way himself.
void playRoute(EditorSession session, WorkspaceFlowEdge edge) => MenuTour.on(
  edge.componentId,
  edge.triggers,
).begin(session, edge.sourceDocumentId);
