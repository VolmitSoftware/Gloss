part of '../editor_store.dart';

/// Another object with everything that [document] is now.
WorkspaceDoc copyOfDocument(WorkspaceDoc document) => WorkspaceDoc(
  id: document.id,
  title: document.title,
  runtimeId: document.runtimeId,
  json: document.json,
  updatedAt: document.updatedAt,
  folderId: document.folderId,
  kind: document.kind,
  presetContext: document.presetContext,
);

/// The steps of a document that is not open, and the text they led to.
final class _KeptSteps {
  final UndoStack steps = UndoStack();
  String text = '';
}

/// Several documents changed at once, open or not, such as by a program.
extension StoreOutsideChanges on EditorStore {
  static const String _label = 'change by a program';

  /// Why [file] cannot be the file of [document], or null.
  UnreadReason? refusalIn(WorkspaceDoc document, String file) {
    final DocumentTypeAdapter type = DocumentTypeRegistry.of(document.kind);
    if (type == DocumentTypes.panel) {
      return _typedPanel(
        decodeWorkspacePanel(document.json).data.runtimeBoard,
        file,
      ).why;
    }
    try {
      return StoreCode._typedAs(type, _presetsFor(document), file).why;
    } on FormatException catch (error) {
      return StoreCode._presetsUnread(error);
    }
  }

  /// Puts documents into the states of [next], by their id. Null takes one
  /// away, and one that is not here comes to its place in [places].
  ///
  /// Every text that changes is an undo step of its document, which waits
  /// there when it is not open. [returns] goes back over such a step, or
  /// forth again. A change of ids is no step, because half of it could be
  /// taken back in one document.
  ///
  /// Null when it was done, else why not, and then nothing has changed.
  String? putDocuments(
    Map<String, WorkspaceDoc?> next, {
    Map<String, int> places = const <String, int>{},
    bool returns = false,
  }) {
    if (!workspace.canWrite) {
      return workspace.lastError ?? huiText('Read only');
    }
    flushAutosave(notify: false);
    final String? active = workspace.activeId;
    final WorkspaceDoc? before = workspace.active;
    final String? presets = before == null ? null : presetTextOf(before);
    final bool renames = next.entries.any(
      (MapEntry<String, WorkspaceDoc?> each) =>
          each.value != null &&
          (workspace.byId(each.key)?.runtimeId ?? each.value!.runtimeId) !=
              each.value!.runtimeId,
    );
    if (!renames && before != null) {
      if (next[active] case final WorkspaceDoc open
          when open.json != before.json) {
        final String? reason = _putOpenText(open.json, returns: returns);
        if (reason != null) return reason;
        flushAutosave(notify: false);
      }
    }
    final List<WorkspaceDocumentUpdate> updates = <WorkspaceDocumentUpdate>[];
    final Map<String, WorkspaceDoc> added = <String, WorkspaceDoc>{};
    for (final MapEntry<String, WorkspaceDoc?> each in next.entries) {
      final WorkspaceDoc? wanted = each.value;
      final WorkspaceDoc? now = workspace.byId(each.key);
      if (wanted == null) continue;
      if (now == null) {
        added[each.key] = copyOfDocument(wanted);
        continue;
      }
      if (now.json != wanted.json && !renames) {
        _keepStep(now, wanted.json, returns: returns);
      }
      if (now.json != wanted.json || now.runtimeId != wanted.runtimeId) {
        updates.add(
          WorkspaceDocumentUpdate(
            documentId: each.key,
            runtimeId: wanted.runtimeId,
            json: wanted.json,
          ),
        );
      }
    }
    if (updates.isNotEmpty) workspace.updateDocuments(updates);
    for (final MapEntry<String, WorkspaceDoc?> each in next.entries) {
      if (each.value case final WorkspaceDoc wanted) {
        if (!added.containsKey(each.key)) {
          workspace.renameDocumentTitle(each.key, wanted.title);
        }
      } else {
        workspace.delete(each.key);
      }
    }
    added.forEach(
      (String id, WorkspaceDoc document) =>
          workspace.restoreDocument(document, at: places[id]),
    );
    final WorkspaceDoc? open = workspace.active;
    if (workspace.isEmpty) {
      adoptEmptyWorkspace();
    } else if (open?.id != active ||
        renames &&
            updates.any(
              (WorkspaceDocumentUpdate each) => each.documentId == active,
            )) {
      _adoptActiveDocument();
    } else if (open != null && presetTextOf(open) != presets) {
      _kept[open.id] = _KeptSteps()
        ..steps.take(_undo)
        ..text = open.json;
      _adoptActiveDocument();
    } else {
      _refreshIssues();
      _notify();
    }
    return null;
  }

  String? _putOpenText(String text, {required bool returns}) {
    if (returns && _undo.last?.snapshot == text) {
      performUndo();
    } else if (returns && _undo.next?.snapshot == text) {
      performRedo();
    } else {
      return _write(_label, text, authored: true, step: true);
    }
    return null;
  }

  void _keepStep(WorkspaceDoc document, String text, {required bool returns}) {
    _KeptSteps? kept = _kept[document.id];
    if (kept == null || kept.text != document.json) {
      kept = _kept[document.id] = _KeptSteps();
    }
    final UndoStack steps = kept.steps;
    if (returns && steps.last?.snapshot == text) {
      steps.undo(document.json);
    } else if (returns && steps.next?.snapshot == text) {
      steps.redo(document.json);
    } else {
      steps.push(_label, document.json);
    }
    kept.text = text;
  }

  /// The document that was opened gets the steps that waited for it, if they
  /// still lead to its text.
  void _takeKeptSteps() {
    final WorkspaceDoc? open = workspace.active;
    final _KeptSteps? kept = open == null ? null : _kept.remove(open.id);
    if (kept != null && kept.text == open!.json) _undo.take(kept.steps);
  }
}
