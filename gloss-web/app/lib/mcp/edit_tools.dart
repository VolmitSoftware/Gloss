/// Changes documents of the workspace, in the undo steps of the editor.
/// Nothing here reaches a server.
library;

import 'package:mcp_link/mcp_link.dart';

import '../config/defaults.dart' show validateMenuId;
import '../dialogs/new_document_choice.dart';
import '../doctype/doctype.dart';
import '../l10n/hui_localizations.dart';
import '../logic/advanced_notice.dart';
import '../logic/validation.dart';
import '../model/json_codec.dart' show huiWriteJson;
import '../state/editor_store.dart';
import '../state/workspace.dart';
import 'document_references.dart';
import 'reference_tools.dart';
import 'trial.dart';
import 'workspace_files.dart';

/// Documents as they were at [revision], by their id. Null stands for one
/// that was not there, and [places] has the row of one that was.
typedef _State = ({
  Map<String, WorkspaceDoc?> documents,
  Map<String, int> places,
  String revision,
});

typedef _Place = ({DocumentTypeAdapter type, String id});

final class EditTools {
  EditTools(this._files, this._references);

  static const Refusal _noStep = Refusal('No matching edit for this revision.');

  final WorkspaceFiles _files;
  final ReferenceTools _references;
  final EditSteps<_State> _steps = EditSteps<_State>();

  void forget() => _steps.clear();

  // --- the tools ----------------------------------------------------------------

  Future<Json> edit(ToolCall call) async {
    final List<Json> wanted = <Json>[
      for (final Object? each in call.list('changes')) each! as Json,
    ];
    for (final Json each in wanted) {
      final String path = each['path']! as String;
      if (_files.byPath.containsKey(path)) await _files.documentAt(path);
    }
    await _files.listsRead();
    _files.hold(call);
    final Map<String, Json> next = <String, Json>{};
    for (final Json each in wanted) {
      final String path = each['path']! as String;
      final WorkspaceDoc? document = _files.byPath[path];
      if (document == null &&
          !next.containsKey(path) &&
          each['op'] != 'write') {
        throw Refusal(
          'No document $path. Use write to make it, or gloss_create.',
        );
      }
      next[path] = _changed(
        next[path] ?? (document == null ? null : _files.neededFile(document)),
        each,
      );
    }
    return _carry(
      call,
      (Trial trial) => next.forEach((String path, Json file) {
        final WorkspaceDoc? document = _files.byPath[path];
        if (document == null) {
          final _Place place = _newPlace(path);
          trial.run(
            (EditorStore _, Workspace workspace) => workspace.create(
              title: place.id.split('/').last,
              runtimeId: place.id,
              kind: place.type.kind,
              json: huiWriteJson(file),
            ),
          );
        } else {
          trial.run(
            (EditorStore _, Workspace workspace) =>
                workspace.updateDocuments(<WorkspaceDocumentUpdate>[
                  WorkspaceDocumentUpdate(
                    documentId: document.id,
                    json: WorkspaceFiles.storedWith(document, file),
                  ),
                ]),
          );
        }
      }),
      said: (List<WorkspaceDoc> documents) => documents.length == 1
          ? huiText('A program changed {name}', <String, Object?>{
              'name': documents.single.title,
            })
          : huiPlural(
              'program.changed',
              documents.length,
              oneEnglish: 'A program changed {count} document',
              otherEnglish: 'A program changed {count} documents',
            ),
    );
  }

  static Json _changed(Json? file, Json change) {
    final String op = change['op']! as String;
    final String path = change['path']! as String;
    final String at = change['at'] as String? ?? '';
    if (op != 'remove' && !change.containsKey('value')) {
      throw Refusal('$op of $path $at needs a value.');
    }
    if (op != 'write') {
      if (at.isEmpty) throw Refusal('$op of $path needs at.');
      return changeAt(file, op, at, value: change['value'])! as Json;
    }
    if (at.isNotEmpty) {
      throw Refusal(
        'write puts a whole file there. Leave at out for $path, or use add or replace.',
      );
    }
    return switch (change['value']) {
      final Json value => value,
      _ => throw Refusal('The file $path has to be an object.'),
    };
  }

  Future<Json> create(ToolCall call) async {
    final String? from = call.text('from'), template = call.text('template');
    if (from != null && template != null) {
      throw const Refusal('Name either from or template.');
    }
    final WorkspaceDoc? source = from == null
        ? null
        : await _files.documentAt(from);
    await _files.listsRead();
    _files.hold(call);
    final _Place place = _newPlace(call.text('path')!);
    final String title = call.text('name') ?? place.id.split('/').last;
    if (source != null && source.kind != place.type.kind) {
      throw Refusal('$from cannot be copied to ${call.text('path')}.');
    }
    final DocumentTemplate? start = template == null
        ? null
        : templatesOf(place.type)
              .where((DocumentTemplate each) => each.id == template)
              .firstOrNull;
    if (template != null && start == null) {
      throw Refusal(
        'No template $template for a ${place.type.kind.name}. gloss_catalog lists them.',
      );
    }
    return _carry(
      call,
      (Trial trial) => trial.run((EditorStore store, Workspace workspace) {
        if (source != null) {
          workspace.create(
            title: title,
            runtimeId: place.id,
            kind: source.kind,
            json: place.type.duplicateJson(source, _files.workspace),
            presetContext: source.presetContext,
          );
          return;
        }
        createNewDocument(
          store,
          NewDocumentChoice(place.type, template: start),
        );
        final String made = workspace.activeId!;
        workspace
          ..renameDocumentRuntimeId(made, place.id)
          ..renameDocumentTitle(made, title);
      }),
      folderId: source?.folderId,
      said: (List<WorkspaceDoc> _) =>
          huiText('A program created {name}', <String, Object?>{'name': title}),
    );
  }

  Future<Json> rename(ToolCall call) async {
    final WorkspaceDoc document = await _files.documentAt(call.text('path')!);
    await _files.listsRead();
    _files.hold(call);
    final String to = call.text('to')!;
    final _Place place = _placeOf(to);
    if (place.type.kind != document.kind ||
        place.type.fixedRuntimeId != null ||
        document.runtimeId == null) {
      throw Refusal('${_files.pathOf(document)} cannot go to $to.');
    }
    final String before = document.runtimeId!;
    final String title = document.title;
    final NamedDocument old = _references.named(document);
    return _carry(
      call,
      (Trial trial) => trial.run((EditorStore store, Workspace workspace) {
        store.renameDocumentRuntimeId(document.id, place.id);
        if (title == before) {
          workspace.renameDocumentTitle(document.id, place.id);
        } else if (title == before.split('/').last) {
          workspace.renameDocumentTitle(document.id, place.id.split('/').last);
        }
      }),
      left: old,
      said: (List<WorkspaceDoc> _) =>
          huiText('A program renamed {name}', <String, Object?>{'name': title}),
    );
  }

  Future<Json> delete(ToolCall call) async {
    final WorkspaceDoc document = await _files.documentAt(call.text('path')!);
    await _files.listsRead();
    _files.hold(call);
    final String title = document.title;
    return _carry(
      call,
      (Trial trial) => trial.run(
        (EditorStore store, Workspace _) => store.deleteDocument(document.id),
      ),
      left: _references.named(document),
      said: (List<WorkspaceDoc> _) =>
          huiText('A program deleted {name}', <String, Object?>{'name': title}),
    );
  }

  // --- paths ------------------------------------------------------------------------

  static _Place _placeOf(String path) {
    for (final DocumentTypeAdapter type in DocumentTypeRegistry.all) {
      if (type.fixedRuntimeId case final String id) {
        if (type.dataPath(id) == path) return (type: type, id: id);
        continue;
      }
      if (type.dataPath('*')?.split('*')
          case <String>[final String start, final String end]
          when path.startsWith(start) &&
              path.endsWith(end) &&
              path.length > start.length + end.length) {
        final String id = path.substring(
          start.length,
          path.length - end.length,
        );
        if (validateMenuId(id) case final String problem) {
          throw Refusal(problem);
        }
        return (type: type, id: id);
      }
    }
    throw Refusal(
      '$path is no path of a document. gloss_list shows how paths look.',
    );
  }

  /// The place of a document that is not there yet.
  _Place _newPlace(String path) {
    final _Place place = _placeOf(path);
    if (!place.type.hasRuntimeId) {
      throw const Refusal(
        'A flow map cannot be made here. Ask the person to make it with New.',
      );
    }
    for (final WorkspaceDoc each in _files.workspace.docs) {
      if (each.kind == place.type.kind &&
          (place.type.fixedRuntimeId != null ||
              each.runtimeId?.toLowerCase() == place.id.toLowerCase())) {
        throw Refusal('${_files.pathOf(each)} is there already.');
      }
    }
    return place;
  }

  String _pathIn(Trial trial, WorkspaceDoc document) {
    final WorkspaceDoc? now = _files.workspace.byId(document.id);
    return now != null && now.runtimeId == document.runtimeId
        ? _files.pathOf(now)
        : _files.session.documents.pathOf(document) ?? document.id;
  }

  // --- the edit ------------------------------------------------------------------------

  /// Tries [change] on a copy, checks it, and brings it into the workspace
  /// unless [call] only asks. A new document goes into the folder [folderId]
  /// of the library, and the answer lists who still names [left].
  Json _carry(
    ToolCall call,
    void Function(Trial trial) change, {
    required String Function(List<WorkspaceDoc> documents) said,
    String? folderId,
    NamedDocument? left,
  }) {
    final bool dry = call.flag('dryRun');
    final Trial trial = Trial(_files.open);
    try {
      change(trial);
      final Map<String, WorkspaceDoc?> changes = trial.changes;
      final Map<String, WorkspaceDoc?> before = <String, WorkspaceDoc?>{
        for (final String id in changes.keys)
          id: switch (_files.workspace.byId(id)) {
            final WorkspaceDoc document => copyOfDocument(document),
            null => null,
          },
      };
      for (final WorkspaceDoc each in before.values.nonNulls) {
        _files.leaveTyped(each);
      }
      _refuseErrors(trial, changes);
      final Json answer = <String, Object?>{
        'files': <Json>[
          for (final MapEntry<String, WorkspaceDoc?> each in changes.entries)
            _fileJson(trial, before[each.key], each.value),
        ],
        if (left != null)
          if (_stillNaming(trial, left) case final List<Json> named
              when named.isNotEmpty)
            'stillNamed': named,
      };
      if (!dry && changes.isNotEmpty) {
        _put(before, changes, folderId: folderId, said: said);
      }
      return <String, Object?>{
        'revision': _files.revision,
        if (dry) 'dryRun': true,
        ...answer,
      };
    } finally {
      trial.dispose();
    }
  }

  void _put(
    Map<String, WorkspaceDoc?> before,
    Map<String, WorkspaceDoc?> after, {
    required String Function(List<WorkspaceDoc> documents) said,
    String? folderId,
  }) {
    final Workspace workspace = _files.workspace;
    final _State old = (
      documents: before,
      places: _places(before.keys),
      revision: _files.revision,
    );
    final String? reason = _files.store.putDocuments(<String, WorkspaceDoc?>{
      for (final MapEntry<String, WorkspaceDoc?> each in after.entries)
        each.key: switch (each.value) {
          final WorkspaceDoc made when before[each.key] == null =>
            copyOfDocument(made)..folderId = folderId,
          final WorkspaceDoc? document => document,
        },
    });
    if (reason != null) throw Refusal('Not changed. $reason');
    // The store writes a file in its own way.
    final _State now = (
      documents: <String, WorkspaceDoc?>{
        for (final String id in after.keys)
          id: switch (workspace.byId(id)) {
            final WorkspaceDoc document => copyOfDocument(document),
            null => null,
          },
      },
      places: _places(after.keys),
      revision: _files.revision,
    );
    _steps.add(old, now, from: old.revision, to: now.revision);
    _say(old, now, said);
    _files.session.announce(Arrival.imported, <ArrivedDocument>[
      for (final MapEntry<String, WorkspaceDoc?> each in now.documents.entries)
        if (each.value case final WorkspaceDoc made
            when before[each.key] == null)
          (id: made.id, kind: made.kind),
    ]);
    if (workspace.lastError case final String problem) {
      throw Refusal('Changed, but the browser did not store it. $problem');
    }
  }

  Map<String, int> _places(Iterable<String> ids) => <String, int>{
    for (final (int index, WorkspaceDoc each) in _files.workspace.docs.indexed)
      if (ids.contains(each.id)) each.id: index,
  };

  void _say(
    _State before,
    _State after,
    String Function(List<WorkspaceDoc> documents) said,
  ) {
    final Workspace workspace = _files.workspace;
    final EditorStore store = _files.store;
    bool holds() => after.documents.entries.every(
      (MapEntry<String, WorkspaceDoc?> each) => switch (each.value) {
        final WorkspaceDoc document => sameDocument(
          document,
          workspace.byId(each.key),
        ),
        null => workspace.byId(each.key) == null,
      },
    );
    _files.session.messages.undoWhile(
      said(<WorkspaceDoc>[...after.documents.values.nonNulls]),
      () {
        store.flushAutosave();
        if (!holds()) return;
        store.putDocuments(
          before.documents,
          places: before.places,
          returns: true,
        );
      },
      on: workspace,
      holds: holds,
      slot: 'program',
    );
  }

  // --- the checks ----------------------------------------------------------------------

  static final RegExp _index = RegExp(r'\[\d+\]');

  static Iterable<String> _errors(List<HuiIssue> issues) => <String>[
    for (final HuiIssue each in issues)
      if (each.severity == HuiSeverity.error)
        '${each.path.replaceAll(_index, '[]')} ${each.message}',
  ];

  /// An index in a path may have moved, so only the number of the same errors
  /// tells whether one is new.
  void _refuseErrors(Trial trial, Map<String, WorkspaceDoc?> changes) {
    final List<String> found = <String>[];
    for (final WorkspaceDoc each in _toCheck(trial, changes)) {
      final List<String> had = <String>[
        if (_files.workspace.byId(each.id) != null)
          ..._errors(_files.store.problemsOf(each.id)),
      ];
      final Json? file = WorkspaceFiles.readFile(each);
      for (final HuiIssue issue in trial.problemsOf(each.id)) {
        if (issue.severity != HuiSeverity.error ||
            had.remove(_errors(<HuiIssue>[issue]).single)) {
          continue;
        }
        final String at = placeOf(issue.path, file);
        found.add(
          '${_pathIn(trial, each)}${at.isEmpty ? '' : ' $at'}: ${issue.message}',
        );
      }
    }
    if (found.isEmpty) return;
    throw Refusal(
      'Not changed. ${found.take(5).join(' ')}${found.length > 5 ? ' ${found.length - 5} more.' : ''}',
    );
  }

  /// The documents that changed. Presets reach further, into every one that
  /// takes a preset.
  static Iterable<WorkspaceDoc> _toCheck(
    Trial trial,
    Map<String, WorkspaceDoc?> changes,
  ) {
    final bool presets = changes.values.nonNulls.any(
      (WorkspaceDoc each) => each.kind == DocumentTypes.presets.kind,
    );
    return <WorkspaceDoc>[
      for (final WorkspaceDoc each in trial.documents)
        if (changes.containsKey(each.id) ||
            presets && WorkspaceFiles.readFile(each)?['preset'] is String)
          each,
    ];
  }

  Json _fileJson(Trial trial, WorkspaceDoc? before, WorkspaceDoc? after) {
    if (after == null) {
      return <String, Object?>{'path': _files.pathOf(before!), 'deleted': true};
    }
    final List<HuiIssue> issues = trial.problemsOf(after.id);
    final Json? file = WorkspaceFiles.readFile(after);
    final String path = _pathIn(trial, after);
    return <String, Object?>{
      'path': path,
      if (before == null) 'created': true,
      if (before != null && _files.pathOf(before) != path)
        'before': _files.pathOf(before),
      'errors': _countOf(issues, HuiSeverity.error),
      'warnings': _countOf(issues, HuiSeverity.warning),
      if (issues.isNotEmpty)
        'problems': <Json>[
          for (final HuiIssue each in issues) problemJson(each, file),
        ],
    };
  }

  static int _countOf(List<HuiIssue> issues, HuiSeverity severity) =>
      issues.where((HuiIssue each) => each.severity == severity).length;

  /// The places that name [left] after the change has taken it away.
  List<Json> _stillNaming(Trial trial, NamedDocument left) {
    final List<NamedDocument> documents = <NamedDocument>[
      left,
      for (final WorkspaceDoc each in trial.documents)
        (
          kind: each.kind,
          id: each.runtimeId ?? each.title,
          path: _pathIn(trial, each),
          file: _files.isAway(each) ? null : WorkspaceFiles.readFile(each),
        ),
    ];
    return ReferenceTools.placesOf(DocumentReferences(documents).usersOf(left));
  }

  // --- back and forth ------------------------------------------------------------------

  Json undo(ToolCall call) => _travel(call, back: true);

  Json redo(ToolCall call) => _travel(call, back: false);

  Json _travel(ToolCall call, {required bool back}) {
    _files.hold(call);
    final String revision = call.text('revision')!;
    final _State state =
        (back ? _steps.back(revision) : _steps.forth(revision)) ??
        (throw _noStep);
    try {
      _files.workspace.docs
          .where((WorkspaceDoc each) => state.documents.containsKey(each.id))
          .forEach(_files.leaveTyped);
      final List<String> paths = _pathsOf(state);
      final String? reason = _files.store.putDocuments(
        state.documents,
        places: state.places,
        returns: true,
      );
      if (reason != null) throw Refusal(reason);
      _files.backTo(state.revision);
      return <String, Object?>{
        'revision': _files.revision,
        back ? 'undone' : 'redone': <String>{
          ...paths,
          ..._pathsOf(state),
        }.toList(),
      };
    } on Refusal {
      // The step was not made and can still be.
      back ? _steps.forth(state.revision) : _steps.back(state.revision);
      rethrow;
    }
  }

  List<String> _pathsOf(_State state) => <String>[
    for (final MapEntry<String, WorkspaceDoc> each in _files.byPath.entries)
      if (state.documents.containsKey(each.value.id)) each.key,
  ];
}
