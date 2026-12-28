import '../l10n/hui_localizations.dart';
import '../session/editor_session.dart';
import '../session/editor_ui.dart';
import '../session/open_workspace.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import 'library_list.dart';

/// What can be done with the folders of the open workspace. Each says what it
/// did, with Undo.
final class FolderActions {
  const FolderActions(this._session);

  final EditorSession _session;

  OpenWorkspace get _open => _session.open!;
  Workspace get _workspace => _open.workspace;

  /// Makes a folder in [parentId] and opens the field for its name.
  void create({String? parentId}) {
    if (_open.readOnly) return;
    final WorkspaceFolder folder = _workspace.createFolder(
      title: huiText('New folder'),
      parentId: parentId,
    );
    _open.store.library = LibraryOrder.folders;
    _session.ui.rename(folder.id, at: RenameAt.library);
  }

  void rename(String id, String title) {
    if (title.trim().isNotEmpty) _workspace.renameFolder(id, title.trim());
  }

  /// Deletes a folder. What was in it moves up to where it stood.
  void delete(String id) {
    final OpenWorkspace open = _open;
    final WorkspaceFolder? folder = _workspace.folderById(id);
    if (folder == null) return;
    final int at = _workspace.folders.indexWhere(
      (WorkspaceFolder other) => other.id == id,
    );
    final String? parent = folder.parentId;
    final Set<String> documents = <String>{
      for (final WorkspaceDoc document in _workspace.documentsInFolder(id))
        document.id,
    };
    final Set<String> folders = <String>{
      for (final WorkspaceFolder child in _workspace.childFolders(id)) child.id,
    };
    if (!_workspace.deleteFolder(id)) return;
    _session.messages.undo(
      documents.isEmpty
          ? huiText('Deleted folder {folder}', <String, Object?>{
              'folder': folder.title,
            })
          : huiPlural(
              'library.folder_deleted',
              documents.length,
              oneEnglish: 'Deleted folder {folder}, {count} document moved up',
              otherEnglish:
                  'Deleted folder {folder}, {count} documents moved up',
              arguments: <String, Object?>{'folder': folder.title},
            ),
      () {
        folder.parentId = parent;
        open.workspace.restoreFolder(
          folder,
          at: at,
          documents: documents,
          folders: folders,
        );
      },
      slot: 'document',
    );
  }

  /// Whether moving [ids], documents and folders, to [folderId] changes
  /// anything and can be done.
  bool canMove(Iterable<String> ids, String? folderId) => ids.any((String id) {
    if (_workspace.byId(id) case final WorkspaceDoc document) {
      return document.folderId != folderId;
    }
    final WorkspaceFolder? folder = _workspace.folderById(id);
    return folder != null &&
        folder.parentId != folderId &&
        !_isInside(folderId, id);
  });

  bool _isInside(String? folderId, String id) {
    final Set<String> seen = <String>{};
    String? at = folderId;
    while (at != null && seen.add(at)) {
      if (at == id) return true;
      at = _workspace.folderById(at)?.parentId;
    }
    return false;
  }

  /// Moves documents and folders into [folderId], or to the top level.
  void move(Iterable<String> ids, String? folderId) {
    final OpenWorkspace open = _open;
    final Map<String, String?> documents = <String, String?>{};
    final Map<String, String?> folders = <String, String?>{};
    String name = '';
    for (final String id in ids) {
      if (_workspace.byId(id) case final WorkspaceDoc document) {
        final String? before = document.folderId;
        if (before == folderId) continue;
        if (!_workspace.moveDocument(id, folderId)) continue;
        documents[id] = before;
        name = document.title;
      } else if (_workspace.folderById(id) case final WorkspaceFolder folder) {
        final String? before = folder.parentId;
        if (before == folderId) continue;
        if (!_workspace.moveFolder(id, folderId)) continue;
        folders[id] = before;
        name = folder.title;
      }
    }
    final int count = documents.length + folders.length;
    if (count == 0) return;
    if (folderId != null) {
      _session.ui.setGroup(LibraryLine.folderLine(folderId), true);
    }
    final String target =
        _workspace.folderById(folderId)?.title ?? huiText('Workspace root');
    _session.messages.undo(
      count == 1
          ? huiText('Moved {name} to {folder}', <String, Object?>{
              'name': name,
              'folder': target,
            })
          : huiPlural(
              'library.moved',
              count,
              oneEnglish: 'Moved {count} entry to {folder}',
              otherEnglish: 'Moved {count} entries to {folder}',
              arguments: <String, Object?>{'folder': target},
            ),
      () {
        documents.forEach(open.workspace.moveDocument);
        folders.forEach(open.workspace.moveFolder);
      },
      slot: 'document',
    );
  }
}
