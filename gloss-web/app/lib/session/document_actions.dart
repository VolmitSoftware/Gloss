import 'dart:async';
import 'dart:convert';

import '../config/defaults.dart' show sanitizeMenuId;
import '../dialogs/store_answers.dart';
import '../doctype/doctype.dart';
import '../l10n/hui_localizations.dart';
import '../library/library_sync.dart';
import '../services/showcase_randomizer.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import '../world/example_set.dart';
import 'editor_session.dart';
import 'open_workspace.dart';
import 'rename_effects.dart';

/// What can be done with a document of the open workspace, wherever it is
/// done: in its header, in the menu of its row, by a key or from Search.
///
/// Without an id they mean the open document. Each tells what it did, with
/// Undo where the change is not a step of the document itself.
final class DocumentActions {
  const DocumentActions(this._session);

  final EditorSession _session;

  OpenWorkspace get _open => _session.open!;
  EditorStore get _store => _open.store;
  Workspace get _workspace => _open.workspace;

  WorkspaceDoc? _find(String? id) =>
      _session.open?.workspace.byId(id ?? _session.open?.workspace.activeId);

  /// Shows the document [id] alone in the middle.
  void open(String id) {
    if (_store.openDocument(id)) _session.leaveWorld();
  }

  /// Whether something of the example set can still come into the workspace. A
  /// server gets only what somebody made for it.
  bool get canOpenExamples =>
      !_open.readOnly &&
      !_open.isServer &&
      ExampleSet.missingIn(_workspace).isNotEmpty;

  /// Puts the example set beside what is there, and shows it all in the World.
  void openExamples() {
    final Workspace workspace = _workspace;
    final Set<String> added = ExampleSet.addTo(
      workspace,
      ExampleSet.missingIn(workspace),
    );
    if (added.isEmpty) return;
    _session
      ..showWorld()
      ..messages.undo(
        huiText('Opened the example set'),
        () => workspace.applyBatch(removals: added),
      );
  }

  /// The text of the file.
  String jsonOf(WorkspaceDoc document) =>
      document.id == _workspace.activeId ? _store.exportJson() : document.json;

  /// The name of the file on the server.
  String fileNameOf(WorkspaceDoc document) {
    final String name = document.runtimeId ?? sanitizeMenuId(document.title);
    final String? path = pathOf(document);
    return path == null ? '$name.json' : path.split('/').last;
  }

  /// Where the server keeps it, seen from the folder of the plugin. Null for
  /// what only the editor has.
  String? pathOf(WorkspaceDoc document) =>
      DocumentTypeRegistry.of(document.kind)
          .dataPath(document.runtimeId ?? sanitizeMenuId(document.title));

  bool canTransfer(WorkspaceDoc document) =>
      DocumentTypeRegistry.of(document.kind).transferable;

  Future<void> download([String? id]) async {
    final WorkspaceDoc? document = _find(id);
    if (document == null || !canTransfer(document)) return;
    final String name = fileNameOf(document);
    if (!await _session.saveFile(name, utf8.encode(jsonOf(document)))) return;
    _session.messages.done(
      huiText('Saved {fileName}', <String, Object?>{'fileName': name}),
      slot: 'file',
    );
  }

  Future<void> copyJson([String? id]) async {
    final WorkspaceDoc? document = _find(id);
    if (document == null || !canTransfer(document)) return;
    await _session.copy(
      jsonOf(document),
      done: huiText('Copied the JSON'),
      instead: () => unawaited(download(document.id)),
    );
  }

  Future<void> copyLink([String? id]) async {
    final WorkspaceDoc? document = _find(id);
    if (document == null) return;
    await _session.copy(
      _session.linkOf(document.id),
      done: huiText('Copied the link'),
    );
  }

  /// Another one of its kind can exist beside it.
  bool canDuplicate(WorkspaceDoc document) =>
      !_open.readOnly &&
      DocumentTypeRegistry.of(document.kind).fixedRuntimeId == null;

  void duplicate([String? id]) {
    final WorkspaceDoc? document = _find(id);
    if (document == null || !canDuplicate(document)) return;
    final WorkspaceDoc? copy = _store.duplicateDocument(document.id);
    if (copy == null) return;
    _session.messages.done(
      huiText('Created {title}', <String, Object?>{'title': copy.title}),
    );
  }

  bool canRandomize(WorkspaceDoc document) =>
      !_open.readOnly &&
      canRandomizeShowcase(DocumentTypeRegistry.of(document.kind));

  void randomize([String? id]) {
    final WorkspaceDoc? document = _find(id);
    if (document == null || !canRandomize(document)) return;
    if (!randomizeShowcaseDocument(_store, document.id)) return;
    _session.messages.undoStep(
      huiText('Randomized {name}', <String, Object?>{'name': document.title}),
      _store,
      slot: 'document',
    );
  }

  /// Deletes at once. Undo puts it back with its id and its place, so that a
  /// server recognizes it.
  void delete([String? id]) {
    final WorkspaceDoc? document = _find(id);
    if (document == null || _open.readOnly) return;
    final OpenWorkspace open = _open;
    if (document.id == _workspace.activeId) _store.flushAutosave();
    final int at = _workspace.docs.indexWhere(
      (WorkspaceDoc other) => other.id == document.id,
    );
    final bool wasOpen = document.id == _workspace.activeId;
    if (!_store.deleteDocument(document.id)) return;
    _session.messages.undo(
      huiText('Deleted {name}', <String, Object?>{'name': document.title}),
      () {
        if (!identical(_session.open, open)) return;
        if (open.workspace.restoreDocument(document, at: at) && wasOpen) {
          open.store.openDocument(document.id);
        }
      },
      slot: 'document',
    );
  }

  /// Gives it another name. In the workspace of a server the name is the last
  /// part of its file as well. An empty name keeps the old one.
  void rename(String id, String title) {
    final WorkspaceDoc? document = _find(id);
    final String wanted = title.trim();
    if (document == null ||
        _open.readOnly ||
        wanted.isEmpty ||
        wanted == document.title) {
      return;
    }
    final String before = document.title;
    final String? idBefore = document.runtimeId;
    final String? runtimeId = LibrarySyncRules(
      _open.sync?.binding,
      _workspace,
    ).renamedRuntimeId(document, wanted);
    String? effects;
    if (runtimeId != null) {
      effects = renameEffects(_workspace, document, runtimeId).effects;
      final ({bool result, String? problem}) answer = answered(
        _store,
        () => _store.renameDocumentRuntimeId(document.id, runtimeId),
      );
      if (!answer.result) {
        if (answer.problem case final String problem) {
          _session.messages.problem(problem, slot: 'document');
        }
        return;
      }
    }
    _workspace.renameDocumentTitle(document.id, wanted);
    if (runtimeId == null || idBefore == null) return;
    final String path = pathOf(_workspace.byId(id)!) ?? runtimeId;
    _session.messages.undo(
      effects == null
          ? huiText('Renamed {name}, its file is now {path}', <String, Object?>{
              'name': before,
              'path': path,
            })
          : huiText(
              'Renamed {previous} to {next}. Also changed: {effects}',
              <String, Object?>{
                'previous': before,
                'next': path,
                'effects': effects,
              },
            ),
      () {
        final ({bool result, String? problem}) answer = answered(
          _store,
          () => _store.renameDocumentRuntimeId(id, idBefore),
        );
        if (answer.result) _workspace.renameDocumentTitle(id, before);
      },
      slot: 'document',
    );
  }
}
