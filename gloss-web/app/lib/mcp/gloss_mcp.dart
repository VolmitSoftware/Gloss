/// What a program on this computer may see and prepare.
library;

import 'dart:async';
import 'dart:convert';

import 'package:mcp_link/mcp_link.dart';

import '../l10n/hui_localizations.dart';
import '../session/editor_session.dart';
import '../state/workspace.dart';
import 'edit_tools.dart';
import 'knowledge_tools.dart';
import 'picture_tools.dart';
import 'play_tools.dart';
import 'reading_tools.dart';
import 'reference_tools.dart';
import 'surface.dart';
import 'view_tools.dart';
import 'workspace_files.dart';

/// The access is off after every start, and goes off when the person leaves the
/// workspace.
final class GlossMcp {
  GlossMcp(this._session) {
    _session.addListener(_look);
  }

  final EditorSession _session;
  late final WorkspaceFiles _files = WorkspaceFiles(_session);
  late final ReadingTools _reading = ReadingTools(_files);
  late final KnowledgeTools _knowledge = KnowledgeTools(_files);
  late final ReferenceTools _references = ReferenceTools(_files);
  late final EditTools _edits = EditTools(_files, _references);
  late final ViewTools _views = ViewTools(_files);
  late final PictureTools _pictures = PictureTools(_files, _views);
  late final PlayTools _plays = PlayTools(_files);
  late final McpLink link = McpLink(
    surface: glossSurface,
    answer: _answer,
    host: _session.host.link,
    fault: Zone.current.handleUncaughtError,
  );
  Workspace? _place;

  void _look() {
    final Workspace? now = _session.place == Place.editor
        ? _session.open?.workspace
        : null;
    if (identical(now, _place)) return;
    _place = now;
    _edits.forget();
    if (link.access != Access.off) link.choose(Access.off);
  }

  Future<Json> _answer(ToolCall call) async {
    _files.settle();
    return switch (call.tool) {
      'project' => _reading.project(link.access),
      'list' => _reading.list(call),
      'search' => _reading.search(call),
      'read' => await _reading.read(call),
      'schema' => await _knowledge.schema(call),
      'catalog' => await _knowledge.catalog(call),
      'references' => await _references.references(call),
      'validate' => await _reading.validate(call),
      'views' => _views.views(),
      'viewport' => await _pictures.viewport(),
      'render' => await _pictures.render(call),
      'play' => await _plays.play(call),
      'open' => await _views.open(call),
      'edit' => await _edits.edit(call),
      'create' => await _edits.create(call),
      'rename' => await _edits.rename(call),
      'delete' => await _edits.delete(call),
      'undo' => _edits.undo(call),
      'redo' => _edits.redo(call),
      _ => throw const Refusal('Unknown tool.'),
    };
  }

  /// Saves the program with the key of this browser in it.
  Future<void> download() async {
    final String template;
    try {
      template = await _session.host.files.text(glossSurface.file);
    } catch (_) {
      _session.messages.problem(
        huiText('Could not download {fileName}', <String, Object?>{
          'fileName': glossSurface.file,
        }),
        slot: 'file',
      );
      return;
    }
    await _session.saveFile(
      glossSurface.file,
      utf8.encode(link.fileFrom(template)),
      type: 'text/javascript',
    );
  }

  void copy(String command) => unawaited(_session.copy(command));

  void dispose() {
    _session.removeListener(_look);
    link.dispose();
  }
}
