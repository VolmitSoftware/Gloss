import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../commands/key_handler.dart';
import '../config/kind_groups.dart';
import '../frame/code_letters.dart';
import '../frame/document_body.dart' show column;
import '../frame/kit_words.dart';
import '../l10n/hui_localizations.dart';
import '../logic/validation.dart';
import '../property/json_path.dart';
import '../property/part_tree.dart';
import '../property/specs.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../session/watch.dart';
import '../state/editor_store.dart';
import '../state/notifier.dart';
import '../state/workspace.dart';
import 'problem_index.dart';

enum _Of { document, workspace, server }

/// The list of problems under the document. The frame gives it its height and
/// its edge.
class ProblemsPanel extends StatefulWidget {
  const ProblemsPanel({super.key});

  static const String tabsId = 'problems-tabs';

  @override
  State<ProblemsPanel> createState() => _ProblemsPanelState();
}

class _ProblemsPanelState extends State<ProblemsPanel> {
  _Of _of = _Of.document;

  /// How many rows are drawn at first and more with each press.
  static const int _page = 200;
  int _limit = _page;

  void _show(_Of of) => setState(() {
    _of = of;
    _limit = _page;
  });

  @override
  Widget build(BuildContext context) => WatchOpen<Object>(
    also: (EditorSession _, OpenWorkspace open) => <Listenable>[
      open.problems,
      open.workspace,
    ],
    pick: (EditorSession session, OpenWorkspace open) => (
      open.problems.revision,
      open.problems.checking,
      open.workspace.activeId,
      open.workspace.contentRevision,
      open.store.documentRevision,
      session.advanced,
    ),
    builder: (BuildContext context, OpenWorkspace open, Object _) =>
        _panel(EditorScope.of(context), open),
  );

  Widget _panel(EditorSession session, OpenWorkspace open) {
    final String? active = open.workspace.activeId;
    final _Of of = _of == _Of.server && !open.isServer ? _Of.workspace : _of;
    final List<Problem> document = active == null
        ? const <Problem>[]
        : open.problems.problemsOf(active);
    final List<Problem> all = open.problems.all;
    final List<Problem> server = open.isServer
        ? open.problems.ofServer
        : const <Problem>[];
    final List<Problem> shown = switch (of) {
      _Of.document => document,
      _Of.workspace => all,
      _Of.server => server,
    };
    return StyledBox(
      styles: const <BoxStyle>[column],
      children: <Widget>[
        WorkBar.header(
          label: huiText('Problems'),
          middle: WorkTabs<_Of>(
            id: ProblemsPanel.tabsId,
            label: huiText('Problems'),
            selected: of,
            onSelected: _show,
            tabs: <WorkTab<_Of>>[
              _tab(_Of.document, document),
              _tab(_Of.workspace, all),
              if (open.isServer) _tab(_Of.server, server),
            ],
          ),
          end: <Widget>[
            if (open.problems.checking) const _Checking(),
            IconButton(
              icon: ArcaneIcon.x(size: IconSize.sm),
              size: ButtonSize.iconSm,
              tooltip: huiText('Close'),
              onPressed: () => session.ui.problemsOpen = false,
            ),
          ],
        ),
        WorkTabPanel(
          tabs: ProblemsPanel.tabsId,
          label: _nameOf(of),
          child: shown.isEmpty
              ? WorkEmpty(
                  title: huiText('No problems'),
                  icon: ArcaneIcon.circleCheck,
                )
              : WorkScroll(
                  padding: 6,
                  child: _list(session, open, shown, names: of != _Of.document),
                ),
        ),
      ],
    );
  }

  static String _nameOf(_Of of) => switch (of) {
    _Of.document => huiText('This document'),
    _Of.workspace => huiText('Workspace'),
    _Of.server => huiText('Server'),
  };

  static WorkTab<_Of> _tab(_Of of, List<Problem> problems) => WorkTab<_Of>(
    of,
    _nameOf(of),
    mark: problems.isEmpty ? null : WorkCount(problems.length),
  );

  Widget _list(
    EditorSession session,
    OpenWorkspace open,
    List<Problem> problems, {
    required bool names,
  }) {
    final int more = problems.length - _limit;
    return WorkList(
      label: huiText('Problems'),
      words: KitWords.list,
      onKey: (KeyPress press, String _) => KeyCommands(session).letter(press),
      children: <Widget>[
        for (final (int index, Problem problem)
            in problems.take(_limit).indexed)
          _row(session, open, problem, index, names: names),
        if (more > 0)
          WorkRow(
            id: 'problems-more',
            name: huiPlural(
              'problems.more',
              more,
              oneEnglish: '{count} more',
              otherEnglish: '{count} more',
            ),
            onTap: () => setState(() => _limit += _page),
          ),
      ],
    );
  }

  WorkRow _row(
    EditorSession session,
    OpenWorkspace open,
    Problem problem,
    int index, {
    required bool names,
  }) {
    final String? id = problem.documentId;
    final WorkspaceDoc? doc = id == null ? null : open.workspace.byId(id);
    final HuiIssue issue = problem.issue;
    final String title = doc?.title ?? problem.subject ?? '';
    return WorkRow(
      id: 'problem-$index',
      name: <String>[
        severityWord(issue.severity),
        if (names && title.isNotEmpty) title,
        issue.message,
      ].join(', '),
      content: ProblemText(
        issue,
        document: names ? title : null,
        part: doc == null ? null : _partOf(session, open, doc, issue),
        path: session.advanced,
      ),
      onTap: doc == null ? null : () => showProblem(session, doc.id, issue),
    );
  }

  /// The name of the part that [issue] is in. The parts of a document that is
  /// not open are known by what the check calls them.
  static String? _partOf(
    EditorSession session,
    OpenWorkspace open,
    WorkspaceDoc doc,
    HuiIssue issue,
  ) {
    if (doc.id != open.workspace.activeId) return issue.componentId;
    final PartTree? parts = session.parts;
    if (parts == null) return issue.componentId;
    final OpenPart part = parts.partAt(
      JsonPath.ofIssue(issue.path, open.store.json),
    );
    return part.ref.isDocument ? kindSingular(doc.kind) : part.line.name;
  }
}

/// Leads to [issue]: its document, the part and the row, or its line in Code.
void showProblem(EditorSession session, String documentId, HuiIssue issue) {
  final OpenWorkspace? open = session.open;
  if (open == null) return;
  if (open.workspace.activeId != documentId ||
      session.ui.inWorld && session.ui.worldPick == null) {
    session.documents.open(documentId);
  }
  final PartTree? parts = session.parts;
  if (parts == null || open.workspace.activeId != documentId) return;
  final JsonPath path = JsonPath.ofIssue(issue.path, open.store.json);
  // On a phone the list lies over the document.
  if (session.ui.sideCovers) session.ui.problemsOpen = false;
  if (open.store.unread != null ||
      open.problems.refusedIn(documentId)?.message == issue.message) {
    session.showInCode(path);
    return;
  }
  final OpenPart part = parts.partAt(path);
  if (open.store.view != EditorView.code) session.editPart(part.ref);
  session.ui.openPart(part.ref, reveal: path);
  // The components of a look are parts only while it is open.
  final PartRef inner = session.parts?.partAt(path).ref ?? part.ref;
  if (inner != part.ref) session.ui.openPart(inner, reveal: path);
}

String severityWord(HuiSeverity severity) => switch (severity) {
  HuiSeverity.error => huiText('Error'),
  HuiSeverity.warning => huiText('Warning'),
  HuiSeverity.info => huiText('Note'),
};

class SeverityIcon extends StatelessWidget {
  const SeverityIcon(this.severity, {super.key});

  final HuiSeverity severity;

  @override
  Widget build(BuildContext context) {
    final WorkColors c = WorkColors.of(context);
    return Icon.catalogue(
      switch (severity) {
        HuiSeverity.error => ArcaneIcon.circleX,
        HuiSeverity.warning => ArcaneIcon.triangleAlert,
        HuiSeverity.info => ArcaneIcon.info,
      },
      size: IconSize.sm,
      tint: switch (severity) {
        HuiSeverity.error => c.problem,
        HuiSeverity.warning => c.warning,
        HuiSeverity.info => c.muted,
      },
    );
  }
}

/// A problem in words: where it is, what is wrong and what helps. Beside each
/// other in a wide list, under each other in a narrow one.
class ProblemText extends StatelessWidget {
  const ProblemText(
    this.issue, {
    this.document,
    this.part,
    this.path = false,
    super.key,
  });

  final HuiIssue issue;
  final String? document, part;

  /// Whether the place in the file shows as well.
  final bool path;

  static const BoxStyle _whole = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.start,
    columnGap: Length.px(8),
    minWidth: Length.zero,
    padding: Insets.symmetric(vertical: Length.px(5)),
  );

  /// The icon belongs to the first line.
  static const BoxStyle _mark = BoxStyle(
    padding: Insets.only(top: Length.px(1)),
    shrink: 0,
  );
  static const BoxStyle _row = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.start,
    columnGap: Length.px(12),
    rowGap: Length.px(2),
    grow: 1,
    minWidth: Length.zero,
    on: <BoxOn>[
      BoxOn(
        BoxWhen.atMost(WorkSize.narrow),
        BoxStyle(direction: FlexDirection.column, align: BoxAlign.stretch),
      ),
    ],
  );
  static const BoxStyle _place = BoxStyle(
    display: BoxDisplay.block,
    width: Length.px(140),
    shrink: 0,
    whiteSpace: WhiteSpace.nowrap,
    overflowX: BoxOverflow.hidden,
    ellipsis: true,
    on: <BoxOn>[
      BoxOn(BoxWhen.atMost(WorkSize.narrow), BoxStyle(width: Length.auto)),
    ],
  );
  static const BoxStyle _words = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(2),
    grow: 1,
    minWidth: Length.zero,
    wordBreaking: WordBreaking.anywhere,
  );
  static const BoxStyle _small = BoxStyle(fontSize: Length.rem(.75));
  static final Expando<BoxStyle> _muted = Expando<BoxStyle>();

  @override
  Widget build(BuildContext context) {
    final WorkColors c = WorkColors.of(context);
    final BoxStyle muted = _muted[c] ??= BoxStyle(color: c.muted);
    final Widget text = StyledBox(
      tag: BoxTag.span,
      styles: const <BoxStyle>[_row],
      children: <Widget>[
        if (document case final String document)
          StyledBox.text(document, styles: const <BoxStyle>[_place]),
        if (part case final String part)
          StyledBox.text(part, styles: <BoxStyle>[_place, muted]),
        StyledBox(
          tag: BoxTag.span,
          styles: const <BoxStyle>[_words],
          children: <Widget>[
            StyledBox.text(issue.message),
            if (issue.fix case final String fix)
              StyledBox.text(
                huiText('Fix: {fix}', <String, Object?>{'fix': fix}),
                styles: <BoxStyle>[_small, muted],
              ),
            if (path &&
                issue.path.isNotEmpty &&
                issue.path != r'$' &&
                !issue.message.contains(issue.path))
              StyledBox.text(
                issue.path,
                reading: BoxReading.ofText,
                styles: <BoxStyle>[_small, codeLetters(context), muted],
              ),
          ],
        ),
      ],
    );
    return StyledBox(
      tag: BoxTag.span,
      styles: const <BoxStyle>[_whole],
      children: <Widget>[
        StyledBox(
          tag: BoxTag.span,
          styles: const <BoxStyle>[_mark],
          children: <Widget>[SeverityIcon(issue.severity)],
        ),
        text,
      ],
    );
  }
}

/// Stands beside the counts while they can still go up.
class _Checking extends StatelessWidget {
  const _Checking();

  @override
  Widget build(BuildContext context) => StyledBox.text(
    huiText('Checking'),
    semantics: const BoxSemantics(role: BoxRole.status),
    styles: <BoxStyle>[
      const BoxStyle(
        fontSize: Length.rem(.75),
        padding: Insets.symmetric(horizontal: Length.px(6)),
      ),
      BoxStyle(color: WorkColors.of(context).muted),
    ],
  );
}
