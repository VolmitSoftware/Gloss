import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../property/add_button.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/edit_field.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import '../../value/catalog.dart';
import '../../value/entry_list.dart';
import '../../value/inner_rows.dart';
import '../../value/name_field.dart';
import '../../value/name_source.dart';

/// Other names of the channel in one field, with commas between them.
final class AliasesRow extends RowSpec {
  const AliasesRow(super.path, super.label);

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => EditField(
      id: edit.id,
      label: edit.label,
      value: switch (context.value(path)) {
        final List<Object?> names => names.join(', '),
        _ => '',
      },
      placeholder: huiText('Comma separated'),
      code: true,
      locked: edit.locked,
      onRefused: edit.refuse,
      onText: (String text) => edit.write(<Object?>[
        for (final String name in text.split(','))
          if (name.trim().isNotEmpty) name.trim(),
      ]),
    ),
  );
}

/// A sound, or none. An empty name stays in the file: without one the server
/// plays its own sound.
final class SoundOrSilentRow extends RowSpec {
  const SoundOrSilentRow(super.path, super.label);

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => NameField(
      source: NameSource(context.session, context.workspace, Catalog.sounds),
      id: edit.id,
      label: edit.label,
      value: context.value(path) is String
          ? context.text(path)
          : '${context.defaultAt(path) ?? ''}',
      placeholder: huiText('No sound'),
      free: true,
      locked: edit.locked,
      onRefused: edit.refuse,
      onName: edit.write,
    ),
  );
}

/// The server knows one syntax. Only a file that names another one has
/// something to choose.
final class SyntaxRow extends RowSpec {
  const SyntaxRow(super.path, super.label);

  static const String _syntax = 're2';

  @override
  Widget build(PropertyContext context) =>
      context.text(path, _syntax) == _syntax
      ? FactRow(
          label!,
          (PropertyContext _) => _syntax,
          copies: false,
        ).build(context)
      : ChoiceRow(
          path,
          label,
          options: const <Choice>[(_syntax, Words(_syntax))],
        ).build(context);
}

/// Patterns that are taken out of a message or replaced, one after the other.
final class FiltersRow extends RowSpec {
  const FiltersRow(super.path, super.label);

  static const JsonPath _match = JsonPath('match');
  static const JsonPath _replace = JsonPath('replace');
  static const List<RowSpec> _rows = <RowSpec>[
    TextRow(_match, Words('RE2 pattern'), code: true),
    TextRow(_replace, Words('Literal replacement'), code: true),
  ];

  @override
  Widget build(PropertyContext context) => WholeRow(
    context,
    this,
    EntryList(
      part: context,
      path: path,
      label: labelOf(context, this),
      entry: 'filter',
      limit: 256,
      empty: huiText('Nothing here yet'),
      look: (PropertyContext filter, int index) => EntryLook(
        filter.text(_match).isEmpty
            ? huiText('Entry {number}', <String, Object?>{'number': index + 1})
            : filter.text(_match),
        summary: filter.text(_replace),
      ),
      firstField: (PropertyContext filter) => rowId(filter, _match),
      body: (PropertyContext filter, int _, EntryTools _) =>
          InnerRows(filter, _rows, owner: this),
      add: (void Function(Object? value) add) => AddButton(
        huiText('Add filter'),
        () => add(<String, Object?>{'match': 'pattern', 'replace': ''}),
      ),
    ),
  );
}

/// What the one who writes may do.
abstract final class ChatSample {
  static const SampleSwitch mentions = SampleSwitch(
    'mentions',
    Words('Sender can mention players'),
    fallback: true,
  );

  static const List<SampleRow> rows = <SampleRow>[mentions];
}
