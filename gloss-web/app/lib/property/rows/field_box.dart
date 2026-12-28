import 'package:arcane_ui/arcane_ui.dart';

/// A field with its [tools] beside it and what belongs to it [under] it.
class FieldBox extends StatelessWidget {
  const FieldBox(
    this.field, {
    this.tools = const <Widget>[],
    this.under = const <Widget>[],
    super.key,
  });

  final Widget field;
  final List<Widget> tools, under;

  static const BoxStyle _column = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(4),
    minWidth: Length.zero,
  );
  static const BoxStyle _line = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.start,
    columnGap: Length.px(4),
    minWidth: Length.zero,
  );
  static const BoxStyle _grows = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    grow: 1,
    basis: Length.zero,
    minWidth: Length.zero,
  );

  /// The box stays around the field with nothing under it too: with another
  /// tree the field would lose the caret in the middle of a word.
  @override
  Widget build(BuildContext context) => StyledBox(
    styles: const <BoxStyle>[_column],
    children: <Widget>[
      if (tools.isEmpty)
        field
      else
        StyledBox(
          styles: const <BoxStyle>[_line],
          children: <Widget>[
            StyledBox(
              styles: const <BoxStyle>[_grows],
              children: <Widget>[field],
            ),
            ...tools,
          ],
        ),
      ...under,
    ],
  );
}
