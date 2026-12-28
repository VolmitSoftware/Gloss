/// The documents of the open workspace, by the path of their file.
library;

import 'dart:async';
import 'dart:convert';

import 'package:mcp_link/mcp_link.dart';

import '../attention/problem_count.dart';
import '../doctype/doctype.dart';
import '../logic/validation.dart';
import '../model/json_codec.dart' show huiWriteJson;
import '../property/json_path.dart';
import '../services/editor_sync_controller.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../state/editor_store.dart';
import '../state/notifier.dart';
import '../state/workspace.dart';
import '../state/workspace_panel.dart';

/// The place that the checks call [path], as a JSON Pointer.
String placeOf(String path, Object? json) =>
    pointerOf(JsonPath.ofIssue(path, json).steps);

/// [pointer] as the steps of the editor, with numbers where [document] has a
/// list, or where it says nothing and the part is a number.
List<Object> stepsTo(Object? document, String pointer) {
  final List<Object> steps = <Object>[];
  Object? at = document;
  for (final String part in partsOf(pointer)) {
    final int? index = part == '-' ? 0 : int.tryParse(part);
    final Object step = at is Json || index == null ? part : index;
    at = JsonPath.of(<Object>[step]).read(at);
    steps.add(step);
  }
  return steps;
}

/// What a document was at the last look. The text is null while the server
/// has not sent it.
typedef _Look = ({
  String title,
  String? runtimeId,
  WorkspaceDocKind kind,
  String? text,
});

final class WorkspaceFiles {
  WorkspaceFiles(this.session);

  static const Refusal closed = Refusal(
    'No workspace is open. Ask the person to open one.',
  );
  static const Refusal stale = Refusal(
    'Stale revision. Read the project again.',
  );

  /// How long a call waits for what is on its way to the page.
  static const Duration _wait = Duration(seconds: 8);

  final EditorSession session;
  final String _visit = newSecret().substring(0, 6);

  OpenWorkspace get open => session.open ?? (throw closed);
  EditorStore get store => open.store;
  Workspace get workspace => open.workspace;

  // --- the state of the files -------------------------------------------------

  int _count = 1;
  late String _revision = '$_visit-1';
  Workspace? _seen;
  Map<String, _Look> _last = const <String, _Look>{};

  /// Names the state of the documents. Every change of one moves it, except
  /// for a text that comes from the server for the first time.
  String get revision {
    final Workspace workspace = this.workspace;
    final Map<String, _Look> now = <String, _Look>{
      for (final WorkspaceDoc each in workspace.docs)
        each.id: (
          title: each.title,
          runtimeId: each.runtimeId,
          kind: each.kind,
          text: isAway(each) ? null : each.json,
        ),
    };
    if (_seen != null && (!identical(_seen, workspace) || _moved(now))) {
      _revision = '$_visit-${++_count}';
    }
    _seen = workspace;
    _last = now;
    return _revision;
  }

  /// The documents are again what they were at [revision].
  void backTo(String revision) {
    this.revision;
    _revision = revision;
  }

  bool _moved(Map<String, _Look> now) =>
      now.length != _last.length ||
      now.entries.any((MapEntry<String, _Look> each) {
        final _Look? before = _last[each.key];
        final _Look after = each.value;
        return before == null ||
            before.title != after.title ||
            before.runtimeId != after.runtimeId ||
            before.kind != after.kind ||
            before.text != null && before.text != after.text;
      });

  /// Brings what somebody typed just now into the workspace.
  void settle() => session.open?.store.flushAutosave();

  /// Holds [call] to the revision that it was made for, and to a page where
  /// nobody is in the middle of something.
  void hold(ToolCall call) {
    settle();
    call.check();
    if (call.text('revision') != revision) throw stale;
    if (open.waiting) {
      throw const Refusal(
        'Another tab edits this workspace. Ask the person to go on in this one.',
      );
    }
    if (!workspace.canWrite) {
      throw Refusal(
        workspace.lastError ?? 'The browser stores nothing for this page now.',
      );
    }
    if (session.ui.covered || session.ui.renaming != null) throw Refusal.busy;
  }

  /// What somebody has typed for [document] and not used yet would be lost or
  /// overrun.
  void leaveTyped(WorkspaceDoc document) {
    final String path = pathOf(document);
    if (open.drafts.has(document.id)) {
      throw Refusal(
        'Somebody has typed code of $path that is not used yet. Ask the person to use it or to drop it.',
      );
    }
    final bool held =
        document.id == workspace.activeId &&
        session.ui.heldTexts.any(
          (String id) => session.window?.areaOf(id) != null,
        );
    if (held) {
      throw Refusal(
        'A field of $path holds a text that the document does not have. Ask the person to finish it.',
      );
    }
  }

  // --- the documents ------------------------------------------------------------

  (Workspace, int)? _pathsOf;
  Map<String, WorkspaceDoc> _byPath = const <String, WorkspaceDoc>{};
  Map<String, String> _paths = const <String, String>{};

  /// Every document by its path. Where several have the same one, the later
  /// ones go by their id in the workspace.
  Map<String, WorkspaceDoc> get byPath {
    final (Workspace, int) now = (workspace, workspace.contentRevision);
    if (_pathsOf == now) return _byPath;
    final Map<String, WorkspaceDoc> found = <String, WorkspaceDoc>{};
    for (final WorkspaceDoc each in workspace.docs) {
      final String path = session.documents.pathOf(each) ?? each.id;
      found[found.containsKey(path) ? each.id : path] = each;
    }
    _pathsOf = now;
    _paths = <String, String>{
      for (final MapEntry<String, WorkspaceDoc> each in found.entries)
        each.value.id: each.key,
    };
    return _byPath = found;
  }

  String pathOf(WorkspaceDoc document) {
    byPath;
    return _paths[document.id] ??
        session.documents.pathOf(document) ??
        document.id;
  }

  WorkspaceDoc entryAt(String path) =>
      byPath[path] ??
      (throw Refusal('No document $path. gloss_list has all paths.'));

  /// The document at [path], once its text is here.
  Future<WorkspaceDoc> documentAt(String path) async {
    final WorkspaceDoc document = entryAt(path);
    final EditorSyncController? sync = open.sync;
    if (sync != null && sync.isLoading(document.id)) {
      await _until(sync, () => !sync.isLoading(document.id));
      if (sync.isLoading(document.id)) {
        throw Refusal(
          '$path is not read from the server yet. Try again when gloss_project says that the server is online.',
        );
      }
      settle();
    }
    return entryAt(path);
  }

  /// Whether the text of [document] is still on its way from the server.
  bool isAway(WorkspaceDoc document) =>
      open.sync?.isLoading(document.id) ?? false;

  int get unread => workspace.docs.where(isAway).length;

  /// Waits for the lists of the game that come with the page.
  Future<void> listsRead() => _until(session, () => session.catalogs.loaded);

  static Future<void> _until(Listenable source, bool Function() holds) async {
    if (holds()) return;
    final Completer<void> done = Completer<void>();
    void look() {
      if (holds() && !done.isCompleted) done.complete();
    }

    source.addListener(look);
    final Timer end = Timer(_wait, () {
      if (!done.isCompleted) done.complete();
    });
    try {
      await done.future;
    } finally {
      end.cancel();
      source.removeListener(look);
    }
  }

  // --- their texts ----------------------------------------------------------------

  final Map<String, (String, Json?)> _read = <String, (String, Json?)>{};

  /// The file of [document] as Code shows it. For a flow map that is the world
  /// panel linked to it, and null without one.
  Json? fileOf(WorkspaceDoc document) {
    final (String, Json?)? known = _read[document.id];
    if (known != null && identical(known.$1, document.json)) return known.$2;
    final Json? file = readFile(document);
    _read[document.id] = (document.json, file);
    return file;
  }

  static Json? readFile(WorkspaceDoc document) => isMap(document)
      ? decodeWorkspacePanel(document.json).data.runtimeBoard
      : switch (jsonDecode(document.json)) {
          final Json json => json,
          _ => null,
        };

  Json neededFile(WorkspaceDoc document) =>
      fileOf(document) ??
      (throw Refusal(
        '${pathOf(document)} has no file. A flow map has one when a world panel is linked to it.',
      ));

  /// The text that the workspace keeps for [document] with [file] as its
  /// file.
  static String storedWith(WorkspaceDoc document, Json file) {
    if (!isMap(document)) return huiWriteJson(file);
    final WorkspacePanelData map = decodeWorkspacePanel(document.json).data;
    return encodeWorkspacePanel(
      map.copyWith(
        runtimeBoardId: switch (file['id']) {
          final String id => id,
          _ => map.runtimeBoardId,
        },
        runtimeBoard: file,
      ),
    );
  }

  static bool isMap(WorkspaceDoc document) =>
      document.kind == DocumentTypes.panel.kind;

  /// What waits for Publish or needs a choice, by the id of its document. The
  /// marks of the library follow a moment after an edit.
  Map<String, SyncDocState> get states => <String, SyncDocState>{
    for (final SyncChange each in open.sync?.changes ?? const <SyncChange>[])
      if (each.docId case final String id) id: each.state,
  };

  Json entryJson(WorkspaceDoc document, Map<String, SyncDocState> states) {
    final ProblemCount problems = open.problems.countOf(document.id);
    final SyncDocState? state = states[document.id];
    return <String, Object?>{
      'path': pathOf(document),
      'kind': document.kind.name,
      'id': ?document.runtimeId,
      if (document.title != document.runtimeId) 'name': document.title,
      if (problems.errors > 0) 'errors': problems.errors,
      if (problems.warnings > 0) 'warnings': problems.warnings,
      'waits': ?switch (state) {
        SyncDocState.changedHere || SyncDocState.conflict => 'changed',
        SyncDocState.added => 'new',
        SyncDocState.deleted => 'deleted',
        SyncDocState.changedOnServer || null => null,
      },
      if (state?.needsChoice ?? false) 'changedOnServer': true,
      if (isAway(document)) 'unread': true,
    };
  }
}

Json problemJson(HuiIssue issue, Json? file, {bool server = false}) =>
    <String, Object?>{
      'severity': issue.severity.name,
      'at': placeOf(issue.path, file),
      'problem': issue.message,
      'fix': ?issue.fix,
      if (server) 'server': true,
    };

/// Whether [other] says the same as [document], wherever the library shows it.
bool sameDocument(WorkspaceDoc document, WorkspaceDoc? other) =>
    other != null &&
    document.json == other.json &&
    document.runtimeId == other.runtimeId &&
    document.title == other.title;

/// [value] cut to a line.
String lineOf(Object? value) {
  final String text = value is String
      ? value.replaceAll('\n', ' ')
      : jsonEncode(value);
  return text.length <= 160 ? text : '${text.substring(0, 157)}...';
}
