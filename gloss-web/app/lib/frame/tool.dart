import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../commands/commands.dart';
import '../commands/key_table.dart';
import '../l10n/hui_localizations.dart';
import '../session/editor_session.dart';

/// A tool of a bar for the command [id], with its key in the hint. It goes
/// into the [WorkTools] of a bar, or alone into a [WorkToolButton].
///
/// The command is looked up when the tool is pressed. A tool that cannot run
/// now says why in [off].
WorkTool toolOf(
  EditorSession session,
  String id, {
  required String label,
  required IconData icon,
  String? buttonId,
  String? off,
  bool? pressed,
  int? priority,
  bool startsGroup = false,
}) => WorkTool(
  label,
  id: buttonId,
  icon: icon,
  pressed: pressed,
  priority: priority,
  startsGroup: startsGroup,
  disabledBecause: off,
  shortcut: KeyTable.forCommand(id)?.key,
  onPressed: () => session.commands.run(id),
);

/// A command as an entry of a menu, with its key.
MenuItemAction menuItemOf(Command command) => MenuItemAction(
  label: command.label,
  icon: command.icon?.call(size: IconSize.sm),
  shortcut: command.shortcut?.keys,
  onSelect: command.run,
);

/// The entries that move a row by one.
List<ArcaneMenuItem> moveItems({bool up = true, bool down = true}) =>
    <ArcaneMenuItem>[
      if (up)
        WorkMoveItem.up(
          label: huiText('Move up'),
          icon: ArcaneIcon.arrowUp(size: IconSize.sm),
        ),
      if (down)
        WorkMoveItem.down(
          label: huiText('Move down'),
          icon: ArcaneIcon.arrowDown(size: IconSize.sm),
        ),
    ];
