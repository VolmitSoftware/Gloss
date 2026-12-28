import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../attention/finding.dart';
import '../../config/field_docs.dart';
import '../../frame/kit_words.dart';
import '../../l10n/hui_localizations.dart';
import '../../logic/json_schema.dart';
import '../../logic/validation.dart';
import '../document_editor.dart' show PlacedIssue;
import '../json_path.dart';
import '../property_context.dart';
import '../specs.dart';
import 'held_texts.dart';

/// A setting that somebody asked for: Problems and Search bring it into view.
/// Its row keeps the colour of a chosen row for a moment.
class LitPath extends InheritedWidget {
  const LitPath({
    required this.path,
    required this.number,
    required super.child,
    super.key,
  });

  /// Seen from the document. Null while nothing was asked for.
  final JsonPath? path;
  final int number;

  static LitPath? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LitPath>();

  @override
  bool updateShouldNotify(LitPath oldWidget) =>
      path != oldWidget.path || number != oldWidget.number;
}

/// The problems of one row of the page, for the row itself and for the ones
/// that it draws inside.
class RowProblems extends InheritedWidget {
  const RowProblems({
    required this.row,
    required this.issues,
    required super.child,
    this.alone = false,
    super.key,
  });

  final RowSpec row;
  final List<PlacedIssue> issues;

  /// Whether [row] is the only one of its group, whose title then says what a
  /// list in it is.
  final bool alone;

  static RowProblems? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RowProblems>();

  /// The ones that stand under [spec]: all of them for the row of the page,
  /// else the ones at its own places.
  static List<PlacedIssue> under(
    BuildContext context,
    PropertyContext part,
    RowSpec spec,
  ) {
    final RowProblems? problems = of(context);
    if (problems == null) return const <PlacedIssue>[];
    if (identical(problems.row, spec)) return problems.issues;
    return <PlacedIssue>[
      for (final PlacedIssue issue in problems.issues)
        if (spec.paths.any(
          (JsonPath path) => part.root.join(path).contains(issue.path),
        ))
          issue,
    ];
  }

  /// The one that matters most.
  static HuiIssue? worst(List<PlacedIssue> issues) {
    HuiIssue? worst;
    for (final PlacedIssue issue in issues) {
      if (worst == null || issue.issue.severity.index < worst.severity.index) {
        worst = issue.issue;
      }
    }
    return worst;
  }

  @override
  bool updateShouldNotify(RowProblems oldWidget) =>
      !identical(issues, oldWidget.issues);
}

/// Buttons that the list around [row] puts after its control, such as the one
/// that deletes an entry.
class RowTools extends InheritedWidget {
  const RowTools({
    required this.row,
    required this.tools,
    required super.child,
    super.key,
  });

  final RowSpec row;
  final List<Widget> tools;

  static List<Widget> of(BuildContext context, RowSpec row) {
    final RowTools? around = context
        .dependOnInheritedWidgetOfExactType<RowTools>();
    return around != null && identical(around.row, row)
        ? around.tools
        : const <Widget>[];
  }

  @override
  bool updateShouldNotify(RowTools oldWidget) => true;
}

/// What a control does with its row.
final class RowEdit {
  const RowEdit._(this._state);

  final _PropertyRowState _state;

  PropertyContext get context => _state.widget.context;
  RowSpec get spec => _state.widget.spec;

  /// The name of the setting, for the control.
  String get label => switch (spec.within) {
    null => labelOf(context, spec),
    final Words around => '${labelOf(context, spec)} (${around.text})',
  };

  /// The id of the control, so that a press on the name goes there.
  String get id => rowId(context, spec.path);
  bool get locked => context.locked;

  /// Writes [value] at the row, or at [at] below the part. Null when it was
  /// written, else why not.
  String? write(Object? value, {JsonPath? at}) {
    if (at == null) {
      final String? Function(PropertyContext, Object?)? own = spec.onWrite;
      if (own != null) return own(context, value);
    }
    return context.document.write(
      context.root.join(at ?? spec.path),
      value,
      step: 'change $label',
    );
  }

  String? clear() {
    if (spec.standard case final Object standard) return write(standard);
    for (final JsonPath path in spec.paths) {
      final String? problem = context.document.clear(
        context.root.join(path),
        step: 'reset $label',
      );
      if (problem != null) return problem;
    }
    return null;
  }

  /// What is wrong with the text in the field, or null once it is a value
  /// again. It stands under the row and is never written.
  void refuse(String? reason) => _state._refuse(reason);
}

/// The name of a setting: the one of its row, else the title of the model.
String labelOf(PropertyContext context, RowSpec spec) {
  if (spec.label case final Words label) return label.text;
  final String? title = context.field(spec.path)?.title;
  if (title != null) return huiText(title);
  final Object? last = spec.path.last ?? context.root.last;
  return last is int ? '${last + 1}' : '${last ?? ''}';
}

/// The id of the control at [path] of the open part.
String rowId(PropertyContext context, JsonPath path) =>
    'row-${context.root.join(path).text}';

/// One line of Properties: name, help, control, reset and what is wrong.
///
/// ```dart
/// Widget build(PropertyContext context) => PropertyRow(
///   context,
///   this,
///   (RowEdit edit) => MyControl(value: context.text(path), onChanged: edit.write),
/// );
/// ```
class PropertyRow extends StatefulWidget {
  PropertyRow(
    this.context,
    this.spec,
    this.control, {
    this.wide = false,
    this.note,
    this.hasControlId = true,
  }) : super(
         key: ValueKey<String>('row-${context.placeOnPage}-${spec.path.text}'),
       );

  final PropertyContext context;
  final RowSpec spec;
  final Widget Function(RowEdit edit) control;

  /// Gives the control the whole width under the name.
  final bool wide;

  /// Something to know about the value.
  final String? note;

  /// Whether the control uses [RowEdit.id].
  final bool hasControlId;

  @override
  State<PropertyRow> createState() => _PropertyRowState();
}

class _PropertyRowState extends State<PropertyRow> {
  String? _refused;
  int _shown = 0;

  void _refuse(String? reason) {
    if (reason == _refused || !mounted) return;
    setState(() => _refused = reason);
  }

  @override
  Widget build(BuildContext context) {
    final PropertyContext part = widget.context;
    final RowSpec spec = widget.spec;
    final RowEdit edit = RowEdit._(this);
    final LitPath? lit = LitPath.of(context);
    final JsonPath place = part.root.join(spec.path);
    // The type of a value stands at the same place as the row around it.
    final String line =
        'line-${place.text}${spec.path.isDocument ? '-own' : ''}';
    final bool asked =
        lit != null &&
        lit.path != null &&
        spec.paths.any(
          (JsonPath path) => part.root.join(path).contains(lit.path!),
        );
    if (asked && lit.number != _shown) {
      _shown = lit.number;
      final PageWindow window = PageWindow.of(context);
      window.afterBuild(() => window.reveal(line, smooth: true));
    }
    HeldTexts.note(context, line, held: _refused != null);
    final HuiIssue? worst = RowProblems.worst(
      RowProblems.under(context, part, spec),
    );
    final List<Widget> tools = RowTools.of(context, spec);
    return WorkProperty(
      id: line,
      label: labelOf(part, spec),
      controlId: widget.hasControlId ? edit.id : null,
      control: widget.control(edit),
      tools: tools,
      // Beside its tools a value has no room left on a phone.
      wide:
          widget.wide ||
          tools.isNotEmpty && part.session.ui.viewport <= WorkSize.narrow,
      lit: asked ? lit.number : null,
      tip: _tip(part, spec),
      problem: _refused ?? worst.asProblem,
      warning: worst.asWarning,
      note: worst.asNote ?? widget.note,
      resetLabel: KitWords.resetOf,
      onReset:
          !part.locked &&
              !spec.needed &&
              _differs(part, spec, isEntry: tools.isNotEmpty)
          ? () {
              _refuse(edit.clear());
              // The button goes away with the value.
              widget.hasControlId
                  ? part.session.catchFocus(edit.id)
                  : part.session.catchFocus(line, inside: true);
            }
          : null,
    );
  }

  /// An entry of a map that has no default is taken out with its own Delete.
  static bool _differs(
    PropertyContext context,
    RowSpec spec, {
    required bool isEntry,
  }) {
    for (final JsonPath path in spec.paths) {
      if (!context.isWritten(path)) continue;
      final Object? standard = context.defaultAt(path) ?? spec.standard;
      final Object? value = context.value(path);
      if (standard == null && isEntry) continue;
      // Some kinds leave a default out of what they read.
      if (standard == null || value != null && !sameJson(value, standard)) {
        return true;
      }
    }
    return false;
  }

  static String? _tip(PropertyContext context, RowSpec spec) {
    final GlossJsonField? field = context.field(spec.path);
    final String? key = spec.help ?? field?.docKey;
    final HuiFieldDoc? doc = key == null ? null : huiFieldDoc(key);
    final String? body =
        doc?.body ??
        (field == null || field.summary.isEmpty
            ? null
            : huiText(field.summary));
    // A row that writes nothing itself has no place in the file.
    if (!context.advanced || spec.paths.isEmpty) return body;
    final String place = context.modelPath.join(spec.path).text;
    return <String>[?body, place, ?doc?.citation].join('\n');
  }
}

/// Whether two values of a file are the same. `1` and `1.0` are.
bool sameJson(Object? a, Object? b) => switch ((a, b)) {
  (final num a, final num b) => a == b,
  (final List<Object?> a, final List<Object?> b) =>
    a.length == b.length &&
        <int>[for (int index = 0; index < a.length; index++) index]
            .every((int index) => sameJson(a[index], b[index])),
  (final Map<String, Object?> a, final Map<String, Object?> b) =>
    a.length == b.length &&
        a.keys.every(
          (String name) => b.containsKey(name) && sameJson(a[name], b[name]),
        ),
  _ => a == b,
};
