part of '../editor_store.dart';

extension _StoreAdoption on EditorStore {
  void _adoptActiveDocument() {
    final WorkspaceDoc? doc = workspace.active;
    if (doc == null) {
      if (_keepWorkspaceEmpty || !seedDocument) {
        _adoptEmptyWorkspace();
        return;
      }
      final HuiMenu fresh = createDefaultMenu();
      if (workspace.isLoadProtected) {
        _adoptMenu(fresh, huiDefaultMenuId);
        return;
      }
      workspace.create(
        title: huiDefaultMenuId,
        runtimeId: huiDefaultMenuId,
        json: encodeHuiMenu(fresh),
        kind: DocumentTypes.menu.kind,
      );
      _adoptMenu(fresh, huiDefaultMenuId);
      return;
    }
    if (_keepWorkspaceEmpty) {
      _keepWorkspaceEmpty = false;
      workspace.write(EditorStore.emptyWorkspaceKey, 'false');
    }
    final DocumentTypeAdapter type = DocumentTypeRegistry.of(doc.kind);
    try {
      final DocumentPresets presets = _presetsFor(doc);
      _adoptDocument(
        type,
        type.adopt(
          type == DocumentTypes.panel
              ? doc
              : _withText(doc, presets.resolve(type.syncWireKind, doc.json)),
        ),
        authoredSource: doc.json,
        presets: presets,
      );
    } on FormatException catch (error) {
      if (!_isFile(doc.json)) {
        // The presets had no part in it.
        _adoptDocument(type, type.adopt(doc), authoredSource: doc.json);
        return;
      }
      _adoptDocument(type, type.adopt(doc));
      _unreadText = doc.json;
      _presetFailure = () => huiText(
        'Could not resolve document presets: {message}',
        <String, Object?>{'message': error.message},
      );
      _documentDirty = false;
      _refreshIssues();
      _failResolved(_presetFailure!);
    }
  }

  static WorkspaceDoc _withText(WorkspaceDoc doc, String json) => WorkspaceDoc(
    id: doc.id,
    title: doc.title,
    runtimeId: doc.runtimeId,
    json: json,
    updatedAt: doc.updatedAt,
    folderId: doc.folderId,
    kind: doc.kind,
  );

  static bool _isFile(String text) {
    try {
      return jsonDecode(text) is Map<String, Object?>;
    } on FormatException {
      return false;
    }
  }

  void _adoptEmptyWorkspace() {
    _activePresets = DocumentPresets.empty;
    _authored = null;
    _unreadText = null;
    _presetFailure = null;
    _unread = null;
    _docType = DocumentTypes.menu;
    _menu = HuiMenu();
    _menuId = '';
    _lookId = null;
    _documentRevision++;
    _setPreviewDoc(null);
    _setGlossDoc(null);
    _animationCache = null;
    _emojiCache = null;
    _namesCache = null;
    _glyphCache = null;
    _selection.clear();
    _previewSelection = null;
    _togglePreviewState.clear();
    _codeError = null;
    _clearCoalesce();
    _undo.clear();
    _issues = const <HuiIssue>[];
    _documentDirty = false;
    _documentPersistedInWorkspace = false;
    _pendingDocumentRevision = null;
    _pendingWorkspaceRevision = null;
    _coerceView();
    _notify();
  }

  void _adoptMenu(HuiMenu menu, String menuId) => _adoptDocument(
    DocumentTypes.menu,
    AdoptedDocument(editorId: sanitizeMenuId(menuId), model: menu),
  );

  /// The preview counterpart of [_adoptMenu].
  void _adoptPreview(HuiPreviewDoc doc, String docId) => _adoptDocument(
    DocumentTypes.containerPreview,
    AdoptedDocument(editorId: sanitizeMenuId(docId), model: doc),
  );

  /// Makes [adopted] the open document: installs the model, resets every
  /// per-document piece of editor state and reports a decode failure after
  /// the replacement document is fully up.
  void _adoptDocument(
    DocumentTypeAdapter type,
    AdoptedDocument adopted, {
    String? authoredSource,
    DocumentPresets? presets,
  }) {
    if (_keepWorkspaceEmpty && workspace.active != null) {
      _keepWorkspaceEmpty = false;
      workspace.write(EditorStore.emptyWorkspaceKey, 'false');
    }
    _docType = type;
    _activePresets = presets ?? DocumentPresets.empty;
    _authored = null;
    _unreadText = null;
    _presetFailure = null;
    _unread = null;
    final Object? model = adopted.model;
    // The menu slot is cleared, not left behind, when another kind takes over.
    // Holding the previous menu made every consumer of [menu] a trap: the
    // library rail offered a Contents tab for a hologram and listed the last
    // menu's components in it. Measured before this fix.
    _menu = model is HuiMenu ? model : HuiMenu();
    _setPreviewDoc(model is HuiPreviewDoc ? model : null);
    _setGlossDoc(model is GlossDoc ? model : null);
    if (authoredSource != null) {
      if (adopted.unread == null) {
        _resetAuthoredSource(authoredSource);
      } else if (type != DocumentTypes.panel) {
        _unreadText = authoredSource;
        _unread = adopted.unread;
      }
    }
    _animationCache = null;
    _emojiCache = null;
    _namesCache = null;
    _glyphCache = null;
    _menuId = adopted.editorId;
    _lookId = null;
    _documentRevision++;
    _selection.clear();
    _previewSelection = null;
    _coerceView();
    _codeError = null;
    _togglePreviewState.clear();
    _clearCoalesce();
    _undo.clear();
    _takeKeptSteps();
    _documentDirty = false;
    _documentPersistedInWorkspace = false;
    _pendingDocumentRevision = null;
    _pendingWorkspaceRevision = null;
    _refreshIssues();
    _notify();
    final UnreadReason? unread = adopted.unread;
    // The page itself says what is wrong with a file that keeps its text.
    if (unread != null && _unread == null) {
      _lastError = () => unread.message;
      onError?.call(_lastError!());
      _notify();
    }
  }
}
