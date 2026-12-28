import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../commands/key_table.dart';
import '../frame/dialog_box.dart';
import '../l10n/hui_localizations.dart';
import '../session/pane_layout.dart';
import 'dialog_parts.dart';

/// Every key of the editor, from the table that handles them.
class ShortcutsDialog extends StatelessWidget {
  const ShortcutsDialog({super.key});

  static const BoxStyle _columns = BoxStyle(
    display: BoxDisplay.block,
    newspaperColumns: 2,
    columnGap: Length.px(32),
    on: <BoxOn>[
      BoxOn(
        BoxWhen.atMost(PaneLayout.sideCoversBelow),
        BoxStyle(newspaperColumns: 1),
      ),
    ],
  );
  static const BoxStyle _group = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    keepWhole: true,
    padding: Insets.only(bottom: Length.px(16)),
  );

  @override
  Widget build(BuildContext context) => DialogBox(
    title: huiText('Keyboard shortcuts'),
    width: 780,
    child: DialogScroll(
      child: StyledBox(
        styles: const <BoxStyle>[_columns],
        children: <Widget>[
          for (final KeyGroup group in KeyGroup.values)
            StyledBox(
              styles: const <BoxStyle>[_group],
              children: <Widget>[
                WorkHeading(group.label.text, tag: BoxTag.h3),
                for (final Shortcut shortcut in KeyTable.all)
                  if (shortcut.group == group) _Line(shortcut),
              ],
            ),
        ],
      ),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.shortcut);

  final Shortcut shortcut;

  static const BoxStyle _line = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    justify: BoxAlign.spaceBetween,
    columnGap: Length.px(12),
    minHeight: Length.px(26),
    padding: Insets.symmetric(horizontal: Length.px(8)),
  );

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: const <BoxStyle>[_line],
    children: <Widget>[
      StyledBox.text(shortcut.label.text),
      WorkKeys(shortcut.words(context)),
    ],
  );
}
