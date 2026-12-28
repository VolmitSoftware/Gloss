import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../model/gloss_tab_layout.dart';
import '../../property/add_button.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/edit_field.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import '../../value/entry_list.dart';
import '../../value/inner_rows.dart';
import '../../value/value_rows.dart';

/// How many cells the list has. The client makes columns of 20 out of them.
final class EntriesRow extends RowSpec {
  const EntriesRow(super.path, super.label);

  @override
  Widget build(PropertyContext context) {
    final int entries = context.number(path, 20).round();
    final GlossTabPresentation layout = GlossTabPresentation(entries: entries);
    return PropertyRow(
      context,
      this,
      (RowEdit edit) => NumberField(
        id: edit.id,
        label: edit.label,
        value: entries.toDouble(),
        rule: const NumberRule(min: 1, max: 80, whole: true),
        locked: edit.locked,
        onRefused: edit.refuse,
        onWrite: (double? next) =>
            next == null ? edit.clear() : edit.write(next.round()),
      ),
      note: huiText(
        '{columns} columns × {rows} rows; Java 1.21.2 or later.',
        <String, Object?>{'columns': layout.columns, 'rows': layout.rows},
      ),
    );
  }
}

/// One of the skins of the same look, or the own one of the player.
final class SkinRow extends RowSpec {
  const SkinRow(super.path, super.label);

  static List<String> _skins(PropertyContext part) => switch (part.document
      .read(part.root.parent!.parent!.join(const JsonPath('skins')))) {
    final Map<String, Object?> skins => skins.keys.toList(),
    _ => const <String>[],
  };

  @override
  Object? watch(PropertyContext context) => <Object?>[
    super.watch(context),
    ..._skins(context),
  ];

  @override
  Widget build(PropertyContext context) =>
      PropertyRow(context, this, (RowEdit edit) {
        final List<String> skins = _skins(context);
        final String chosen = context.text(path);
        return ArcaneSelect(
          id: edit.id,
          ariaLabel: edit.label,
          disabled: edit.locked,
          value: 'skin:$chosen',
          options: <ArcaneSelectOption>[
            ArcaneSelectOption(label: huiText('None'), value: 'skin:'),
            for (final String skin in skins)
              ArcaneSelectOption(label: skin, value: 'skin:$skin'),
            if (chosen.isNotEmpty && !skins.contains(chosen))
              ArcaneSelectOption(
                label: huiText('{current} (unknown)', <String, Object?>{
                  'current': chosen,
                }),
                value: 'skin:$chosen',
              ),
          ],
          onChanged: (String option) {
            final String skin = option.substring('skin:'.length);
            edit.refuse(skin.isEmpty ? edit.clear() : edit.write(skin));
          },
        );
      });
}

/// How a section writes its players. Without a value it writes them as List
/// names does.
final class FormatRow extends RowSpec {
  const FormatRow(super.path, super.label);

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => EditField(
      id: edit.id,
      label: edit.label,
      value: context.text(path),
      placeholder: r'$player',
      locked: edit.locked,
      onRefused: edit.refuse,
      onText: (String text) => text.isEmpty ? edit.clear() : edit.write(text),
    ),
  );
}

/// The signature of a texture. An empty one is left out of the file.
final class SignatureRow extends RowSpec {
  const SignatureRow(super.path, super.label);

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => EditField(
      id: edit.id,
      label: edit.label,
      value: context.text(path),
      code: true,
      maxLines: 12,
      locked: edit.locked,
      onRefused: edit.refuse,
      onText: (String text) => text.isEmpty ? edit.clear() : edit.write(text),
    ),
    wide: true,
  );
}

/// In which order the players of a section stand: the first key counts most.
final class SortRow extends RowSpec {
  const SortRow(super.path, super.label);

  static const JsonPath _expression = JsonPath('expression');
  static const JsonPath _type = JsonPath('type');
  static const JsonPath _direction = JsonPath('direction');
  static const Words _descending = Words('Descending');
  static const Words _ascending = Words('Ascending');

  static const List<RowSpec> _rows = <RowSpec>[
    ExpressionRow(
      _expression,
      Words('Expression'),
      result: ExpressionKind.text,
    ),
    ChoiceRow(
      _type,
      Words('Type'),
      options: <Choice>[('text', Words('Text')), ('number', Words('Number'))],
    ),
    ChoiceRow(
      _direction,
      Words('Direction'),
      options: <Choice>[('ascending', _ascending), ('descending', _descending)],
    ),
  ];

  @override
  Widget build(PropertyContext context) => WholeRow(
    context,
    this,
    EntryList(
      part: context,
      path: path,
      label: labelOf(context, this),
      entry: 'sort key',
      limit: 16,
      empty: huiText('Nothing here yet'),
      look: (PropertyContext key, int _) => EntryLook(
        key.text(_expression),
        summary: key.text(_direction) == 'descending'
            ? _descending.text
            : _ascending.text,
      ),
      firstField: (PropertyContext key) => rowId(key, _expression),
      body: (PropertyContext key, int _, EntryTools _) =>
          InnerRows(key, _rows, owner: this),
      add: (void Function(Object? value) add) => AddButton(
        huiText('Add sort key'),
        () => add(GlossTabSortKey().toJson()),
      ),
    ),
  );
}
