import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../attention/finding.dart';
import '../logic/validation.dart';
import '../property/document_editor.dart' show PlacedIssue;
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/rows/group_row.dart' show FoldButton;
import '../property/rows/property_row.dart';
import '../property/specs.dart';
import 'inner_rows.dart';

/// A value with many settings that few people change. It stays folded until
/// somebody opens it, or until a problem or a search leads into it.
final class FoldRow extends RowSpec {
  FoldRow(this.row, {super.advanced, super.shownWhen})
    : super(row.path, row.label);

  final RowSpec row;

  @override
  List<JsonPath> get paths => row.paths;

  @override
  Object? fresh(PropertyContext context) => row.fresh(context);

  @override
  Iterable<(PropertyContext, RowSpec)> inside(PropertyContext context) =>
      <(PropertyContext, RowSpec)>[(context, row)];

  @override
  Widget build(PropertyContext context) => _Fold(
    this,
    context,
    key: ValueKey<String>('fold-${context.root.join(path).text}'),
  );
}

class _Fold extends StatefulWidget {
  const _Fold(this.spec, this.context, {super.key});

  final FoldRow spec;
  final PropertyContext context;

  @override
  State<_Fold> createState() => _FoldState();
}

class _FoldState extends State<_Fold> {
  int _shown = 0;

  PropertyContext get _part => widget.context;

  /// The values inside, wherever they stand.
  bool _holds(JsonPath path) => widget.spec.row.paths.any(
    (JsonPath own) => _part.root.join(own).contains(path),
  );

  /// How many settings of it the file has.
  int get _set => switch (widget.spec.row) {
    RowsRow(:final List<RowSpec> rows) =>
      rows.where((RowSpec row) => row.paths.any(_part.isWritten)).length,
    final RowSpec row => switch (_part.value(row.path)) {
      final Map<String, Object?> value when _part.isWritten(row.path) =>
        value.length,
      _ => 0,
    },
  };

  /// The same for every value of this sort, so that somebody who sets the
  /// display of several buttons finds it open.
  String get _key =>
      'fold/${_part.kind.name}/${_part.modelPath.join(widget.spec.path).text}';

  void _toggle(bool open) {
    _part.session.ui.setGroup(_key, open);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final RowSpec row = widget.spec.row;
    final LitPath? lit = LitPath.of(context);
    final bool asked = lit?.path != null && _holds(lit!.path!);
    if (asked && lit.number != _shown) {
      _shown = lit.number;
      _part.session.ui.setGroup(_key, true);
    }
    final bool open = _part.session.ui.groupOpen(_key) ?? false;
    final HuiIssue? worst = open
        ? null
        : RowProblems.worst(<PlacedIssue>[
            for (final PlacedIssue issue
                in RowProblems.of(context)?.issues ?? const <PlacedIssue>[])
              if (_holds(issue.path)) issue,
          ]);
    final String name = labelOf(_part, row);
    return StyledBox(
      styles: const <BoxStyle>[
        BoxStyle(
          display: BoxDisplay.flex,
          direction: FlexDirection.column,
          minWidth: Length.zero,
        ),
      ],
      children: <Widget>[
        WorkProperty(
          label: name,
          problem: worst.asProblem,
          warning: worst.asWarning,
          note: worst.asNote,
          control: FoldButton(
            name: name,
            set: _set,
            open: open,
            onToggle: () => _toggle(!open),
          ),
        ),
        if (open)
          Folded.around(
            context,
            WorkFade(show: _key, child: NamelessRow(row, _part)),
          ),
      ],
    );
  }
}
