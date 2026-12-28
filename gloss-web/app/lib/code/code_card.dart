import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../frame/code_letters.dart';
import 'code_hover.dart';

/// Explains a key of the text, beside it.
class CodeCard extends StatelessWidget {
  const CodeCard({
    required this.doc,
    required this.area,
    required this.advanced,
    super.key,
  });

  final HuiCodeKeyDoc doc;
  final BoxArea? Function() area;

  /// Whether the source of the text is named as well.
  final bool advanced;

  static const BoxStyle _box = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(4),
    maxWidth: Length.px(420),
    padding: Insets.symmetric(
      horizontal: Length.px(10),
      vertical: Length.px(8),
    ),
    corners: BoxCorners.all(Length.px(4)),
    fontSize: Length.rem(.8125),
    leading: 1.4,
    wordBreaking: WordBreaking.anywhere,
  );
  static const BoxStyle _title = BoxStyle(weight: 600);

  @override
  Widget build(BuildContext context) {
    final WorkColors c = WorkColors.of(context);
    final BoxStyle quiet = BoxStyle(color: c.muted);
    final BoxStyle letters = codeLetters(context);
    return AreaLayer(
      area: area,
      position: FloatingPosition.bottomStart,
      passThrough: true,
      child: StyledBox(
        semantics: const BoxSemantics(role: BoxRole.tooltip),
        styles: <BoxStyle>[
          _box,
          BoxStyle(
            background: c.panel,
            color: c.ink,
            border: BoxLines.all(BoxLine(1, c.border)),
          ),
        ],
        children: <Widget>[
          StyledBox.text(
            doc.title,
            tag: BoxTag.div,
            styles: const <BoxStyle>[_title],
          ),
          StyledBox.text(
            doc.path,
            tag: BoxTag.div,
            styles: <BoxStyle>[letters, quiet],
          ),
          if (doc.body.isNotEmpty && doc.body != doc.title)
            StyledBox.text(doc.body, tag: BoxTag.div),
          if (doc.detail.isNotEmpty)
            StyledBox.text(
              doc.detail,
              tag: BoxTag.div,
              styles: <BoxStyle>[quiet],
            ),
          if (advanced)
            if (doc.citation case final String citation)
              StyledBox.text(
                citation,
                tag: BoxTag.div,
                styles: <BoxStyle>[letters, quiet],
              ),
        ],
      ),
    );
  }
}
