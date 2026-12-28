import 'package:arcane_ui/arcane_ui.dart';

import '../l10n/hui_localizations.dart';

/// "Add look" for the name of a kind of part. The names stand alone in menus
/// and headings, so in English they lose their capital in here.
String addText(String name) => huiText('Add {name}', <String, Object?>{
  'name': huiLocalizations.activeLocale == huiEnglishLocale && name.isNotEmpty
      ? '${name[0].toLowerCase()}${name.substring(1)}'
      : name,
});

/// Lengthens the list above it.
class AddButton extends StatelessWidget implements ButtonSource {
  const AddButton(this.label, this.onPressed, {super.key});

  final String label;

  /// Null under a button that opens a menu.
  final VoidCallback? onPressed;

  /// Where it stands under rows, so the plus is under what they begin with.
  static const BoxStyle place = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    align: BoxAlign.start,
    padding: Insets.symmetric(horizontal: Length.px(4), vertical: Length.px(6)),
  );

  @override
  Button get button => Button.ghost(
    label: label,
    icon: ArcaneIcon.plus(size: IconSize.sm),
    size: ButtonSize.sm,
    onPressed: onPressed,
  );

  @override
  Widget build(BuildContext context) => button;
}
