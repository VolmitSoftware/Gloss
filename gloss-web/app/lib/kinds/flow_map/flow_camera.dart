import 'dart:math' as math;

import '../../logic/stage_fit.dart' as fit;
import '../../stage/stage_state.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';
import 'flow_board.dart';

/// How large the board is drawn and where its corner lies on the stage.
typedef FlowView = ({double scale, double x, double y});

/// Where the board lies on its stage. It is fitted until somebody moves it;
/// from then on it keeps its place, also over a change of the document.
final class FlowCamera extends ChangeNotifier implements StageCamera {
  FlowCamera(this.store, this.bounds)
    : _memory = fit.StageFitMemory<FlowView>(
        cameras: _held[store] ??= <String, FlowView>{},
      );

  static final Expando<Map<String, FlowView>> _held =
      Expando<Map<String, FlowView>>();

  static const double least = 0.1, most = 2.5;

  final EditorStore store;
  final FlowBox? Function() bounds;
  final fit.StageFitMemory<FlowView> _memory;

  FlowView get view => _view;
  FlowView _view = (scale: 1, x: 0, y: 0);
  double _width = 0, _height = 0;

  @override
  double get zoom => _view.scale;

  double toBoardX(double x) => (x - _view.x) / _view.scale;
  double toBoardY(double y) => (y - _view.y) / _view.scale;
  double toScreenX(double x) => x * _view.scale + _view.x;
  double toScreenY(double y) => y * _view.scale + _view.y;

  @override
  void zoomBy(double factor) => zoomAt(_width / 2, _height / 2, factor);

  /// The point of the board under [x], [y] stays there.
  void zoomAt(double x, double y, double factor) {
    final double scale = (_view.scale * factor).clamp(least, most);
    if (scale == _view.scale) return;
    _hold((
      scale: scale,
      x: x - toBoardX(x) * scale,
      y: y - toBoardY(y) * scale,
    ));
  }

  void panBy(double dx, double dy) =>
      _hold((scale: _view.scale, x: _view.x + dx, y: _view.y + dy));

  @override
  void reset() {
    _memory.reset();
    _fit();
  }

  /// Brings a menu into sight that was opened from somewhere else.
  void show(FlowNode node) {
    if (_width == 0) return;
    const double edge = 24;
    double by(double from, double to, double room) =>
        to - from > room - edge * 2
        ? edge - from
        : from < edge
        ? edge - from
        : to > room - edge
        ? room - edge - to
        : 0;
    final double dx = by(
      toScreenX(node.x),
      toScreenX(node.x + FlowNode.width),
      _width,
    );
    final double dy = by(
      toScreenY(node.y),
      toScreenY(node.y + node.height),
      _height,
    );
    if (dx != 0 || dy != 0) panBy(dx, dy);
  }

  void _fit() {
    final FlowBox? box = bounds();
    if (box == null || _width == 0) return;
    final double edge = math.min(40, _width * 0.05);
    final double wide = box.right - box.left, high = box.bottom - box.top;
    final double scale = math
        .min((_width - edge * 2) / wide, (_height - edge * 2) / high)
        .clamp(least, 1.0);
    _put((
      scale: scale,
      x: (_width - wide * scale) / 2 - box.left * scale,
      y: (_height - high * scale) / 2 - box.top * scale,
    ));
  }

  /// Called with the size of the stage before every paint.
  void take(double width, double height) {
    final bool resized = width != _width || height != _height;
    _width = width;
    _height = height;
    if (width <= 0 || height <= 0 || bounds() == null) return;
    switch (_memory.next(
      docId: store.workspace.activeId,
      fitRequest: store.canvasFitRequest,
      resized: resized,
    )) {
      case fit.StageCamera.fit:
        _fit();
      case fit.StageCamera.restore:
        _put(_memory.handView!);
      case fit.StageCamera.keep:
        break;
    }
  }

  void _hold(FlowView next) {
    _memory.moved(next);
    _put(next);
  }

  void _put(FlowView next) {
    if (next == _view) return;
    _view = next;
    notifyListeners();
  }
}
