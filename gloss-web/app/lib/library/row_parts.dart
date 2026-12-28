import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../attention/attention.dart';
import '../frame/code_letters.dart';
import '../l10n/hui_localizations.dart';
import '../session/editor_mode.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';

/// The line under a list that says how much of it only Advanced shows, and
/// switches to it.
WorkRow advancedRow(
  EditorSession session, {
  required String id,
  required String text,
}) => WorkRow(
  id: id,
  name: text,
  content: RowText(text, muted: true),
  leading: ArcaneIcon.layers(size: IconSize.sm),
  onTap: () => session.setMode(EditorMode.advanced),
);

/// The words of a row: its name and, muted after it, what tells it from others
/// or when it counts. Both are cut at the end of the row.
class RowText extends StatelessWidget {
  const RowText(
    this.name, {
    this.note,
    this.code = false,
    this.strong = false,
    this.muted = false,
    super.key,
  });

  final String name;
  final String? note;

  /// Whether the note is an id or a condition.
  final bool code;

  /// For a line that stands over others.
  final bool strong;
  final bool muted;

  static const BoxStyle _line = BoxStyle(
    display: BoxDisplay.block,
    whiteSpace: WhiteSpace.nowrap,
    overflowX: BoxOverflow.hidden,
    ellipsis: true,
  );
  static const BoxStyle _strong = BoxStyle(weight: 600);
  static const BoxStyle _gap = BoxStyle(
    margin: Insets.only(start: Length.px(8)),
  );
  static const BoxStyle _note = BoxStyle(fontSize: Length.rem(.75));

  @override
  Widget build(BuildContext context) {
    final WorkColors c = WorkColors.of(context);
    final BoxStyle quiet = _quietOf(c);
    return StyledBox(
      tag: BoxTag.span,
      // The row may be too narrow for them.
      title: <String>[
        name,
        ?note,
      ].where((String part) => part.isNotEmpty).join(', '),
      styles: <BoxStyle>[_line, if (strong) _strong, if (muted) quiet],
      children: <Widget>[
        StyledBox.text(name, reading: BoxReading.ofText),
        if (note case final String note when note.isNotEmpty)
          // The gap follows the page, the note its own letters.
          StyledBox(
            tag: BoxTag.span,
            styles: const <BoxStyle>[_gap],
            children: <Widget>[
              StyledBox.text(
                note,
                reading: BoxReading.ofText,
                styles: <BoxStyle>[
                  _note,
                  if (code) codeLetters(context),
                  quiet,
                ],
              ),
            ],
          ),
      ],
    );
  }

  static final Expando<BoxStyle> _quiet = Expando<BoxStyle>();
  static BoxStyle _quietOf(WorkColors c) =>
      _quiet[c] ??= BoxStyle(color: c.muted);
}

/// The words of a row that has only a [name], with a tip where it may be cut. A
/// row that draws its name itself says its marks to a screen reader as well.
RowText? tipOf(String name) => name.length > 20 ? RowText(name) : null;

/// The marks of a row that has a menu. Without any, the button of the menu
/// would lie over the end of the name.
List<Widget> marksBesideMenu(List<Widget> marks) =>
    marks.isEmpty ? const <Widget>[SizedBox.shrink()] : marks;

/// The number of problems of a row, or nothing.
List<Widget> problemMarks(ProblemCount problems) => <Widget>[
  if (problems.isNotEmpty)
    WorkCount(problems.shown, tone: problems.tone, label: problems.text),
];

/// The marks of the row of a document: its problems, then the one thing about
/// it that matters most.
List<Widget> documentMarks(
  EditorSession session,
  OpenWorkspace open,
  String documentId,
) => <Widget>[
  ...problemMarks(open.problems.countOf(documentId)),
  ?_stateMark(session.attention.marksOf(documentId)),
];

Widget? _stateMark(Set<DocMark> marks) {
  if (marks.contains(DocMark.duplicate)) {
    return WorkMark(
      huiText('Another document has this runtime id'),
      tone: WorkTone.problem,
      icon: ArcaneIcon.copy,
    );
  }
  if (marks.contains(DocMark.choice)) return const ChoiceMark();
  if (marks.contains(DocMark.draft)) {
    return WorkMark(huiText('Text not applied'), tone: WorkTone.accent);
  }
  if (marks.contains(DocMark.changed)) {
    return WorkMark(huiText('Changed here'), tone: WorkTone.accent);
  }
  if (marks.contains(DocMark.added)) return const AddedMark();
  return null;
}

/// Changed here and on the server.
class ChoiceMark extends StatelessWidget {
  const ChoiceMark({super.key});

  @override
  Widget build(BuildContext context) => WorkMark(
    huiText('Changed on the server too'),
    tone: WorkTone.warning,
    icon: ArcaneIcon.triangleAlert,
  );
}

/// Not on the server yet.
class AddedMark extends StatelessWidget {
  const AddedMark({super.key});

  @override
  Widget build(BuildContext context) =>
      WorkMark(huiText('New'), tone: WorkTone.accent, icon: ArcaneIcon.plus);
}

/// What stands over a list: a search, tabs, or a line with a count.
class ListTop extends StatelessWidget {
  const ListTop({required this.children, super.key});

  final List<Widget> children;

  static const BoxStyle _top = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(4),
    padding: Insets.only(
      left: Length.px(8),
      right: Length.px(8),
      top: Length.px(8),
      bottom: Length.px(4),
    ),
    shrink: 0,
  );

  @override
  Widget build(BuildContext context) =>
      StyledBox(styles: const <BoxStyle>[_top], children: children);
}

/// Takes the room that is left in a line or a column, and fills it.
class Fills extends StatelessWidget {
  const Fills({required this.child, super.key});

  final Widget child;

  static const BoxStyle _fills = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    grow: 1,
    basis: Length.zero,
    minWidth: Length.zero,
    minHeight: Length.zero,
  );

  @override
  Widget build(BuildContext context) =>
      StyledBox(styles: const <BoxStyle>[_fills], children: <Widget>[child]);
}

/// The room around a list that scrolls by itself.
const BoxStyle listRoom = BoxStyle(
  display: BoxDisplay.flex,
  direction: FlexDirection.column,
  grow: 1,
  basis: Length.zero,
  minHeight: Length.zero,
  padding: Insets.only(
    left: Length.px(6),
    right: Length.px(6),
    top: Length.px(4),
  ),
);
