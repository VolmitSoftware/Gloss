part of '../workspace.dart';

/// Many documents changed at once, or not at all.
extension WorkspaceBatches on Workspace {
  bool updateDocuments(List<WorkspaceDocumentUpdate> updates) {
    if (!canWrite || updates.isEmpty) return false;
    final Set<String> ids = <String>{};
    for (final WorkspaceDocumentUpdate update in updates) {
      if (!ids.add(update.documentId)) return false;
      final WorkspaceDoc? document = byId(update.documentId);
      if (document == null) return false;
      if (update.runtimeId != null && !document.kind.hasRuntimeId) return false;
      if (update.json != null && !_isJson(update.json!)) return false;
    }

    bool changed = false;
    for (final WorkspaceDocumentUpdate update in updates) {
      final WorkspaceDoc document = byId(update.documentId)!;
      bool documentChanged = false;
      if (update.runtimeId != null) {
        final String canonical = sanitizeMenuId(update.runtimeId!);
        if (canonical != document.runtimeId) {
          document.runtimeId = canonical;
          documentChanged = true;
        }
      }
      if (update.json != null && update.json != document.json) {
        document.json = update.json!;
        documentChanged = true;
      }
      if (documentChanged) {
        document.updatedAt = _stamp();
        changed = true;
      }
    }
    if (!changed) return true;
    final bool stored = save();
    notifyListeners();
    return stored;
  }

  /// Adds [folders] and [documents] (fresh ids, each folder existing or
  /// added here), applies [updates] and deletes [removals], all in one
  /// save. The live documents change in place, so an edit saved while the
  /// caller waited is never undone. False when the batch is invalid or the
  /// workspace cannot write.
  bool applyBatch({
    List<WorkspaceFolder> folders = const <WorkspaceFolder>[],
    List<WorkspaceDoc> documents = const <WorkspaceDoc>[],
    List<WorkspaceDocumentUpdate> updates = const <WorkspaceDocumentUpdate>[],
    Set<String> removals = const <String>{},
  }) {
    if (!canWrite) return false;
    if (folders.isEmpty &&
        documents.isEmpty &&
        updates.isEmpty &&
        removals.isEmpty) {
      return true;
    }
    final Set<String> used = <String>{
      for (final WorkspaceDoc doc in _docs) doc.id,
      for (final WorkspaceFolder folder in _folders) folder.id,
    };
    final Set<String> folderIds = <String>{
      for (final WorkspaceFolder folder in _folders) folder.id,
    };
    for (final WorkspaceFolder folder in folders) {
      if (!isWorkspaceUuid(folder.id) || !used.add(folder.id)) return false;
      if (folder.parentId != null && !folderIds.contains(folder.parentId)) {
        return false;
      }
      folderIds.add(folder.id);
    }
    for (final WorkspaceDoc doc in documents) {
      if (!isWorkspaceUuid(doc.id) || !used.add(doc.id) || !_isJson(doc.json)) {
        return false;
      }
      if (doc.folderId != null && !folderIds.contains(doc.folderId)) {
        return false;
      }
    }
    final Set<String> updated = <String>{};
    for (final WorkspaceDocumentUpdate update in updates) {
      if (!updated.add(update.documentId) ||
          removals.contains(update.documentId)) {
        return false;
      }
      final WorkspaceDoc? document = byId(update.documentId);
      if (document == null) return false;
      if (update.runtimeId != null && !document.kind.hasRuntimeId) return false;
      if (update.json != null && !_isJson(update.json!)) return false;
    }

    for (final WorkspaceFolder folder in folders) {
      folder.updatedAt = _stamp();
      _folders.add(folder);
    }
    for (final WorkspaceDoc doc in documents) {
      doc.updatedAt = _stamp();
      _docs.add(doc);
    }
    for (final WorkspaceDocumentUpdate update in updates) {
      final WorkspaceDoc document = byId(update.documentId)!;
      bool documentChanged = false;
      if (update.runtimeId != null) {
        final String canonical = sanitizeMenuId(update.runtimeId!);
        if (canonical != document.runtimeId) {
          document.runtimeId = canonical;
          documentChanged = true;
        }
      }
      if (update.json != null && update.json != document.json) {
        document.json = update.json!;
        documentChanged = true;
      }
      if (documentChanged) document.updatedAt = _stamp();
    }
    if (removals.isNotEmpty) {
      _docs.removeWhere((WorkspaceDoc doc) => removals.contains(doc.id));
    }
    if (_activeId == null || byId(_activeId) == null) {
      _activeId = _docs.isEmpty ? null : recent.first.id;
    }
    final bool stored = save();
    notifyListeners();
    return stored;
  }
}
