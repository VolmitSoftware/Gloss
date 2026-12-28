import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../l10n/hui_localizations.dart';
import '../../property/add_button.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../value/entry_list.dart';
import '../../value/inner_rows.dart';

/// How an entry of an [EntriesRow] reads in the list.
final class EntryLine {
  const EntryLine(this.name, {this.note, this.swatch});

  final String name;

  /// A second, quiet text.
  final String? note;

  /// A color the entry stands for.
  final Color? swatch;
}

/// One way to add an entry. [make] gets the list and the place of the new
/// entry in it.
final class EntryAdd {
  const EntryAdd(this.label, this.make, {this.icon});

  final Words label;
  final Object? Function(PropertyContext list, int at) make;
  final IconData? icon;
}

/// A list whose entries open in place, each with settings of its own.
///
/// ```dart
/// EntriesRow(
///   JsonPath('relations'),
///   Words('Relations'),
///   entry: 'relation',
///   empty: Words('None'),
///   rows: (PropertyContext entry) => const <RowSpec>[...],
///   line: (PropertyContext entry) => EntryLine(entry.text(JsonPath('when'))),
///   add: <EntryAdd>[EntryAdd(Words('Relation'), (_, _) => <String, Object?>{...})],
/// )
/// ```
///
/// An entry can hold an [EntriesRow] of its own.
final class EntriesRow extends RowSpec {
  const EntriesRow(
    super.path,
    super.label, {
    required this.entry,
    required this.rows,
    required this.line,
    required this.add,
    required this.empty,
    this.limit,
    super.help,
    super.advanced,
    super.shownWhen,
  });

  /// What one entry is called in the history, in English.
  final String entry;

  /// Their paths are seen from the entry.
  final List<RowSpec> Function(PropertyContext entry) rows;
  final EntryLine Function(PropertyContext entry) line;
  final List<EntryAdd> add;

  /// Stands in the place of an empty list.
  final Words empty;

  /// The most entries that the server takes.
  final int? limit;

  @override
  Widget build(PropertyContext context) => WholeRow(
    context,
    this,
    EntryList(
      key: ValueKey<String>('entries-${context.root.join(path).text}'),
      part: context,
      path: path,
      label: label!.text,
      entry: entry,
      empty: empty.text,
      limit: limit,
      look: (PropertyContext entry, int _) {
        final EntryLine line = this.line(entry);
        return EntryLook(
          line.name,
          summary: line.note,
          leading: line.swatch == null ? null : _Swatch(line.swatch!),
        );
      },
      body: (PropertyContext entry, int _, EntryTools _) =>
          InnerRows(entry, rows(entry), owner: this, depth: 1),
      add: (void Function(Object? value) put) => _AddButton(this, context, put),
    ),
  );
}

class _AddButton extends StatelessWidget {
  const _AddButton(this.spec, this.part, this.put);

  final EntriesRow spec;
  final PropertyContext part;
  final void Function(Object? value) put;

  void _add(EntryAdd kind) {
    final int length = switch (part.value(spec.path)) {
      final List<Object?> list => list.length,
      _ => 0,
    };
    put(kind.make(part, length));
  }

  @override
  Widget build(BuildContext context) => spec.add.length == 1
      ? AddButton(
          addText(spec.add.single.label.text),
          () => _add(spec.add.single),
        )
      : ArcaneDropdownMenu(
          trigger: AddButton(huiText('Add'), null),
          items: <ArcaneMenuItem>[
            for (final EntryAdd kind in spec.add)
              MenuItemAction(
                label: kind.label.text,
                icon: kind.icon?.call(size: IconSize.sm),
                onSelect: () => _add(kind),
              ),
          ],
        );
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => StyledBox(
    semantics: BoxSemantics.decoration,
    styles: <BoxStyle>[
      BoxStyle(
        width: const Length.px(12),
        height: const Length.px(12),
        shrink: 0,
        corners: const BoxCorners.all(Length.px(3)),
        background: color,
        border: BoxLines.all(BoxLine(1, WorkColors.of(context).border)),
      ),
    ],
  );
}
