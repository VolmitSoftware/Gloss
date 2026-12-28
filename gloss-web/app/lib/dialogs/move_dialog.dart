import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../frame/dialog_box.dart';
import '../frame/dialogs.dart';
import '../frame/kit_words.dart';
import '../l10n/hui_localizations.dart';
import '../library/folder_actions.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import '../state/workspace.dart';
import 'dialog_parts.dart';

/// Chooses the folder that documents, or folders, go into.
class MoveDialog extends StatefulWidget {
  const MoveDialog({required this.documentIds, super.key});

  /// Ids of documents and of folders.
  final List<String> documentIds;

  @override
  State<MoveDialog> createState() => _MoveDialogState();
}

class _MoveDialogState extends State<MoveDialog> {
  static const String _root = 'move-root';
  static const String _search = 'move-search';

  final WorkListPlace _place = WorkListPlace();
  String _query = '';
  String? _chosen;
  Object? _naming;

  static String _row(String? folder) =>
      folder == null ? _root : 'move-folder-$folder';

  /// Every folder that they can go into, each under the one that holds it.
  List<(WorkspaceFolder, int)> _folders(Workspace workspace) {
    final Set<String> moved = widget.documentIds.toSet();
    final String query = _query.trim().toLowerCase();
    final List<(WorkspaceFolder, int)> found = <(WorkspaceFolder, int)>[];
    final Set<String> seen = <String>{};
    void look(String? parent, int depth) {
      final List<WorkspaceFolder> children =
          List<WorkspaceFolder>.of(workspace.childFolders(parent))..sort(
            (WorkspaceFolder a, WorkspaceFolder b) =>
                a.title.toLowerCase().compareTo(b.title.toLowerCase()),
          );
      for (final WorkspaceFolder folder in children) {
        if (moved.contains(folder.id) || !seen.add(folder.id)) continue;
        if (query.isEmpty || folder.title.toLowerCase().contains(query)) {
          found.add((folder, query.isEmpty ? depth : 0));
        }
        look(folder.id, depth + 1);
      }
    }

    look(null, 0);
    return found;
  }

  /// The first hit is chosen with the search, so that Enter can take it.
  void _find(Workspace workspace, String query) => setState(() {
    _query = query;
    if (query.trim().isEmpty) return;
    final List<String> hits = <String>[
      for (final (WorkspaceFolder folder, int _) in _folders(workspace))
        folder.id,
    ];
    if (hits.isNotEmpty && !hits.contains(_chosen)) _chosen = hits.first;
  });

  void _create(OpenWorkspace open) {
    final WorkspaceFolder folder = open.workspace.createFolder(
      title: huiText('New folder'),
      parentId: _chosen,
    );
    setState(() {
      _query = '';
      _chosen = folder.id;
    });
    final PageWindow window = PageWindow.of(context);
    window.afterBuild(() {
      if (!mounted) return;
      _place.show(_row(folder.id));
      window.afterBuild(() {
        if (mounted) setState(() => _naming = Object());
      });
    });
  }

  void _move(EditorSession session) {
    DialogScope.of(context).close();
    FolderActions(session).move(widget.documentIds, _chosen);
  }

  @override
  Widget build(BuildContext context) => WatchOpen<int>(
    also: (EditorSession _, OpenWorkspace open) => <Listenable>[open.workspace],
    pick: (EditorSession _, OpenWorkspace open) =>
        open.workspace.contentRevision,
    builder: (BuildContext context, OpenWorkspace open, int _) =>
        _dialog(EditorScope.of(context), open),
  );

  Widget _dialog(EditorSession session, OpenWorkspace open) {
    final List<(WorkspaceFolder, int)> folders = _folders(open.workspace);
    final bool root = _query.trim().isEmpty;
    final Map<String, String?> targets = <String, String?>{
      if (root) _root: null,
      for (final (WorkspaceFolder folder, int _) in folders)
        _row(folder.id): folder.id,
    };
    final List<String> ids = targets.keys.toList();
    final FolderActions actions = FolderActions(session);
    final bool moves =
        (root || ids.contains(_row(_chosen))) &&
        actions.canMove(widget.documentIds, _chosen);
    return DialogBox(
      title: huiText('Move to folder'),
      width: 460,
      actions: <Widget>[
        Button.outline(
          label: huiText('Cancel'),
          onPressed: DialogScope.of(context).close,
        ),
        Button(
          label: huiText('Move'),
          disabled: !moves,
          onPressed: () => _move(session),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: <Widget>[
          DialogLine(
            children: <Widget>[
              Expanded(
                child: WorkSearch(
                  id: _search,
                  label: huiText('Search folders'),
                  clearLabel: huiText('Clear search'),
                  value: _query,
                  autofocus: true,
                  matches: folders.length,
                  onChanged: (String query) => _find(open.workspace, query),
                  onSubmitted: moves ? () => _move(session) : null,
                  onKey: (KeyPress press) {
                    if (press.key != BoxKey.arrowDown || ids.isEmpty) {
                      return false;
                    }
                    _place.show(ids.first, focuses: true);
                    return true;
                  },
                ),
              ),
              IconButton(
                icon: ArcaneIcon.folderPlus(size: IconSize.sm),
                size: ButtonSize.iconSm,
                tooltip: huiText('New folder'),
                onPressed: () => _create(open),
              ),
            ],
          ),
          DialogRoom(
            height: 320,
            taken: 190,
            child: ids.isEmpty
                ? WorkEmpty(
                    title: huiText('Nothing matches'),
                    icon: ArcaneIcon.search,
                  )
                : WorkLongList(
                    label: huiText('Folders'),
                    words: KitWords.list,
                    place: _place,
                    ids: ids,
                    row: (int index) {
                      final String id = ids[index];
                      final String? target = targets[id];
                      final (WorkspaceFolder, int)? folder = target == null
                          ? null
                          : folders[index - (root ? 1 : 0)];
                      return WorkRow(
                        id: id,
                        name: folder?.$1.title ?? huiText('Workspace root'),
                        depth: folder?.$2 ?? 0,
                        leading: folder == null
                            ? ArcaneIcon.house(size: IconSize.sm)
                            : ArcaneIcon.folder(size: IconSize.sm),
                        active: target == _chosen,
                        onTap: () => setState(() => _chosen = target),
                        onRename: folder == null
                            ? null
                            : (String name) => actions.rename(target!, name),
                        renames: target != null && target == _chosen
                            ? _naming
                            : null,
                        renameLabel: huiText('Name'),
                      );
                    },
                    onKey: (KeyPress press, String id) {
                      // Enter on the chosen one takes it.
                      if (press.key != BoxKey.enter ||
                          targets[id] != _chosen ||
                          !moves) {
                        return false;
                      }
                      _move(session);
                      return true;
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
