import 'dart:async';

import '../attention/problem_count.dart';
import '../code/code_drafts.dart';
import '../doctype/doctype.dart';
import '../logic/sync_problems.dart';
import '../logic/validation.dart';
import '../property/json_path.dart';
import '../services/editor_sync.dart';
import '../session/open_workspace.dart';
import '../state/editor_store.dart';
import '../state/notifier.dart';
import '../state/workspace.dart';

/// Something that is wrong in a document, or in the workspace.
final class Problem {
  const Problem(
    this.issue, {
    this.documentId,
    this.subject,
    this.byServer = false,
    this.byEditor = true,
  });

  final HuiIssue issue;

  /// The document of this workspace, or null.
  final String? documentId;

  /// What the server calls a document that is not here, or null.
  final String? subject;

  /// Who found it. Both can.
  final bool byServer, byEditor;

  HuiSeverity get severity => issue.severity;
}

/// The problems of every document of a workspace, found by the editor and by
/// its server.
///
/// The open document is checked with every edit by its store. The others are
/// checked one after the other in short steps, so that nobody waits for it,
/// and again when they change or when something they share does.
final class ProblemIndex extends ChangeNotifier {
  ProblemIndex(this.workspace) {
    workspace.store.addListener(_openChanged);
    workspace.workspace.addListener(_look);
    workspace.images.addListener(_look);
    workspace.sync?.addListener(_look);
    workspace.drafts.addListener(_draftsChanged);
    _openChanged();
    _later(_firstWait);
  }

  final OpenWorkspace workspace;

  /// How long one step works, so that it stays under half a frame.
  static const Duration _step = Duration(milliseconds: 4);

  /// The page comes first when a workspace opens.
  static const Duration _firstWait = Duration(milliseconds: 250);

  /// Edits come in bursts.
  static const Duration _editWait = Duration(milliseconds: 120);

  /// While it runs, what it found is shown this often.
  static const int _tellEvery = 150;

  final Map<String, _Checked> _found = <String, _Checked>{};
  final List<String> _queue = <String>[];
  final Set<String> _queued = <String>{};
  Timer? _timer;
  List<Object?>? _shared;
  int _content = -1;
  final Stopwatch _sinceTold = Stopwatch()..start();
  bool _told = true;

  /// Goes up with everything that a list of problems shows.
  int get revision => _revision;
  int _revision = 0;

  /// Whether some documents are not checked yet. The open one always is.
  bool get checking =>
      _queue.isNotEmpty ||
      _shared == null &&
          workspace.workspace.docs.any(
            (WorkspaceDoc document) => document.id != _openId,
          );

  ProblemCount get total => _all().total;

  ProblemCount countOf(String documentId) =>
      _all().counts[documentId] ?? ProblemCount.none;

  /// Of the whole workspace: errors, warnings, notes, and within them by
  /// document.
  List<Problem> get all => _all().problems;

  List<Problem> problemsOf(String documentId) => <Problem>[
    for (final Problem problem in all)
      if (problem.documentId == documentId) problem,
  ];

  /// What the server found in the copies it has.
  List<Problem> get ofServer => _all().server;

  // --- the open document ----------------------------------------------------------

  List<HuiIssue>? _openIssues;
  String? _openId;

  void _openChanged() {
    final String? id = workspace.workspace.activeId;
    final List<HuiIssue> issues = workspace.store.issues;
    if (id == _openId && identical(issues, _openIssues)) return;
    final String? before = _openId;
    _openId = id;
    _openIssues = issues;
    // The store worked on the one that is left, so it is checked by itself.
    if (before != null && before != id) _add(before);
    if (id != null) _keep(id, _Checked(null, issues));
    if (before != id) _draftsChanged();
    _tell();
  }

  // --- text of Code that is not applied ---------------------------------------------

  /// Typing goes on for a while.
  static const Duration _typeWait = Duration(milliseconds: 300);

  final Map<String, _Typed> _typed = <String, _Typed>{};
  Timer? _typing;

  /// Why the text in Code cannot become the document, or null.
  UnreadReason? refusedIn(String documentId) => _typed[documentId]?.refused;

  void _draftsChanged() {
    _typing?.cancel();
    _typing = Timer(_typeWait, _readDrafts);
    final int before = _typed.length;
    _typed.removeWhere((String id, _Typed _) => !workspace.drafts.has(id));
    if (_typed.length == before) return;
    _changed();
    _tell(now: true);
  }

  void _readDrafts() {
    bool changed = false;
    for (final WorkspaceDoc document in workspace.workspace.docs) {
      final CodeDraft? draft = workspace.drafts.of(document.id);
      final _Typed? known = _typed[document.id];
      // Only the open document can be tried on. Of another one the text has
      // to be JSON.
      final bool open = document.id == _openId;
      if (draft == null ||
          identical(known?.draft, draft) && (known!.whole || !open)) {
        continue;
      }
      final UnreadReason? refused = open
          ? workspace.store.refusalOf(draft.text)
          : UnreadReason.ofText(draft.text);
      _typed[document.id] = _Typed(draft, refused, whole: open);
      changed = changed || refused?.message != known?.refused?.message;
    }
    if (!changed) return;
    _changed();
    _tell(now: true);
  }

  // --- the others -------------------------------------------------------------------

  /// What the checks of every document read: texts and pictures that all of
  /// them share.
  List<Object?> _sharedNow() => <Object?>[
    workspace.store.catalogs,
    workspace.images.revision,
    for (final WorkspaceDoc document in workspace.workspace.docs)
      if (_sharedKinds.contains(document.kind)) ...<Object?>[
        document.runtimeId,
        document.json,
      ],
  ];

  bool _sharedChanged(List<Object?> now) {
    final List<Object?>? before = _shared;
    if (before == null || before.length != now.length) return true;
    for (int index = 0; index < now.length; index++) {
      if (now[index] != before[index]) return true;
    }
    return false;
  }

  static final Set<WorkspaceDocKind> _sharedKinds = <WorkspaceDocKind>{
    DocumentTypes.animation.kind,
    DocumentTypes.emoji.kind,
    DocumentTypes.presets.kind,
  };

  void _look() => _later(_editWait);

  void _later(Duration wait) {
    if (_timer?.isActive ?? false) return;
    _timer = Timer(wait, _findChanged);
  }

  void _findChanged() {
    final List<Object?> shared = _sharedNow();
    final bool everything = _sharedChanged(shared);
    _shared = shared;
    final Set<String> present = <String>{};
    for (final WorkspaceDoc document in workspace.workspace.docs) {
      present.add(document.id);
      if (document.id == _openId) continue;
      final _Checked? known = _found[document.id];
      if (everything || known == null || !known.isOf(document)) {
        _add(document.id);
      }
    }
    final int before = _found.length;
    _found.removeWhere((String id, _Checked _) => !present.contains(id));
    if (_found.length != before) _changed();
    final SyncProblems? server = _serverNow();
    final int content = workspace.workspace.contentRevision;
    // Findings of the server name documents by kind and id, which can be here
    // by now.
    if (server != _server ||
        (content != _content && server != null && !server.isEmpty)) {
      _changed();
    }
    _content = content;
    _tell(now: true);
    _next();
  }

  void _add(String id) {
    if (_queued.add(id)) _queue.add(id);
    if (_shared != null) _next();
  }

  void _next() {
    if (_queue.isEmpty) return;
    _timer?.cancel();
    _timer = Timer(Duration.zero, _work);
  }

  void _work() {
    final Stopwatch spent = Stopwatch()..start();
    while (_queue.isNotEmpty && spent.elapsed < _step) {
      final String id = _queue.removeLast();
      _queued.remove(id);
      final WorkspaceDoc? document = workspace.workspace.byId(id);
      // The text of a listed document of a server may still be on its way.
      if (document == null || id == _openId) continue;
      _keep(
        id,
        _Checked(
          document,
          workspace.sync?.isLoading(id) ?? false
              ? const <HuiIssue>[]
              : workspace.store.problemsOf(id),
        ),
      );
    }
    _tell(now: _queue.isEmpty);
    _queue.isEmpty ? _findLate() : _next();
  }

  /// Changes that came while the steps ran.
  void _findLate() {
    _timer = null;
    if (_sharedChanged(_sharedNow()) ||
        _cache != null && _serverNow() != _server ||
        workspace.workspace.docs.any(
          (WorkspaceDoc document) =>
              document.id != _openId &&
              !(_found[document.id]?.isOf(document) ?? false),
        )) {
      _later(_editWait);
    }
  }

  void _keep(String id, _Checked checked) {
    final _Checked? before = _found[id];
    _found[id] = checked;
    if (!checked.says(before)) _changed();
  }

  void _changed() {
    _cache = null;
    _revision++;
    _told = false;
  }

  bool _saidChecking = true;

  void _tell({bool now = false}) {
    if (_told && _saidChecking == checking) return;
    final bool open = _queue.isEmpty;
    if (!now && !open && _sinceTold.elapsedMilliseconds < _tellEvery) return;
    if (_saidChecking != checking) {
      _saidChecking = checking;
      _revision++;
    }
    _told = true;
    _sinceTold.reset();
    notifyListeners();
  }

  // --- together with the server -------------------------------------------------------

  SyncProblems? _server;
  SyncProblems? _serverNow() => workspace.sync?.problems;

  _All? _cache;
  _All _all() => _cache ??= _together();

  _All _together() {
    _server = _serverNow();
    final List<Problem> server = _findings(_server);
    final Set<(String, String)> places = <(String, String)>{
      for (final Problem problem in server)
        if (problem.documentId != null && problem.issue.path.isNotEmpty)
          (problem.documentId!, problem.issue.path),
    };
    final Set<(String, String)> taken = <(String, String)>{};
    final List<Problem> problems = <Problem>[];
    for (final MapEntry<String, _Checked> entry in _found.entries) {
      for (final HuiIssue issue in entry.value.issues) {
        final (String, String) place = (entry.key, _placeOf(issue.path));
        final bool both = places.contains(place);
        if (both) taken.add(place);
        problems.add(Problem(issue, documentId: entry.key, byServer: both));
      }
    }
    for (final Problem problem in server) {
      if (!taken.contains((problem.documentId ?? '', problem.issue.path))) {
        problems.add(problem);
      }
    }
    for (final MapEntry<String, _Typed> entry in _typed.entries) {
      final HuiIssue? refused = entry.value.refused?.issue;
      final List<HuiIssue>? file = _found[entry.key]?.issues;
      // A file that cannot be read says the same until it is changed.
      if (refused != null &&
          !(file ?? const <HuiIssue>[]).any(
            (HuiIssue issue) => issue.message == refused.message,
          )) {
        problems.add(Problem(refused, documentId: entry.key));
      }
    }
    final Map<String, int> order = <String, int>{
      for (final (int at, WorkspaceDoc document)
          in workspace.workspace.docs.indexed)
        document.id: at,
    };
    int place(Problem problem) => order[problem.documentId] ?? order.length;
    final List<(int, Problem)> sorted = problems.indexed.toList()
      ..sort(((int, Problem) a, (int, Problem) b) {
        final int severity = a.$2.severity.index.compareTo(b.$2.severity.index);
        if (severity != 0) return severity;
        final int document = place(a.$2).compareTo(place(b.$2));
        return document != 0 ? document : a.$1.compareTo(b.$1);
      });
    final Map<String, ProblemCount> counts = <String, ProblemCount>{};
    ProblemCount total = ProblemCount.none;
    for (final Problem problem in problems) {
      final ProblemCount one = ProblemCount.of(<HuiIssue>[problem.issue]);
      total += one;
      if (problem.documentId case final String id) {
        counts[id] = (counts[id] ?? ProblemCount.none) + one;
      }
    }
    return _All(
      <Problem>[for (final (int, Problem) entry in sorted) entry.$2],
      server,
      counts,
      total,
    );
  }

  static String _placeOf(String path) =>
      path.startsWith(r'$.') ? path.substring(2) : path;

  List<Problem> _findings(SyncProblems? found) {
    if (found == null || found.isEmpty) return const <Problem>[];
    final Map<String, String> ids = <String, String>{
      for (final WorkspaceDoc document in workspace.workspace.docs)
        ?editorSyncKeyOf(document): document.id,
    };
    return <Problem>[
      for (final SyncProblem problem in found.all)
        Problem(
          HuiIssue(
            severity: switch (problem.severity) {
              SyncProblemSeverity.error => HuiSeverity.error,
              SyncProblemSeverity.warning => HuiSeverity.warning,
              SyncProblemSeverity.info => HuiSeverity.info,
            },
            path: _pathOf(problem.pointer),
            message: problem.message,
          ),
          documentId: problem.hasDocument
              ? ids[editorSyncKey(problem.kind, problem.id)]
              : null,
          subject:
              problem.hasDocument &&
                  ids[editorSyncKey(problem.kind, problem.id)] == null
              ? '${problem.kind} ${problem.id}'
              : null,
          byServer: true,
          byEditor: false,
        ),
    ];
  }

  /// `/components/0/id` as the checks of the editor write it.
  static String _pathOf(String pointer) => JsonPath.of(<Object>[
    for (final String step in pointer.split('/').skip(1))
      int.tryParse(step) ?? step.replaceAll('~1', '/').replaceAll('~0', '~'),
  ]).text;

  @override
  void dispose() {
    _timer?.cancel();
    workspace.store.removeListener(_openChanged);
    workspace.workspace.removeListener(_look);
    workspace.images.removeListener(_look);
    workspace.sync?.removeListener(_look);
    workspace.drafts.removeListener(_draftsChanged);
    _typing?.cancel();
    super.dispose();
  }
}

/// A text of Code that was tried on its document. It is [whole] when all of it
/// was, not only whether it is JSON.
final class _Typed {
  const _Typed(this.draft, this.refused, {required this.whole});

  final CodeDraft draft;
  final UnreadReason? refused;
  final bool whole;
}

/// What a document was when it was checked, and what was wrong then.
final class _Checked {
  /// Without a [document] it is the open one, which its store checks.
  _Checked(WorkspaceDoc? document, this.issues)
    : _json = document?.json,
      _id = document?.runtimeId;

  final String? _json, _id;
  final List<HuiIssue> issues;

  bool isOf(WorkspaceDoc document) =>
      identical(_json, document.json) && _id == document.runtimeId;

  bool says(_Checked? other) {
    if (other == null) return issues.isEmpty;
    if (identical(issues, other.issues)) return true;
    if (issues.length != other.issues.length) return false;
    for (int index = 0; index < issues.length; index++) {
      final HuiIssue a = issues[index], b = other.issues[index];
      if (a.severity != b.severity ||
          a.path != b.path ||
          a.message != b.message) {
        return false;
      }
    }
    return true;
  }
}

final class _All {
  const _All(this.problems, this.server, this.counts, this.total);

  final List<Problem> problems, server;
  final Map<String, ProblemCount> counts;
  final ProblemCount total;
}
