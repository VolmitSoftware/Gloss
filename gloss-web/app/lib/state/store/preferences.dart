part of '../editor_store.dart';

extension StorePreferences on EditorStore {
  void _loadPreferences() {
    final String? raw = workspace.read(EditorStore.preferencesKey);
    if (raw == null || raw.isEmpty) return;
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return;
    }
    if (decoded is! Map) return;
    _view = _viewFromName(decoded['view']);
    _loadViewsByKind(decoded['views']);
    _library = _libraryFromName(decoded['library']);
    _previewUiScale = _readDouble(decoded['previewUiScale'], 1, 0.25, 4);
    _gridSize = _readDouble(decoded['gridSize'], 0.05, 0.01, 1);
    _showHitboxes = _readBool(decoded['showHitboxes'], false);
    _showAnchors = _readBool(decoded['showAnchors'], true);
    _showNames = decoded['showNames'] is bool
        ? decoded['showNames'] as bool
        : null;
    _showGrid = _readBool(decoded['showGrid'], true);
    _snapToGrid = _readBool(decoded['snapToGrid'], true);
    _trueRender = _readBool(decoded['trueRender'], false);
    _backdrop = _backdropFromName(decoded['backdrop']);
    _previewShowPlanes = _readBool(decoded['previewShowPlanes'], false);
    _previewShowNormals = _readBool(decoded['previewShowNormals'], false);
    _previewShowAnchors = _readBool(decoded['previewShowAnchors'], false);
    _previewShowCenter = _readBool(decoded['previewShowCenter'], false);
    _previewShowDistanceSphere = _readBool(
      decoded['previewShowDistanceSphere'],
      false,
    );
  }

  /// Reads the per-kind view memory. A blob written before this key existed
  /// carries only `view`, which [_loadPreferences] has already taken as the
  /// current one; the map simply starts empty and fills as kinds are opened.
  void _loadViewsByKind(Object? raw) {
    if (raw is! Map) return;
    for (final MapEntry<Object?, Object?> entry in raw.entries) {
      final DocumentTypeAdapter? type = DocumentTypeRegistry.byKindName(
        entry.key,
      );
      if (type == null) continue;
      final EditorView view = _viewFromName(entry.value);
      if (type.supportsView(view)) _viewByKind[type.kind] = view;
    }
  }

  bool _writePreferences() => workspace.write(
    EditorStore.preferencesKey,
    jsonEncode(<String, dynamic>{
      'view': _view.name,
      'views': <String, String>{
        for (final MapEntry<WorkspaceDocKind, EditorView> entry
            in _viewByKind.entries)
          entry.key.name: entry.value.name,
      },
      'library': _library.name,
      'previewUiScale': _previewUiScale,
      'gridSize': _gridSize,
      'showHitboxes': _showHitboxes,
      'showAnchors': _showAnchors,
      'showNames': ?_showNames,
      'showGrid': _showGrid,
      'snapToGrid': _snapToGrid,
      'trueRender': _trueRender,
      'backdrop': _backdrop.name,
      'previewShowPlanes': _previewShowPlanes,
      'previewShowNormals': _previewShowNormals,
      'previewShowAnchors': _previewShowAnchors,
      'previewShowCenter': _previewShowCenter,
      'previewShowDistanceSphere': _previewShowDistanceSphere,
    }),
  );

  void resetLocalPreferences() {
    _view = EditorView.visual;
    _viewByKind.clear();
    _library = LibraryOrder.kinds;
    _previewUiScale = 1;
    _showHitboxes = false;
    _showAnchors = true;
    _showNames = null;
    _showGrid = true;
    _snapToGrid = true;
    _trueRender = false;
    _gridSize = 0.05;
    _backdrop = HuiBackdropMode.sky;
    _animationsPlaying = true;
    _previewShowPlanes = false;
    _previewShowNormals = false;
    _previewShowAnchors = false;
    _previewShowCenter = false;
    _previewShowDistanceSphere = false;
    _preferencesDirty = false;
    _catalogs = _catalogs.withCustomItems(HuiCustomItemCatalog.empty());
    _charCache.clear();
    _coerceView();
    _refreshIssues();
    _notify();
  }

  /// Reads a stored view name. A word this editor does not know is the first
  /// tab of the kind.
  static EditorView _viewFromName(Object? raw) {
    for (final EditorView value in EditorView.values) {
      if (value.name == raw) return value;
    }
    return EditorView.visual;
  }

  static LibraryOrder _libraryFromName(Object? raw) {
    for (final LibraryOrder value in LibraryOrder.values) {
      if (value.name == raw) return value;
    }
    return LibraryOrder.kinds;
  }

  static HuiBackdropMode _backdropFromName(Object? raw) {
    for (final HuiBackdropMode value in HuiBackdropMode.values) {
      if (value.name == raw) return value;
    }
    return HuiBackdropMode.sky;
  }

  static bool _readBool(Object? raw, bool fallback) =>
      raw is bool ? raw : fallback;

  static double _readDouble(
    Object? raw,
    double fallback,
    double min,
    double max,
  ) {
    if (raw is! num) return fallback;
    final double value = raw.toDouble();
    if (!value.isFinite) return fallback;
    return value.clamp(min, max).toDouble();
  }
}
