part of '../editor_store.dart';

/// New, opened, copied and deleted documents.
extension StoreDocuments on EditorStore {
  /// Starts a new document in its own workspace entry.
  bool newDocument({
    String? name,
    String? runtimeId,
    HuiMenu? from,
    String? folderId,
  }) {
    if (!workspace.canWrite) {
      _failWorkspaceProtected();
      return false;
    }
    flushAutosave();
    final HuiMenu next = from ?? createDefaultMenu();
    final String title = name ?? huiDefaultMenuId;
    final String id = _availableRuntimeId(
      DocumentTypes.menu.kind,
      runtimeId ?? title,
    );
    workspace.create(
      title: title,
      runtimeId: id,
      json: encodeHuiMenu(next),
      kind: DocumentTypes.menu.kind,
      folderId: folderId,
    );
    _adoptMenu(next, id);
    return true;
  }

  bool newMenuDocumentFromJson({
    required String name,
    required String runtimeId,
    required String json,
    String? folderId,
  }) {
    if (!workspace.canWrite) {
      _failWorkspaceProtected();
      return false;
    }
    try {
      decodeHuiMenu(
        _importPresets.resolve(DocumentTypes.menu.syncWireKind, json),
      );
    } on HuiFormatException catch (error) {
      _failResolved(
        () => huiText('{message} (at {path})', <String, Object?>{
          'message': error.message,
          'path': error.path,
        }),
      );
      return false;
    } catch (_) {
      _fail('That handoff could not be read as Gloss menu JSON.');
      return false;
    }
    flushAutosave();
    final String id = _availableRuntimeId(DocumentTypes.menu.kind, runtimeId);
    workspace.create(
      title: name,
      runtimeId: id,
      json: json,
      kind: DocumentTypes.menu.kind,
      folderId: folderId,
      presetContext: workspace.active?.presetContext,
    );
    _adoptActiveDocument();
    return true;
  }

  Future<bool> importBundle(WorkspaceBundle bundle) async {
    flushAutosave();
    final WorkspaceBundleImportResult result = await importWorkspaceBundle(
      bundle,
      workspace,
      _images,
    );
    if (!result.isSuccess) {
      _failResolved(
        () =>
            result.error ??
            huiText('The workspace bundle could not be imported.'),
      );
      return false;
    }
    _documentDirty = false;
    _documentPersistedInWorkspace = false;
    _preferencesDirty = false;
    _adoptActiveDocument();
    return true;
  }

  /// Templates apply as a brand new document.
  void createDocumentFromMenu(String name, HuiMenu template) {
    newDocument(name: name, from: template);
    requestCanvasFit();
  }

  /// Starts a new container-preview document in its own workspace entry —
  /// the preview counterpart of [newDocument].
  void newPreviewDocument({
    String? name,
    String? runtimeId,
    HuiPreviewDoc? from,
    String? folderId,
  }) {
    if (!workspace.canWrite) {
      _failWorkspaceProtected();
      return;
    }
    flushAutosave();
    final HuiPreviewDoc next = from ?? HuiPreviewDoc();
    final String title = name ?? huiDefaultMenuId;
    final String id = _availableRuntimeId(
      DocumentTypes.containerPreview.kind,
      runtimeId ?? title,
    );
    workspace.create(
      title: title,
      runtimeId: id,
      json: encodeHuiPreviewDoc(next),
      kind: DocumentTypes.containerPreview.kind,
      folderId: folderId,
    );
    _adoptPreview(next, id);
  }

  /// Starts a new Gloss document (hologram, animation or scoreboard) in its
  /// own workspace entry — the Gloss counterpart of [newDocument]. [from] is
  /// a template model; without one the kind's blank applies.
  void newGlossDocument(
    GlossDocumentTypeAdapter type, {
    String? name,
    GlossDoc? from,
    String? folderId,
  }) {
    if (!workspace.canWrite) {
      _failWorkspaceProtected();
      return;
    }
    final WorkspaceDoc? existing = _fixedGlossDocument(type);
    if (existing != null) {
      if (openDocument(existing.id) && from != null) {
        replaceGlossDoc('change template', from);
      }
      return;
    }
    flushAutosave();
    final GlossDoc next = from ?? type.newBlank();
    final String title = name ?? type.defaultDocumentName;
    final String id =
        type.fixedRuntimeId ??
        _availableRuntimeId(type.kind, sanitizeMenuId(title));
    workspace.create(
      title: id,
      runtimeId: id,
      json: type.encodeDoc(next),
      kind: type.kind,
      folderId: folderId,
    );
    _adoptDocument(type, AdoptedDocument(editorId: id, model: next));
  }

  WorkspaceDoc? _fixedGlossDocument(GlossDocumentTypeAdapter type) {
    final String? id = type.fixedRuntimeId;
    if (id == null) return null;
    // The active entry's kind and id are written by autosave; an in-place
    // import inside the autosave delay would otherwise match the kind it
    // replaced.
    flushAutosave(notify: false);
    for (final WorkspaceDoc document in workspace.docs) {
      if (document.kind == type.kind && document.runtimeId == id) {
        return document;
      }
    }
    return null;
  }

  void newPanelDocument({
    String? name,
    String? folderId,
    String? scopeFolderId,
  }) {
    if (!workspace.canWrite) {
      _failWorkspaceProtected();
      return;
    }
    flushAutosave();
    workspace.create(
      title: name ?? huiText('Menu flow map'),
      runtimeId: null,
      json: encodeWorkspacePanel(
        WorkspacePanelData(scopeFolderId: scopeFolderId),
      ),
      kind: DocumentTypes.panel.kind,
      folderId: folderId,
    );
    _adoptActiveDocument();
  }

  bool updatePanel(
    WorkspacePanelData panel, {
    bool coalesce = true,
    String label = 'change world panel',
  }) {
    if (!isPanelDoc || !workspace.canWrite) return false;
    final String before = _snapshot();
    final Map<String, dynamic>? authored = decodeWorkspacePanel(before)
        .data
        .runtimeBoard;
    final Map<String, dynamic>? baseline = panelDoc?.runtimeBoard;
    final Map<String, dynamic>? edited = panel.runtimeBoard;
    final WorkspacePanelData nextPanel =
        authored == null || baseline == null || edited == null
        ? panel
        : panel.copyWith(
            runtimeBoard: jsonDecode(
              AuthoredSource(
                jsonEncode(authored),
                jsonEncode(baseline),
                inherits: _activePresets.applies('panel', jsonEncode(authored)),
              ).encode(jsonEncode(edited)),
            ) as Map<String, dynamic>,
          );
    final String next = encodeWorkspacePanel(nextPanel);
    if (before == next) return true;
    final bool saved = workspace.updateActive(json: next);
    if (saved) {
      _pushUndo(label, before, coalesce: coalesce);
      _lastSavedAt = DateTime.now();
      _documentRevision++;
    }
    _notify();
    return saved;
  }

  /// Templates apply as a brand new document.
  void createDocumentFromPreview(String name, HuiPreviewDoc template) {
    newPreviewDocument(name: name, from: template);
    requestCanvasFit();
  }

  /// Closes the open document and shows the empty workspace.
  void closeDocument() {
    flushAutosave();
    if (workspace.close()) _adoptEmptyWorkspace();
  }

  bool openDocument(String docId, {bool refresh = false}) {
    final WorkspaceDoc? target = workspace.byId(docId);
    if (target == null) return false;
    if (docId == workspace.activeId) {
      if (refresh) _adoptActiveDocument();
      return true;
    }
    if (!refresh) flushAutosave();
    if (!workspace.switchTo(docId)) return false;
    _adoptActiveDocument();
    return true;
  }

  WorkspaceDoc? duplicateDocument(String docId) {
    final WorkspaceDoc? source = workspace.byId(docId);
    if (source == null || !workspace.canWrite) return null;
    if (DocumentTypeRegistry.of(source.kind).fixedRuntimeId != null) {
      return null;
    }
    flushAutosave();
    final String? runtimeId = source.runtimeId == null
        ? null
        : _availableRuntimeId(source.kind, source.runtimeId!);
    final WorkspaceDoc copy = workspace.create(
      title: huiText('{title} copy', <String, Object?>{'title': source.title}),
      runtimeId: runtimeId,
      json: DocumentTypeRegistry.of(source.kind)
          .duplicateJson(source, workspace),
      kind: source.kind,
      folderId: source.folderId,
      presetContext: source.presetContext,
    );
    _adoptActiveDocument();
    return copy;
  }

  bool deleteDocument(String docId) {
    final bool wasActive = docId == workspace.activeId;
    if (!workspace.delete(docId)) return false;
    // The last document going leaves an empty library; only a first visit
    // seeds the sample document.
    if (workspace.isEmpty) {
      _documentDirty = false;
      _documentPersistedInWorkspace = false;
      adoptEmptyWorkspace();
    } else if (wasActive) {
      _documentDirty = false;
      _documentPersistedInWorkspace = false;
      _adoptActiveDocument();
    } else {
      _notify();
    }
    return true;
  }

  void adoptEmptyWorkspace() {
    _keepWorkspaceEmpty = true;
    workspace.write(EditorStore.emptyWorkspaceKey, 'true');
    _adoptActiveDocument();
  }
}
