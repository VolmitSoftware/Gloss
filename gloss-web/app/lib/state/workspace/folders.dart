part of '../workspace.dart';

/// The folders and what is in them.
extension WorkspaceFolders on Workspace {
  List<WorkspaceFolder> childFolders(String? parentId) =>
      List<WorkspaceFolder>.unmodifiable(
        _folders.where((WorkspaceFolder folder) => folder.parentId == parentId),
      );

  List<WorkspaceDoc> documentsInFolder(String? folderId) =>
      List<WorkspaceDoc>.unmodifiable(
        _docs.where((WorkspaceDoc doc) => doc.folderId == folderId),
      );

  WorkspaceFolder createFolder({required String title, String? parentId}) {
    _requireReady();
    _requireWritable();
    final String? canonicalParent = folderById(parentId)?.id;
    final WorkspaceFolder folder = WorkspaceFolder(
      id: _newUniqueId(<String>{
        for (final WorkspaceFolder folder in _folders) folder.id,
      }),
      title: normalizeWorkspaceTitle(title, fallback: 'Folder'),
      parentId: canonicalParent,
      updatedAt: _stamp(),
    );
    _folders.add(folder);
    save();
    notifyListeners();
    return folder;
  }

  bool renameFolder(String id, String title) {
    if (!canWrite) return false;
    final WorkspaceFolder? folder = folderById(id);
    if (folder == null) return false;
    final String normalized = normalizeWorkspaceTitle(
      title,
      fallback: 'Folder',
    );
    if (folder.title == normalized) return true;
    folder.title = normalized;
    folder.updatedAt = _stamp();
    save();
    notifyListeners();
    return true;
  }

  bool moveFolder(String id, String? parentId) {
    if (!canWrite) return false;
    final WorkspaceFolder? folder = folderById(id);
    if (folder == null) return false;
    final String? canonicalParent = parentId == null
        ? null
        : folderById(parentId)?.id;
    if (parentId != null && canonicalParent == null) return false;
    if (canonicalParent == id || _isDescendant(canonicalParent, id)) {
      return false;
    }
    if (folder.parentId == canonicalParent) return true;
    folder.parentId = canonicalParent;
    folder.updatedAt = _stamp();
    save();
    notifyListeners();
    return true;
  }

  bool deleteFolder(String id) {
    if (!canWrite) return false;
    final WorkspaceFolder? folder = folderById(id);
    if (folder == null) return false;
    final String? replacement = folder.parentId;
    for (final WorkspaceDoc doc in _docs) {
      if (doc.folderId == id) doc.folderId = replacement;
    }
    for (final WorkspaceFolder child in _folders) {
      if (child.parentId == id) child.parentId = replacement;
    }
    _folders.remove(folder);
    save();
    notifyListeners();
    return true;
  }

  /// Puts back a folder [deleteFolder] took. [documents] and [folders] are the
  /// ids of what stood in it; those that still exist go back.
  bool restoreFolder(
    WorkspaceFolder folder, {
    int? at,
    Set<String> documents = const <String>{},
    Set<String> folders = const <String>{},
  }) {
    if (!canWrite || folderById(folder.id) != null) return false;
    if (folderById(folder.parentId) == null) folder.parentId = null;
    _folders.insert((at ?? _folders.length).clamp(0, _folders.length), folder);
    for (final WorkspaceDoc document in _docs) {
      if (documents.contains(document.id)) document.folderId = folder.id;
    }
    for (final WorkspaceFolder child in _folders) {
      if (folders.contains(child.id) && !_isDescendant(folder.id, child.id)) {
        child.parentId = folder.id;
      }
    }
    save();
    notifyListeners();
    return true;
  }
}
