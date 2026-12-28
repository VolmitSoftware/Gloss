import 'dart:math' as math;

import '../../logic/preview_card_edit.dart';
import '../../logic/stage_fit.dart' as fit;
import '../../stage/stage_state.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';

/// Where the card lies on its stage. One pixel of the card is a whole number
/// of pixels on the screen, so the zoom goes in steps.
///
/// A card is fitted until somebody moves it; from then on it keeps its place,
/// also over a change of the document.
final class CardCamera extends ChangeNotifier implements StageCamera {
  CardCamera(this.store, this.bounds)
    : _memory = fit.StageFitMemory<PreviewCardView>(cameras: store.cardCameras);

  final EditorStore store;

  /// What the card covers, in its own pixels. Null for an empty one.
  final PreviewBox? Function() bounds;
  final fit.StageFitMemory<PreviewCardView> _memory;

  PreviewCardView get view => _view;
  PreviewCardView _view = const PreviewCardView();

  @override
  double get zoom => _view.zoom.toDouble();

  bool get fitted => !_memory.handSet;

  @override
  void zoomBy(double factor) => _hold(_view.zoomedAtCenter(_next(factor)));

  /// Around a point of the stage.
  void zoomAt(double x, double y, double factor) =>
      _hold(_view.zoomedAt(_next(factor), screenX: x, screenY: y));

  void panBy(double dx, double dy) => _hold(_view.pannedBy(dx, dy));

  int _next(double factor) => factor > 1
      ? previewZoomIn(_view.zoom)
      : factor < 1
      ? previewZoomOut(_view.zoom)
      : _view.zoom;

  @override
  void reset() {
    _memory.reset();
    fitAgain();
  }

  void fitAgain() => _put(
    _view.fittedTo(
      bounds(),
      // The zoom goes in whole steps, so a narrow stage spends less on its
      // edge to reach the next one.
      paddingPx: math.min(32, math.min(_view.widthPx, _view.heightPx) * 0.04),
    ),
  );

  /// Called with the size of the stage before every paint.
  void take(double width, double height) {
    final bool resized = width != _view.widthPx || height != _view.heightPx;
    if (resized) _view = _view.resized(width, height);
    if (!_view.hasArea) return;
    switch (_memory.next(
      docId: store.workspace.activeId,
      fitRequest: store.canvasFitRequest,
      resized: resized,
    )) {
      case fit.StageCamera.fit:
        fitAgain();
      case fit.StageCamera.restore:
        final PreviewCardView hand = _memory.handView!;
        _put(
          PreviewCardView(
            widthPx: width,
            heightPx: height,
            zoom: hand.zoom,
            panX: hand.panX,
            panY: hand.panY,
          ),
        );
      case fit.StageCamera.keep:
        break;
    }
  }

  void _hold(PreviewCardView next) {
    _memory.moved(next);
    _put(next);
  }

  void _put(PreviewCardView next) {
    _view = next;
    notifyListeners();
  }
}
