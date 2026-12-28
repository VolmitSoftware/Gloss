import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

final Expando<BoxStyle> _letters = Expando<BoxStyle>();

/// The letters of code for ids, paths, keys and values that are only read. The
/// ones of a field grow under a finger, and these do not.
BoxStyle codeLetters(BuildContext context) {
  final WorkColors c = WorkColors.of(context);
  return _letters[c] ??= BoxStyle(
    fonts: FieldLook(c).code.fonts,
    fontSize: const Length.rem(.75),
  );
}
