import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../attention/attention.dart';
import '../../commands/key_handler.dart';
import '../../frame/kit_words.dart';
import '../../library/row_parts.dart' show RowText, problemMarks;
import '../../session/document_view.dart';
import '../add_button.dart';
import '../json_path.dart';
import '../part_tree.dart';
import '../property_context.dart';
import '../specs.dart';

/// The parts of [parts] on the page of a document that says little without
/// them.
GroupSpec partsOnPage(PartGroup parts) => GroupSpec(
  id: 'parts-${parts.id}',
  label: parts.label,
  open: true,
  advanced: parts.advanced,
  rows: <RowSpec>[PartsRow(parts)],
);

/// Every part of [group] as a row that opens it.
final class PartsRow extends RowSpec {
  PartsRow(this.group) : super(JsonPath.document, group.label);

  final PartGroup group;

  /// The parts show their problems and what is set in them.
  @override
  List<JsonPath> get paths => const <JsonPath>[];

  static ProblemCount _problems(OpenPart part) =>
      ProblemCount.of(part.context.document.problemsBelow(part.context.root));

  @override
  Object? watch(PropertyContext context) => <Object?>[
    for (final (OpenPart part, int depth) in _shown(context)) ...<Object?>[
      '${part.ref}',
      depth,
      part.context.value(JsonPath.document),
      _problems(part).text,
    ],
  ];

  Iterable<(OpenPart, int)> _shown(PropertyContext context) sync* {
    final PartTree parts = context.session.parts!;
    for (final OpenPart part in parts.entries(group)) {
      yield (part, 0);
      for (final PartGroup below in group.below) {
        if (below.advanced && !context.advanced) continue;
        for (final OpenPart inner in parts.entries(below, within: part)) {
          yield (inner, 1);
        }
      }
    }
  }

  @override
  Widget build(PropertyContext context) => StyledBox(
    children: <Widget>[
      // In line with the names of the settings around it.
      StyledBox(
        styles: const <BoxStyle>[
          BoxStyle(padding: Insets.symmetric(horizontal: Length.px(4))),
        ],
        children: <Widget>[
          WorkList(
            label: group.label.text,
            words: KitWords.list,
            onKey: (KeyPress press, String _) =>
                KeyCommands(context.session).letter(press),
            children: <Widget>[
              for (final (OpenPart part, int depth) in _shown(context))
                _row(context, part, depth),
            ],
          ),
        ],
      ),
      if (!context.locked && group.add.isNotEmpty)
        StyledBox(
          styles: const <BoxStyle>[AddButton.place],
          children: <Widget>[
            for (final PartAdd add in group.add)
              if (context.advanced || !add.advanced)
                AddButton(
                  addText(add.label.text),
                  () => context.session.parts!.add(group, add),
                ),
          ],
        ),
    ],
  );

  static WorkRow _row(PropertyContext context, OpenPart part, int depth) {
    final PartLine line = part.line;
    return WorkRow(
      id: '${part.ref}',
      name: line.name,
      depth: depth,
      content: RowText(line.name, note: line.note, muted: line.muted),
      leading: line.leading ?? line.icon?.call(size: IconSize.sm),
      marks: problemMarks(_problems(part)),
      onTap: () => context.session.ui.openPart(part.ref),
    );
  }
}
