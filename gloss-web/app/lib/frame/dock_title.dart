import 'package:arcane_ui/arcane_ui.dart';

/// The name of a page of the dock that is not one of several tabs.
class DockTitle extends StatelessWidget {
  const DockTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => StyledBox.text(
    text,
    tag: BoxTag.h2,
    styles: const <BoxStyle>[
      BoxStyle(
        weight: 600,
        fontSize: Length.px(13),
        padding: Insets.symmetric(horizontal: Length.px(4)),
      ),
    ],
  );
}
