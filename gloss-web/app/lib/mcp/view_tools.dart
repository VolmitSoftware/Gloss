/// What the person sees, and turning the page to something.
library;

import 'package:mcp_link/mcp_link.dart';

import '../config/kind_groups.dart';
import '../kinds/flow_map/panel_document.dart' show panelRoot;
import '../logic/validation.dart';
import '../problems/problems_panel.dart' show showProblem;
import '../property/json_path.dart';
import '../session/editor_session.dart';
import '../session/editor_ui.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import 'workspace_files.dart';

/// The tabs of a document, as the page calls them.
const Map<String, EditorView> _tabs = <String, EditorView>{
  'design': EditorView.visual,
  'properties': EditorView.properties,
  'play': EditorView.preview,
  'code': EditorView.code,
};

final class ViewTools {
  const ViewTools(this._files);

  final WorkspaceFiles _files;

  EditorSession get _session => _files.session;
  EditorUi get _ui => _session.ui;

  Json views() {
    final EditorStore store = _files.store;
    final WorkspaceDoc? open = _files.workspace.active;
    return <String, Object?>{
      'views': const <String>['document', 'world'],
      'shows': _ui.inWorld
          ? 'world'
          : open == null
          ? 'nothing'
          : 'document',
      'mode': _session.mode.name,
      if (_ui.sideShown) 'side': _ui.side.name,
      if (open != null) ...<String, Object?>{
        'document': _files.pathOf(open),
        'tabs': <String>[
          for (final MapEntry<String, EditorView> each in _tabs.entries)
            if (store.supportsView(each.value)) each.key,
        ],
        if (!_ui.inWorld)
          'tab': _tabs.entries
              .firstWhere(
                (MapEntry<String, EditorView> each) => each.value == store.view,
              )
              .key,
        'part': ?_partShown,
      },
      if (_busy) 'dialogOpen': true,
    };
  }

  /// The place of the part that Properties shows.
  String? get _partShown => switch (_session.openPart) {
    final part? when !part.ref.isDocument => pointerOf(
      (part.context.root.from(panelRoot) ?? part.context.root).steps,
    ),
    _ => null,
  };

  bool get _busy => _ui.covered || _ui.renaming != null;

  Future<Json> open(ToolCall call) async {
    if (_busy) throw Refusal.busy;
    final String? path = call.text('path'), view = call.text('view');
    final String? side = call.text('side');
    if (path != null && view != null ||
        path == null && view == null && side == null) {
      throw const Refusal('Name a path, a view or a side.');
    }
    if (path == null && (call.text('at') ?? call.text('tab')) != null) {
      throw const Refusal('at and tab go with path.');
    }
    if (side == SideTab.changes.name && _files.open.sync == null) {
      throw const Refusal('This workspace has no server.');
    }
    if (path != null) await _openDocument(call, path);
    if (view != null) _session.showWorld();
    if (side != null) _ui.showTab(SideTab.values.byName(side));
    return views();
  }

  Future<void> _openDocument(ToolCall call, String path) async {
    final WorkspaceDoc document = await _files.documentAt(path);
    call.check();
    if (_busy) throw Refusal.busy;
    if (!listedInMode(document, advanced: _session.advanced)) {
      throw Refusal(
        'Simple does not show $path. Ask the person to switch to Advanced.',
      );
    }
    final String? at = call.text('at'), tab = call.text('tab');
    final Json? file = at == null ? null : _files.neededFile(document);
    if (at != null) readAt(file, at);
    _session.documents.open(document.id);
    if (tab != null) {
      final EditorView? wanted = _tabs[tab];
      if (wanted == null || !_files.store.supportsView(wanted)) {
        throw Refusal(
          '$path is open, but it has no tab $tab. gloss_views lists them.',
        );
      }
      _session.showView(wanted);
    }
    if (at != null) showPlace(_session, document, file, at);
  }
}

/// Opens the part of [document] that has the place [at] of its [file].
void showPlace(
  EditorSession session,
  WorkspaceDoc document,
  Json? file,
  String at,
) {
  final JsonPath place = JsonPath.of(stepsTo(file, at));
  showProblem(
    session,
    document.id,
    HuiIssue(
      severity: HuiSeverity.info,
      path:
          (WorkspaceFiles.isMap(document) ? panelRoot.join(place) : place).text,
      message: '',
    ),
  );
}
