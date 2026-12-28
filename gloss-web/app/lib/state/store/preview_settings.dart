part of '../editor_store.dart';

/// How the stage draws: what it marks, its camera, its clock.
extension StorePreviewSettings on EditorStore {
  double get previewUiScale => _previewUiScale;

  set previewUiScale(double value) {
    final double clamped = value.isFinite ? value.clamp(0.25, 4).toDouble() : 1;
    if (clamped == _previewUiScale) return;
    _previewUiScale = clamped;
    _savePreference();
  }

  bool get showHitboxes => _showHitboxes;

  set showHitboxes(bool value) {
    if (_showHitboxes == value) return;
    _showHitboxes = value;
    _savePreference();
  }

  bool get showAnchors => _showAnchors;

  set showAnchors(bool value) {
    if (_showAnchors == value) return;
    _showAnchors = value;
    _savePreference();
  }

  /// Until somebody chooses, a menu of a few components has their names.
  bool get showNames => _showNames ?? lookComponents.length <= 3;

  set showNames(bool value) {
    if (_showNames == value) return;
    _showNames = value;
    _savePreference();
  }

  bool get showGrid => _showGrid;

  set showGrid(bool value) {
    if (_showGrid == value) return;
    _showGrid = value;
    _savePreference();
  }

  bool get snapToGrid => _snapToGrid;

  set snapToGrid(bool value) {
    if (_snapToGrid == value) return;
    _snapToGrid = value;
    _savePreference();
  }

  bool get trueRender => _trueRender;

  set trueRender(bool value) {
    if (_trueRender == value) return;
    _trueRender = value;
    _savePreference();
  }

  /// Snap step in blocks.
  double get gridSize => _gridSize;

  set gridSize(double value) {
    final double clamped = value.isFinite && value > 0
        ? value.clamp(0.01, 1).toDouble()
        : 0.05;
    if (clamped == _gridSize) return;
    _gridSize = clamped;
    _savePreference();
  }

  HuiBackdropMode get backdrop => _backdrop;

  set backdrop(HuiBackdropMode value) {
    if (_backdrop == value) return;
    _backdrop = value;
    _savePreference();
  }

  bool get animationsPlaying => _animationsPlaying;

  set animationsPlaying(bool value) {
    if (_animationsPlaying == value) return;
    _animationsPlaying = value;
    _notify();
  }

  /// Which icon a toggle previews on the canvas. Defaults to the true icon.
  Map<String, bool> get togglePreviewState => _togglePreviewState;

  bool togglePreviewFor(String id) => _togglePreviewState[id] ?? true;

  void setTogglePreview(String id, bool showTrue) {
    if (togglePreviewFor(id) == showTrue) return;
    _togglePreviewState[id] = showTrue;
    _notify();
  }

  // --- preview settings -----------------------------------------------------

  /// What a press meets. Off by default: the boxes hide the icons.
  bool get previewShowPlanes => _previewShowPlanes;

  set previewShowPlanes(bool value) {
    if (_previewShowPlanes == value) return;
    _previewShowPlanes = value;
    _savePreference();
  }

  bool get previewShowNormals => _previewShowNormals;

  set previewShowNormals(bool value) {
    if (_previewShowNormals == value) return;
    _previewShowNormals = value;
    _savePreference();
  }

  /// Component anchors, which are NOT where the icon draws.
  bool get previewShowAnchors => _previewShowAnchors;

  set previewShowAnchors(bool value) {
    if (_previewShowAnchors == value) return;
    _previewShowAnchors = value;
    _savePreference();
  }

  bool get previewShowCenter => _previewShowCenter;

  set previewShowCenter(bool value) {
    if (_previewShowCenter == value) return;
    _previewShowCenter = value;
    _savePreference();
  }

  /// The `maxDistance` shell the session closes outside of.
  bool get previewShowDistanceSphere => _previewShowDistanceSphere;

  set previewShowDistanceSphere(bool value) {
    if (_previewShowDistanceSphere == value) return;
    _previewShowDistanceSphere = value;
    _savePreference();
  }
}
