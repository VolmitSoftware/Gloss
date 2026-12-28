import 'package:mcp_link/mcp_link.dart' show Json, Refusal;

import '../dialogs/store_answers.dart';
import '../doctype/doctype.dart' show UnreadReason;
import '../logic/validation.dart';
import '../model/json_codec.dart' show huiWriteJson;
import '../services/server/storage_area.dart';
import '../services/storage_service.dart' show MemoryStorage;
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import 'workspace_files.dart';

/// The documents of a workspace once more, to see what a change does before
/// the person's own ones get it. Nothing in here is stored or drawn.
final class Trial {
  Trial(this._open)
    : workspace = Workspace(
        read: (String key) => null,
        write: (String key, String value) => true,
        autoLoad: false,
        key: 'gloss.workspace.trial',
      ) {
    final bool filled = workspace.applyBatch(
      documents: <WorkspaceDoc>[
        for (final WorkspaceDoc each in _open.workspace.docs)
          // The folders of the library say nothing about a document.
          copyOfDocument(each)..folderId = null,
      ],
    );
    if (!filled) throw StateError('The documents could not be copied.');
    store = EditorStore(
      workspace: workspace,
      catalogs: _open.store.catalogs,
      images: _open.images,
      filters: _open.store.filters,
      seedDocument: false,
    );
  }

  final OpenWorkspace _open;
  final Workspace workspace;
  late final EditorStore store;

  /// The editor of [shown] once more with [document] open, with a sample and a
  /// clock of its own.
  EditorSession sessionOn(EditorSession shown, WorkspaceDoc document) =>
      shown.beside(
        OpenWorkspace(
          workspace: workspace,
          images: _open.images,
          store: store..openDocument(document.id),
          ofTab: StorageAreaKeyValueStore(MemoryStorage()),
        ),
      );

  List<WorkspaceDoc> get documents => workspace.docs;
  WorkspaceDoc? byId(String id) => workspace.byId(id);

  /// Does [change] as the editor does it, or says why the editor refuses.
  T run<T>(T Function(EditorStore store, Workspace workspace) change) {
    final ({T result, String? problem}) answer = answered(
      store,
      () => change(store, workspace),
    );
    if (answer.problem case final String problem) {
      throw Refusal('Not changed. $problem');
    }
    return answer.result;
  }

  /// What is not as in the workspace, by the id of the document. Null stands
  /// for one that is gone.
  Map<String, WorkspaceDoc?> get changes => <String, WorkspaceDoc?>{
    for (final WorkspaceDoc each in _open.workspace.docs)
      if (!sameDocument(each, byId(each.id))) each.id: byId(each.id),
    for (final WorkspaceDoc each in documents)
      if (_open.workspace.byId(each.id) == null) each.id: each,
  };

  /// What is wrong in the document [id] after the change.
  List<HuiIssue> problemsOf(String id) {
    final WorkspaceDoc document = byId(id)!;
    // The store keeps a reading of the open one from before the change.
    store.closeDocument();
    final UnreadReason? unread = WorkspaceFiles.isMap(document)
        ? _panelRefusal(document)
        : store.refusalIn(document, document.json);
    return unread == null ? store.problemsOf(id) : <HuiIssue>[unread.issue];
  }

  /// The server knows a world panel by its identity, which only the one from
  /// before the change tells.
  UnreadReason? _panelRefusal(WorkspaceDoc map) {
    final WorkspaceDoc? before = _open.workspace.byId(map.id);
    final Json? panel = WorkspaceFiles.readFile(map);
    return before == null || panel == null
        ? null
        : _open.store.refusalIn(before, huiWriteJson(panel));
  }

  void dispose() {
    store.dispose();
    workspace.dispose();
  }
}
