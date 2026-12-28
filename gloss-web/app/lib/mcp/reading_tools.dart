/// The workspace, its documents, and what is wrong with them.
library;

import 'dart:convert';

import 'package:mcp_link/mcp_link.dart';

import '../logic/validation.dart';
import '../problems/problem_index.dart';
import '../services/editor_sync.dart';
import '../services/editor_sync_controller.dart';
import '../session/editor_session.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import 'workspace_files.dart';

final class ReadingTools {
  const ReadingTools(this._files);

  /// The most text that one answer holds of a file.
  static const int _most = 64 * 1024;
  static const int _matchesOfDocument = 5;

  /// How long the page stands still for the checks of a workspace.
  static const Duration _step = Duration(milliseconds: 8);

  final WorkspaceFiles _files;

  EditorSession get _session => _files.session;

  Json project(Access access) {
    final Workspace workspace = _files.workspace;
    final Map<String, int> counts = <String, int>{};
    int broken = 0;
    for (final WorkspaceDoc each in workspace.docs) {
      counts.update(
        each.kind.name,
        (int count) => count + 1,
        ifAbsent: () => 1,
      );
      if (_files.open.problems.countOf(each.id).isNotEmpty) broken++;
    }
    final int unread = _files.unread;
    final WorkspaceDoc? open = workspace.active;
    return <String, Object?>{
      'revision': _files.revision,
      'workspace': _files.open.name,
      'access': access.name,
      'documents': counts,
      if (unread > 0) 'unread': unread,
      'withProblems': broken,
      if (_files.open.sync case final EditorSyncController sync)
        'server': _server(sync),
      'open': ?open == null ? null : _files.pathOf(open),
      if (_session.ui.inWorld) 'view': 'world',
      'mode': _session.mode.name,
      'undo': ?_files.store.undoLabel,
      'redo': ?_files.store.redoLabel,
      if (_files.open.waiting) 'readOnly': 'Another tab edits this workspace.',
      'notStored': ?workspace.lastError,
    };
  }

  static Json _server(EditorSyncController sync) {
    // The counts of the editor follow a moment after an edit.
    final List<SyncChange> changes = sync.changes;
    final int choices = changes
        .where((SyncChange each) => each.state.needsChoice)
        .length;
    return <String, Object?>{
      'name': sync.serverName,
      'state': sync.status.name,
      'online': const <EditorSyncStatus>{
        EditorSyncStatus.connected,
        EditorSyncStatus.publishing,
        EditorSyncStatus.asking,
        EditorSyncStatus.applied,
        EditorSyncStatus.conflict,
        EditorSyncStatus.rejected,
      }.contains(sync.status),
      'waitsForPublish': changes.length - choices,
      if (choices > 0) 'changedOnBothSides': choices,
    };
  }

  Json list(ToolCall call) {
    final String folder = call.text('folder') ?? '';
    final Map<String, SyncDocState> states = _files.states;
    return <String, Object?>{
      'revision': _files.revision,
      ...paged(<Json>[
        for (final MapEntry<String, WorkspaceDoc> each in _files.byPath.entries)
          if (_isOf(call, each.value) && each.key.startsWith(folder))
            _files.entryJson(each.value, states),
      ], call.arguments),
    };
  }

  static bool _isOf(ToolCall call, WorkspaceDoc document) =>
      switch (call.text('kind')) {
        final String kind => document.kind.name == kind,
        null => true,
      };

  Json search(ToolCall call) {
    final String query = call.text('query')!.trim().toLowerCase();
    if (query.isEmpty) throw const Refusal('Say what to look for.');
    final Map<String, SyncDocState> states = _files.states;
    final List<Json> found = <Json>[];
    int unread = 0;
    for (final MapEntry<String, WorkspaceDoc> each in _files.byPath.entries) {
      final WorkspaceDoc document = each.value;
      if (!_isOf(call, document)) continue;
      final List<Json> matches = <Json>[];
      if (_files.isAway(document)) {
        unread++;
      } else {
        _find(_files.fileOf(document), query, const <Object>[], matches);
      }
      final bool named = '${document.title}\n${each.key}'
          .toLowerCase()
          .contains(query);
      if (named || matches.isNotEmpty) {
        found.add(<String, Object?>{
          ..._files.entryJson(document, states),
          if (matches.isNotEmpty) 'matches': matches,
        });
      }
    }
    return <String, Object?>{
      'revision': _files.revision,
      ...paged(found, call.arguments),
      if (unread > 0) 'unread': unread,
    };
  }

  static void _find(
    Object? value,
    String query,
    List<Object> trail,
    List<Json> found,
  ) {
    void take(Object key, Object? each) {
      if (found.length == _matchesOfDocument) return;
      final List<Object> at = <Object>[...trail, key];
      final bool inKey = key is String && key.toLowerCase().contains(query);
      final bool inside = each is Map || each is List;
      if (inKey || !inside && _holds(each, query)) {
        found.add(<String, Object?>{
          'at': pointerOf(at),
          if (!inside) 'value': lineOf(each),
        });
      }
      if (inside) _find(each, query, at, found);
    }

    if (value is Json) value.forEach(take);
    if (value is List<Object?>) {
      for (final (int index, Object? each) in value.indexed) {
        take(index, each);
      }
    }
  }

  static bool _holds(Object? value, String query) =>
      value is String ? value.toLowerCase().contains(query) : '$value' == query;

  Future<Json> read(ToolCall call) async {
    final WorkspaceDoc document = await _files.documentAt(call.text('path')!);
    final Json file = _files.neededFile(document);
    final String at = call.text('at') ?? '';
    final Object? value = readAt(file, at);
    final int size = jsonEncode(value).length;
    final bool pages =
        call.whole('offset') != null || call.whole('limit') != null;
    return <String, Object?>{
      'revision': _files.revision,
      ..._files.entryJson(document, _files.states),
      if (at.isNotEmpty) 'at': at,
      if (value is List<Object?> && (pages || size > _most))
        ...paged(value, call.arguments)
      else if (value is Json && size > _most)
        'parts': <Json>[
          for (final MapEntry<String, Object?> each in value.entries)
            <String, Object?>{
              'at': '$at${pointerOf(<Object>[each.key])}',
              'characters': jsonEncode(each.value).length,
              if (each.value case final List<Object?> items)
                'items': items.length,
            },
        ]
      else
        'value': value,
    };
  }

  Future<Json> validate(ToolCall call) async {
    await _files.listsRead();
    if (call.text('path') case final String path) {
      final WorkspaceDoc document = await _files.documentAt(path);
      return <String, Object?>{
        'revision': _files.revision,
        ..._problems(document),
      };
    }
    final List<Json> broken = <Json>[];
    final Stopwatch spent = Stopwatch()..start();
    for (final WorkspaceDoc each in _files.byPath.values.toList()) {
      if (_files.isAway(each)) continue;
      final Json found = _problems(each);
      if (found['errors'] != 0 || found['warnings'] != 0) broken.add(found);
      if (spent.elapsed < _step) continue;
      await Future<void>.delayed(Duration.zero);
      call.check();
      spent.reset();
    }
    final int unread = _files.unread;
    final List<String> typed = <String>[
      for (final MapEntry<String, WorkspaceDoc> each in _files.byPath.entries)
        if (_files.open.drafts.has(each.value.id)) each.key,
    ];
    return <String, Object?>{
      'revision': _files.revision,
      ...paged(broken, call.arguments),
      if (unread > 0) 'unread': unread,
      if (typed.isNotEmpty) 'codeNotUsed': typed,
    };
  }

  Json _problems(WorkspaceDoc document) {
    final Json? file = _files.fileOf(document);
    final List<HuiIssue> own = _files.store.problemsOf(document.id);
    // What the server says about it that the editor did not find as well.
    final List<HuiIssue> server = <HuiIssue>[
      for (final Problem each in _files.open.problems.ofServer)
        if (each.documentId == document.id &&
            !own.any(
              (HuiIssue issue) =>
                  placeOf(issue.path, file) == placeOf(each.issue.path, file),
            ))
          each.issue,
    ];
    int countOf(HuiSeverity severity) => <HuiIssue>[
      ...own,
      ...server,
    ].where((HuiIssue each) => each.severity == severity).length;
    return <String, Object?>{
      'path': _files.pathOf(document),
      if (document.title != document.runtimeId) 'name': document.title,
      'errors': countOf(HuiSeverity.error),
      'warnings': countOf(HuiSeverity.warning),
      'problems': <Json>[
        for (final HuiIssue each in own) problemJson(each, file),
        for (final HuiIssue each in server)
          problemJson(each, file, server: true),
      ],
    };
  }
}
