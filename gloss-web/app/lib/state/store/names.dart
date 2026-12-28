part of '../editor_store.dart';

/// The name of the open document on the server.
extension StoreNames on EditorStore {
  /// Export file base name, always sanitized.
  String get menuId => _menuId;

  set menuId(String value) => setMenuId(value);

  void setMenuId(String value) {
    if (_unreadText != null) return;
    if (!_docType.hasRuntimeId || _docType.fixedRuntimeId != null) return;
    final String sanitized = sanitizeMenuId(value);
    if (sanitized == _menuId) return;
    _menuId = sanitized;
    _documentDirty = true;
    _documentRevision++;
    _scheduleSave();
    _notify();
  }

  bool renameDocumentRuntimeId(String documentId, String value) {
    final WorkspaceDoc? target = workspace.byId(documentId);
    if (target == null ||
        !target.kind.hasRuntimeId ||
        target.runtimeId == null) {
      return false;
    }
    final String previous = target.runtimeId!;
    final String next = sanitizeMenuId(value);
    final String? fixedId = DocumentTypeRegistry.of(target.kind).fixedRuntimeId;
    if (fixedId != null) return next == fixedId;
    if (previous == next) return true;
    final bool conflict = workspace.docs.any(
      (WorkspaceDoc document) =>
          document.id != target.id &&
          document.kind == target.kind &&
          document.runtimeId?.toLowerCase() == next.toLowerCase(),
    );
    if (conflict) {
      _fail('A {document} already uses "{id}".', <String, Object?>{
        'document': DocumentTypeRegistry.of(target.kind).noun,
        'id': next,
      });
      return false;
    }

    flushAutosave();
    if (target.kind != DocumentTypes.menu.kind) {
      final bool renamed = workspace.updateDocuments(<WorkspaceDocumentUpdate>[
        WorkspaceDocumentUpdate(documentId: target.id, runtimeId: next),
      ]);
      if (renamed && workspace.activeId == target.id) {
        _menuId = next;
        _notify();
      }
      return renamed;
    }
    return _renameMenuProject(target, previous, next);
  }

  bool _renameMenuProject(WorkspaceDoc target, String previous, String next) {
    final List<WorkspaceDocumentUpdate> updates = <WorkspaceDocumentUpdate>[];
    int navigationLinks = 0;
    int panelRoots = 0;

    for (final WorkspaceDoc document in workspace.docs) {
      final MenuRenameRewrite rewrite = DocumentTypeRegistry.of(document.kind)
          .rewriteForMenuRename(document, previous, next);
      final String? failure = rewrite.failure;
      if (failure != null) {
        _failResolved(() => rewrite.failure ?? failure);
        return false;
      }
      navigationLinks += rewrite.navigationLinks;
      panelRoots += rewrite.panelRoots;
      if (rewrite.json != null || document.id == target.id) {
        updates.add(
          WorkspaceDocumentUpdate(
            documentId: document.id,
            runtimeId: document.id == target.id ? next : null,
            json: rewrite.json,
          ),
        );
      }
    }

    if (!workspace.updateDocuments(updates)) {
      _fail('The workspace could not save the menu rename.');
      return false;
    }
    if (updates.any(
      (WorkspaceDocumentUpdate update) =>
          update.documentId == workspace.activeId,
    )) {
      _adoptActiveDocument();
    } else {
      _notify();
    }
    final List<String> effects = <String>[
      if (navigationLinks > 0)
        huiPlural(
          'workspace.rename.navigation-links',
          navigationLinks,
          oneEnglish: '{count} navigation link',
          otherEnglish: '{count} navigation links',
        ),
      if (panelRoots > 0)
        huiPlural(
          'workspace.rename.panel-roots',
          panelRoots,
          oneEnglish: '{count} world-panel root',
          otherEnglish: '{count} world-panel roots',
        ),
    ];
    if (effects.isEmpty) {
      _inform('Renamed {previous} to {next}', <String, Object?>{
        'previous': previous,
        'next': next,
      });
    } else {
      _inform(
        'Renamed {previous} to {next} and updated {effects}',
        <String, Object?>{
          'previous': previous,
          'next': next,
          'effects': effects.join(huiText(' and ')),
        },
      );
    }
    return true;
  }
}
