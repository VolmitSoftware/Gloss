import 'package:arcane_ui/arcane_ui.dart';

import '../session/editor_session.dart';
import 'key_table.dart';

/// Runs the commands of the key table for the keys that no field, list or
/// stage of the page has used.
final class KeyCommands {
  const KeyCommands(this._session);

  final EditorSession _session;

  bool handle(KeyPress press) {
    final bool covered = _session.ui.covered || press.covered;
    if (press.key == BoxKey.escape) {
      if (press.control || press.meta || press.alt || press.shift) return false;
      // What lies over the page closes itself. What is left is the selection.
      return !covered &&
          !press.typing &&
          _session.commands.run('selection.none');
    }
    for (final Shortcut shortcut in KeyTable.all) {
      final String? command = shortcut.command;
      if (command == null || !shortcut.key.matches(press)) continue;
      if (covered && !_worksOver(command)) return shortcut.typing;
      // A key with Ctrl or Cmd that has nothing to do now must not reach the
      // browser, which would save the page or go back.
      return _session.commands.run(command) || press.control || press.meta;
    }
    return false;
  }

  /// For the lists of the page, where a letter leads to a row that begins with
  /// it. One with a command keeps that, whatever the rows are called.
  bool letter(KeyPress press) =>
      press.character != null &&
      !press.control &&
      !press.meta &&
      !press.alt &&
      handle(press);

  /// Over a dialog only the keys count that close it again.
  bool _worksOver(String command) => switch (command) {
    'help.shortcuts' => _session.ui.dialog?.id == 'shortcuts',
    'search.open' => _session.ui.searchOpen,
    'file.save' => true,
    _ => false,
  };
}
