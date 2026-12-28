import 'package:arcane_ui/arcane_ui.dart' show IconData;

import '../l10n/words.dart';
import 'key_table.dart';

/// Where a command stands in Search.
enum CommandGroup {
  file(Words('File')),
  edit(Words('Edit')),
  selection(Words('Selection')),
  add(Words('Add')),
  view(Words('View')),
  canvas(Words('Canvas')),
  help(Words('Help'));

  const CommandGroup(this.label);

  final Words label;
}

/// Something the editor can do now. Search lists it, a key or a menu runs it.
final class Command {
  const Command(
    this.id,
    this.label,
    this.group,
    this.run, {
    this.icon,
    this.also = '',
  });

  final String id;
  final String label;
  final CommandGroup group;
  final IconData? icon;

  /// More words that Search finds it by.
  final String also;
  final void Function() run;

  /// The key that runs it.
  Shortcut? get shortcut => KeyTable.forCommand(id);
}
