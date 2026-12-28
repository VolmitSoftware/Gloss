part of '../editor_store.dart';

extension _StoreSnapshots on EditorStore {
  // --- internals ------------------------------------------------------------

  Set<String> _takenIds() =>
      lookComponents.map((HuiComponent c) => c.id).toSet();

  CanvasItem? _runtimeCanvasItem(HuiMenu menu, String id) => buildCanvasScene(
    menu: menu,
    components: lookComponents,
    uiScale: 1,
    trueRender: true,
    togglePreview: togglePreviewFor,
    textCache: _textCache,
    images: _images,
    catalogs: _catalogs,
    charCache: _charCache,
    animations: workspaceAnimations,
    emoji: workspaceEmoji,
  ).byId(id);

  /// `button-02` duplicates as `button-03` and `slot-01` as `slot-02`: an existing
  /// numeric suffix is incremented, never dropped, because the number is just
  /// as often the author's own naming scheme as it is editor bookkeeping.
  String _duplicateId(String id, Set<String> taken) {
    return uniqueComponentId(id, taken);
  }

  /// The active document as its file holds it: the text it was read from
  /// with the edits since written in key by key (see [AuthoredSource]), else
  /// the model's own encoding. Undo snapshots, autosave and export all read
  /// this, so an edit undone or typed back is the file's bytes again.
  String _snapshot() =>
      _unreadText ??
      (isPanelDoc
          ? workspace.active!.json
          : _authored?.encode(_canonicalSnapshot()) ?? _docType.snapshot(this));

  String _canonicalSnapshot() =>
      _menuWritable ? encodeHuiMenu(_menu) : _docType.snapshot(this);

  DocumentPresets get _importPresets => _docType.syncWireKind == 'presets'
      ? DocumentPresets.parse(_snapshot())
      : _activePresets;

  /// Makes [source] the text edits are written into, for every kind with a
  /// runtime file. The panel wrapper is the editor's own and keeps its board
  /// sparse in [updatePanel].
  void _resetAuthoredSource(String source) {
    _unreadText = null;
    _presetFailure = null;
    _unread = null;
    _authored = null;
    if (isPanelDoc) return;
    final DocumentTypeAdapter type = _docType;
    final DocumentPresets presets = _activePresets;
    try {
      _authored = AuthoredSource(
        source,
        _canonicalSnapshot(),
        inherits: presets.applies(type.syncWireKind, source),
        modelText: (String json) =>
            _modelText(type, presets.resolve(type.syncWireKind, json)),
      );
    } on FormatException {
      _authored = null;
    }
  }

  /// [json] read into [type]'s model and encoded again: what
  /// [_canonicalSnapshot] gives for that document.
  static String _modelText(DocumentTypeAdapter type, String json) =>
      switch (type.decodeSnapshot(json)) {
        final HuiMenu menu => encodeHuiMenu(menu),
        final HuiPreviewDoc doc => encodeHuiPreviewDoc(doc),
        final GlossDoc doc => (type as GlossDocumentTypeAdapter).encodeDoc(doc),
        _ => throw StateError('No model text for ${type.kind}.'),
      };

  DocumentPresets _presetsFor(WorkspaceDoc document) =>
      switch (presetTextOf(document)) {
        null => DocumentPresets.empty,
        final String text => DocumentPresets.parse(text),
      };

  /// Blocks are authored to two or three decimals; killing float noise keeps
  /// exported JSON and snapshot comparisons stable.
  double _round(double value) =>
      !value.isFinite ? 0 : (value * 10000).roundToDouble() / 10000;

  int _countSeverity(HuiSeverity severity) =>
      _issues.where((HuiIssue issue) => issue.severity == severity).length;

  void _pushUndo(String label, String before, {bool coalesce = true}) {
    if (_dragActive) {
      if (_dragPushed) return;
      _dragPushed = true;
      _clearCoalesce();
      _undo.push(label, before);
      return;
    }
    final DateTime now = DateTime.now();
    final DateTime? last = _coalesceAt;
    if (coalesce &&
        label == _coalesceLabel &&
        last != null &&
        now.difference(last) < EditorStore._coalesceWindow) {
      _coalesceAt = now;
      return;
    }
    _coalesceLabel = coalesce ? label : null;
    _coalesceAt = coalesce ? now : null;
    _undo.push(label, before);
  }

  /// Any deliberate step boundary starts a fresh entry.
  void _clearCoalesce() {
    _coalesceLabel = null;
    _coalesceAt = null;
  }

  void _afterChange() {
    _refreshIssues();
    _documentDirty = true;
    _documentRevision++;
    _scheduleSave();
    _notify();
  }

  /// Restores one history entry, in whichever shape the active document is.
  /// The stack only ever holds snapshots of the document that is open — every
  /// kind switch clears it — so the adapter here can never read a menu
  /// snapshot into a preview document or the other way round.
  bool _applySnapshot(String snapshot) {
    if (isPanelDoc) {
      // The text of the file, so that a map of another version comes back as
      // it was.
      if (!workspace.updateActive(json: snapshot)) return false;
      _documentRevision++;
      _lastSavedAt = DateTime.now();
      _notify();
      return true;
    }
    try {
      _installModel(
        _docType.decodeSnapshot(
          _activePresets.resolve(_docType.syncWireKind, snapshot),
        ),
      );
      _resetAuthoredSource(snapshot);
    } on FormatException {
      _restoreUnread(snapshot);
    } on HuiFormatException {
      _restoreUnread(snapshot);
    }
    if (isPreviewDoc) {
      _prunePreviewSelection();
    } else {
      _pruneSelection();
    }
    _afterChange();
    return true;
  }

  /// The one step that nothing can read is the text the document was opened
  /// with.
  void _restoreUnread(String snapshot) {
    final AdoptedDocument adopted = _docType.adopt(
      _StoreAdoption._withText(workspace.active!, snapshot),
    );
    if (adopted.model case final Object model) _installModel(model);
    _authored = null;
    _unreadText = snapshot;
    _unread = adopted.unread;
  }

  /// Installs a decoded model into the slot its type belongs to, leaving the
  /// other slots untouched — the kind cannot change across an undo step.
  void _installModel(Object model) {
    if (model is HuiMenu) {
      _menu = model;
    } else if (model is HuiPreviewDoc) {
      _setPreviewDoc(model);
    } else if (model is WorkspacePanelData) {
      workspace.updateActive(json: encodeWorkspacePanel(model));
    } else if (model is GlossDoc) {
      _setGlossDoc(model);
      _animationCache = null;
      _emojiCache = null;
      _namesCache = null;
      _glyphCache = null;
    }
  }

  /// Selection is deliberately not part of the undo snapshot: a restored step
  /// drops ids the restored document no longer has rather than resurrecting an
  /// old selection.
  void _pruneSelection() =>
      _selection.removeWhere((String id) => _component(id) == null);
}
