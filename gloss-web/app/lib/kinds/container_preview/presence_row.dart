import 'package:arcane_ui/arcane_ui.dart';

import '../../frame/kit_words.dart';
import '../../property/property_context.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';

/// Whether a block of the file is there at all, such as the box of a card or
/// the repeat of an element. Off takes it out with all it had, and Undo brings
/// it back.
final class PresenceRow extends RowSpec {
  const PresenceRow(
    super.path,
    super.label, {
    this.starts = const <String, Object?>{},
    this.make,
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
  });

  /// What the block has at first.
  final Map<String, Object?> starts;

  /// The same where it depends on the rest of the file. Goes before [starts].
  final Map<String, Object?> Function(PropertyContext context)? make;

  @override
  Object? watch(PropertyContext context) => context.isWritten(path);

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => ToggleSwitch(
      states: KitWords.onOff,
      id: edit.id,
      value: context.isWritten(path),
      label: '',
      ariaLabel: edit.label,
      onChanged: edit.locked
          ? null
          : (bool on) => edit.refuse(
              on ? edit.write(make?.call(context) ?? starts) : edit.clear(),
            ),
    ),
  );
}
