import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../attention/finding.dart';
import '../frame/kit_words.dart';
import '../l10n/hui_localizations.dart';
import '../logic/validation.dart';
import '../property/document_editor.dart' show PlacedIssue;
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/rows/property_row.dart';
import '../property/rows/raw_rows.dart';
import '../property/specs.dart';
import '../session/document_view.dart';
import '../state/editor_store.dart' show EditorView;

/// The rows of a value that has several settings, such as one action.
class InnerRows extends StatelessWidget {
  const InnerRows(
    this.part,
    this.rows, {
    this.owner,
    this.depth = 0,
    super.key,
  });

  /// Where the value stands. The paths of [rows] are below it.
  final PropertyContext part;
  final List<RowSpec> rows;

  /// The row that these belong to. Its problems that none of them shows stand
  /// above them.
  final RowSpec? owner;
  final int depth;

  /// The ones that show now.
  static List<RowSpec> shown(PropertyContext part, List<RowSpec> rows) =>
      <RowSpec>[
        for (final RowSpec row in rows)
          if ((part.advanced || !row.advanced) &&
              (row.shownWhen?.call(part) ?? true))
            row,
      ];

  @override
  Widget build(BuildContext context) {
    final List<RowSpec> shown = InnerRows.shown(part, rows);
    return WorkProperties(
      depth: depth + Folded._depthOf(context),
      children: <Widget>[
        if (owner case final RowSpec owner) LooseProblems(part, owner, shown),
        for (final RowSpec row in shown)
          _Keyed(
            row.path.isDocument
                ? _Rest(part, <RowSpec>[
                    for (final RowSpec other in shown)
                      if (!identical(other, row)) other,
                  ], row.build(part))
                : row.build(part),
            key: ValueKey<String>(
              '${part.placeOnPage}/${row.path.text}/${row.label?.english}',
            ),
          ),
      ],
    );
  }
}

/// Around rows that a fold has opened, so that they stand out from the ones
/// after them.
class Folded extends InheritedWidget {
  const Folded._(this._depth, {required super.child});

  static Widget around(BuildContext context, Widget child) =>
      Folded._(_depthOf(context) + 1, child: child);

  final int _depth;

  static int _depthOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Folded>()?._depth ?? 0;

  @override
  bool updateShouldNotify(Folded oldWidget) => _depth != oldWidget._depth;
}

class _Keyed extends StatelessWidget {
  const _Keyed(this.child, {super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// Around a row for the whole value, such as its type: the problems that one of
/// the [others] shows stand there and not here as well.
class _Rest extends StatelessWidget {
  const _Rest(this.part, this.others, this.child);

  final PropertyContext part;
  final List<RowSpec> others;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final RowProblems? around = RowProblems.of(context);
    if (around == null) return child;
    return RowProblems(
      row: around.row,
      issues: <PlacedIssue>[
        for (final PlacedIssue issue in around.issues)
          if (!_isAt(part, others, issue.path)) issue,
      ],
      alone: around.alone,
      child: child,
    );
  }
}

/// Whether one of [rows] shows a problem at [path].
bool _isAt(PropertyContext part, List<RowSpec> rows, JsonPath path) => rows.any(
  (RowSpec row) =>
      row.paths.any((JsonPath own) => part.root.join(own).contains(path)),
);

/// A row whose control is a list or another set of rows. Its name is left out
/// where the group around it has it already.
class WholeRow extends StatelessWidget {
  const WholeRow(this.part, this.spec, this.child, {super.key});

  final PropertyContext part;
  final RowSpec spec;
  final Widget child;

  static const BoxStyle _column = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    minWidth: Length.zero,
  );

  @override
  Widget build(BuildContext context) {
    final RowProblems? around = RowProblems.of(context);
    final List<PlacedIssue> all = around?.issues ?? const <PlacedIssue>[];
    final JsonPath place = part.root.join(spec.path);
    // What is inside shows its own.
    final List<PlacedIssue> own = <PlacedIssue>[], inside = <PlacedIssue>[];
    for (final PlacedIssue issue in all) {
      (issue.path == place ? own : inside).add(issue);
    }
    if (around != null && around.alone && identical(around.row, spec)) {
      return StyledBox(
        styles: const <BoxStyle>[_column],
        children: <Widget>[
          if (own.isNotEmpty) _Notices(own),
          RowProblems(row: spec, issues: inside, alone: true, child: child),
        ],
      );
    }
    return RowProblems(
      row: spec,
      issues: own,
      child: PropertyRow(
        part,
        spec,
        (RowEdit edit) => RowProblems(
          row: around?.row ?? spec,
          issues: inside,
          alone: around?.alone ?? false,
          child: child,
        ),
        wide: true,
        hasControlId: false,
      ),
    );
  }
}

class _Notices extends StatelessWidget {
  const _Notices(this.issues);

  final List<PlacedIssue> issues;

  @override
  Widget build(BuildContext context) => WorkNotices(
    <WorkNotice>[
      for (final PlacedIssue issue in issues)
        WorkNotice(
          id: 'loose-${issue.path.text}-${issue.issue.message}',
          tone: issue.issue.severity.tone,
          text: issue.issue.message,
        ),
    ],
    more: KitWords.more,
    less: huiText('Less'),
  );
}

/// The problems of a value that belong to none of the [shown] rows.
class LooseProblems extends StatelessWidget {
  const LooseProblems(this.part, this.owner, this.shown, {super.key});

  final PropertyContext part;
  final RowSpec owner;
  final List<RowSpec> shown;

  @override
  Widget build(BuildContext context) {
    final List<PlacedIssue> issues = <PlacedIssue>[
      for (final PlacedIssue issue
          in RowProblems.of(context)?.issues ?? const <PlacedIssue>[])
        if (part.root.contains(issue.path) && !_isAt(part, shown, issue.path))
          issue,
    ];
    return issues.isEmpty ? const SizedBox.shrink() : _Notices(issues);
  }
}

/// The worst problem at or below [path].
HuiIssue? worstBelow(BuildContext context, JsonPath path) =>
    RowProblems.worst(<PlacedIssue>[
      for (final PlacedIssue issue
          in RowProblems.of(context)?.issues ?? const <PlacedIssue>[])
        if (path.contains(issue.path)) issue,
    ]);

/// A row for every key of the object [at] a place in [part] that no control
/// knows, so that Advanced shows all that the file has. Without [advanced] they
/// show always, for a value that has no controls at all.
List<RowSpec> otherKeys(
  PropertyContext part,
  Set<String> known, {
  JsonPath at = JsonPath.document,
  bool advanced = true,
}) => switch (part.value(at)) {
  final Map<String, Object?> map when part.advanced || !advanced => <RowSpec>[
    for (final String key in map.keys)
      if (!known.contains(key)) RawRow(at.key(key), null, advanced: advanced),
  ],
  _ => const <RowSpec>[],
};

/// Stands for a value of another shape than its controls can change.
class Unreadable extends StatelessWidget {
  const Unreadable(this.part, {super.key});

  final PropertyContext part;

  @override
  Widget build(BuildContext context) => WorkEmpty(
    title: huiText('Cannot be read'),
    actions: <Widget>[
      Button.outline(
        label: huiText('Open Code'),
        size: ButtonSize.sm,
        onPressed: () => part.session.showView(EditorView.code),
      ),
    ],
  );
}

/// A list or a set of rows inside of a row that has its name already.
class NamelessRow extends StatelessWidget {
  const NamelessRow(this.spec, this.part, {super.key});

  final RowSpec spec;
  final PropertyContext part;

  @override
  Widget build(BuildContext context) => RowProblems(
    row: spec,
    issues: RowProblems.of(context)?.issues ?? const <PlacedIssue>[],
    alone: true,
    child: spec.build(part),
  );
}

/// Rows that belong together without an object of their own in the file.
final class RowsRow extends RowSpec {
  /// [id] names the group on the page; it is no place in the file.
  RowsRow(String id, Words label, this.rows) : super(JsonPath(id), label);

  final List<RowSpec> rows;

  @override
  List<JsonPath> get paths => <JsonPath>[
    for (final RowSpec row in rows) ...row.paths,
  ];

  @override
  Iterable<(PropertyContext, RowSpec)> inside(PropertyContext context) =>
      <(PropertyContext, RowSpec)>[
        for (final RowSpec row in rows) (context, row),
      ];

  @override
  Widget build(PropertyContext context) => InnerRows(context, rows, depth: 1);
}
