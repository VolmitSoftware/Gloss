import '../state/notifier.dart';

/// Zoom and pointer of the stage in front, for the footer. They belong to
/// whatever draws the document, not to the document, so they stay out of
/// `EditorStore`.
class StageReading extends ChangeNotifier {
  double? _zoom;
  double? _pointerX;
  double? _pointerY;

  /// 1 is the size at which a stage starts. Null while none has a camera.
  double? get zoom => _zoom;

  /// In blocks, x to the right and y up. Null while the pointer is elsewhere.
  double? get pointerX => _pointerX;
  double? get pointerY => _pointerY;

  void setZoom(double? value) {
    if (value != null && !value.isFinite || value == _zoom) return;
    _zoom = value;
    notifyListeners();
  }

  void setPointer(double? x, double? y) {
    final double? nextX = x != null && x.isFinite ? x : null;
    final double? nextY = y != null && y.isFinite ? y : null;
    if (nextX == _pointerX && nextY == _pointerY) return;
    _pointerX = nextX;
    _pointerY = nextY;
    notifyListeners();
  }

  void clearPointer() => setPointer(null, null);
}
