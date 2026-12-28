import 'dart:math' as math;

import '../../logic/stage_fit.dart' as fit;
import '../../logic/viewport_math.dart';
import '../../stage/stage_state.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';
import 'canvas_backdrop.dart' show playerEyeHeight;

/// Asks for [onFrame] before every frame until the answer is called.
typedef Frames = void Function() Function(void Function(Duration at) onFrame);

/// Where the menu lies on its canvas.
///
/// A menu is fitted until somebody moves the view; from then on it keeps its
/// place, also when another document was open in between.
final class CanvasCamera extends ChangeNotifier implements StageCamera {
  CanvasCamera(this.store, this.content, {this.frames})
    : _memory = fit.StageFitMemory<CanvasTransform>(
        cameras: store.canvasCameras,
      );

  final EditorStore store;

  /// What the icons cover. Null without any.
  final WorldBounds? Function() content;

  /// Null where nothing may slide.
  Frames? frames;
  final fit.StageFitMemory<CanvasTransform> _memory;

  /// How long the view slides after a press on a button of the bar.
  static const Duration slide = Duration(milliseconds: 160);

  /// How the view lies on the stage, and the room around a fitted menu.
  static const double _marginBlocks = 0.35, _paddingPx = 44;
  static const double _leastBlocks = 0.7;

  /// The world below shows no less than this from top to bottom.
  static const double _leastTall = 0.55;

  double get _most => _viewport.heightPx <= 0
      ? huiMaxZoom
      : math.min(
          huiMaxZoom,
          _viewport.heightPx / _leastTall / huiDefaultPixelsPerBlock,
        );

  HuiViewport get viewport => _viewport;
  HuiViewport _viewport = const HuiViewport(widthPx: 0, heightPx: 0);

  /// Where a slide ends. A second press goes on from there, so two presses are
  /// two steps however fast they come.
  HuiViewport get _end => _to ?? _viewport;
  HuiViewport? _to;
  HuiViewport _from = const HuiViewport(widthPx: 0, heightPx: 0);
  Duration? _began;
  void Function()? _stop;

  @override
  double get zoom => _viewport.zoom;

  bool get hasSize => _viewport.widthPx > 0 && _viewport.heightPx > 0;

  @override
  void zoomBy(double factor) {
    final double from = _end.zoom;
    final double whole = _whole(from * factor);
    // Three pixels go to four, even when that is more than was asked for.
    final double to = factor > 1 && whole <= from + 1e-9
        ? from + 1 / _fontPixels
        : whole;
    final HuiViewport next = _end.zoomAtCenter(math.min(to, _most));
    _memory.moved(next.transform);
    _slideTo(next);
  }

  /// Around a point of the canvas.
  void zoomAt(double x, double y, double factor) => _hold(
    _viewport.zoomByAtScreenPoint(
      factor: math.min(factor, _most / _viewport.zoom),
      screenX: x,
      screenY: y,
    ),
  );

  void panBy(double dx, double dy) => _hold(_viewport.panByPixels(dx, dy));

  @override
  void reset() {
    _memory.reset();
    _slideTo(_fitted);
  }

  /// Called with the size of the canvas before every paint.
  void take(double width, double height) {
    final bool resized =
        width != _viewport.widthPx || height != _viewport.heightPx;
    if (resized) {
      _viewport = _viewport.resized(widthPx: width, heightPx: height);
      _halt();
    }
    if (!hasSize) return;
    switch (_memory.next(
      docId: store.workspace.activeId,
      fitRequest: store.canvasFitRequest,
      resized: resized,
    )) {
      case fit.StageCamera.fit:
        _put(_fitted);
      case fit.StageCamera.restore:
        _put(_viewport.withTransform(_memory.handView!));
      case fit.StageCamera.keep:
        break;
    }
  }

  /// The icons, and for a menu without any the player.
  HuiViewport get _fitted {
    final WorldBounds all =
        content() ??
        WorldBounds(
          minX: store.menu.offset.x - 1.5,
          minY: 0,
          maxX: store.menu.offset.x + 1.5,
          maxY: math.max(store.menu.offset.y, playerEyeHeight),
        );
    final double wider = math.max(0, _leastBlocks - all.width) / 2;
    final double higher = math.max(0, _leastBlocks - all.height) / 2;
    final HuiViewport fitted = _viewport.zoomToFit(
      WorldBounds(
        minX: all.minX - wider,
        minY: all.minY - higher,
        maxX: all.maxX + wider,
        maxY: all.maxY + higher,
      ).expand(_marginBlocks),
      paddingPx: _paddingPx,
      minZoom: huiFitMinZoom,
      maxZoom: huiFitMaxZoom,
    );
    final CanvasTransform at = fitted
        .zoomAtCenter(_whole(fitted.zoom))
        .transform;
    final double x = _viewport.widthPx / 2, y = _viewport.heightPx / 2;
    return _viewport.withTransform(
      CanvasTransform(
        zoom: at.zoom,
        panX: (x + at.panX).roundToDouble() - x,
        panY: (y + at.panY).roundToDouble() - y,
      ),
    );
  }

  /// The zoom below [zoom] at which a pixel of the font covers whole pixels of
  /// the page, so that every letter has the same strokes.
  double _whole(double zoom) {
    final double covers = zoom * _fontPixels;
    return covers < 1 ? zoom : (covers + 1e-6).floorToDouble() / _fontPixels;
  }

  /// Pixels of the page for one of the font without a zoom. A text display has
  /// 40 of them in a block.
  double get _fontPixels =>
      store.previewUiScale * huiDefaultPixelsPerBlock / 40;

  void _hold(HuiViewport next) {
    _memory.moved(next.transform);
    _put(next);
  }

  void _put(HuiViewport next) {
    _halt();
    _viewport = next;
    notifyListeners();
  }

  // --- the slide --------------------------------------------------------------------

  void _slideTo(HuiViewport next) {
    final Frames? frames = this.frames;
    if (frames == null || next.transform == _viewport.transform) {
      _put(next);
      return;
    }
    _to = next;
    _from = _viewport;
    _began = null;
    _stop ??= frames(_step);
  }

  void _step(Duration at) {
    final HuiViewport? to = _to;
    if (to == null) return;
    final Duration began = _began ??= at;
    final double share = (at - began).inMicroseconds / slide.inMicroseconds;
    if (share >= 1) {
      _put(to);
      return;
    }
    final double eased = 1 - math.pow(1 - share, 4).toDouble();
    double between(double a, double b) => a + (b - a) * eased;
    _viewport = _viewport
        .withTransform(
          CanvasTransform(
            zoom: math.exp(between(math.log(_from.zoom), math.log(to.zoom))),
          ),
        )
        .centerOn(
          between(_middleX(_from), _middleX(to)),
          between(_middleY(_from), _middleY(to)),
        );
    notifyListeners();
  }

  void _halt() {
    _to = null;
    _stop?.call();
    _stop = null;
  }

  static double _middleX(HuiViewport view) =>
      -view.transform.panX / view.pixelsPerBlock;
  static double _middleY(HuiViewport view) =>
      view.transform.panY / view.pixelsPerBlock;

  @override
  void dispose() {
    _halt();
    super.dispose();
  }
}
