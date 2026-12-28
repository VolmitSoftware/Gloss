/// Rows and parts that several kinds of the game screen have.
library;

import 'package:arcane_ui/arcane_ui.dart';

import '../../frame/kit_words.dart';
import '../../l10n/hui_localizations.dart';
import '../../logic/duration_value.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/number_rows.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';

/// `section-1`, or the first of `section-2`, `section-3`, ... that is free.
String numbered(String stem, Iterable<String> taken) {
  int number = 1;
  while (taken.contains('$stem-$number')) {
    number++;
  }
  return '$stem-$number';
}

/// The names of the entries of [group] below [holder].
Set<String> keysOf(PropertyContext holder, JsonPath list) =>
    switch (holder.value(list)) {
      final Map<String, Object?> map => map.keys.toSet(),
      final List<Object?> entries => <String>{
        for (final Object? entry in entries)
          if (entry case {'id': final String id}) id,
      },
      _ => const <String>{},
    };

/// Says that a list is full. Answers null, so that nothing is opened.
String? listIsFull(PropertyContext holder, int limit) {
  holder.session.messages.problem(
    huiText('At most {max}', <String, Object?>{'max': limit}),
  );
  return null;
}

/// A "+" that puts what [make] answers under a new name or at the end, up to
/// [limit] entries.
PartAdd addUpTo(
  int limit,
  Words label,
  JsonPath list, {
  required String stem,
  required Object? Function(PropertyContext holder, String id) make,
  bool named = false,
}) => PartAdd.by(
  label,
  run: (PropertyContext holder) {
    final Object? entries = holder.value(list);
    final int count = switch (entries) {
      final Map<String, Object?> map => map.length,
      final List<Object?> all => all.length,
      _ => 0,
    };
    if (count >= limit) return listIsFull(holder, limit);
    final String id = numbered(stem, keysOf(holder, list));
    final JsonPath place = holder.root.join(list);
    final String? refused = named
        ? holder.document.write(
            place.key(id),
            make(holder, id),
            step: 'add part',
          )
        : holder.document.insert(
            place,
            count,
            make(holder, id),
            step: 'add part',
          );
    if (refused == null) return id;
    holder.session.messages.problem(refused);
    return null;
  },
);

/// Whether a block of the file is there at all, such as a native objective.
/// Its other rows show once it is.
final class BlockRow extends RowSpec {
  const BlockRow(Words label, this.starts) : super(JsonPath.document, label);

  /// What the block has at first.
  final Map<String, Object?> starts;

  static bool isThere(PropertyContext block) =>
      block.isWritten(JsonPath.document);

  @override
  Object? watch(PropertyContext context) => isThere(context);

  /// The switch itself takes the block out, so there is nothing to reset.
  @override
  List<JsonPath> get paths => const <JsonPath>[];

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => ToggleSwitch(
      states: KitWords.onOff,
      id: edit.id,
      value: isThere(context),
      label: '',
      ariaLabel: edit.label,
      onChanged: edit.locked
          ? null
          : (bool on) => edit.refuse(
              on
                  ? edit.write(starts)
                  : context.document.remove(
                      context.root,
                      step: 'delete ${edit.label}',
                    ),
            ),
    ),
  );
}

/// How often something is read again. Without a value Gloss decides.
final class AutomaticTimeRow extends RowSpec {
  const AutomaticTimeRow(
    super.path,
    super.label, {
    super.advanced,
    this.start = 20,
    this.min = 1,
    this.max = 72000,
  });

  /// What the field starts with, in ticks.
  final int start;
  final double min, max;

  @override
  Widget build(PropertyContext context) =>
      PropertyRow(context, this, (RowEdit edit) {
        final double? value = switch (context.value(path)) {
          final num ticks => ticks.toDouble(),
          _ => null,
        };
        return StyledBox(
          styles: const <BoxStyle>[
            BoxStyle(
              display: BoxDisplay.flex,
              align: BoxAlign.center,
              wrap: true,
              columnGap: Length.px(10),
              rowGap: Length.px(4),
              minWidth: Length.zero,
            ),
          ],
          children: <Widget>[
            Checkbox(
              value: value == null,
              label: huiText('Automatic'),
              ariaLabel: huiText('{name}, automatic', <String, Object?>{
                'name': edit.label,
              }),
              onChanged: edit.locked
                  ? null
                  : (bool on) =>
                        edit.refuse(on ? edit.clear() : edit.write(start)),
            ),
            if (value != null)
              TimeField(
                value,
                HuiDurationUnit.ticks,
                field: NumberField(
                  id: edit.id,
                  label: edit.label,
                  value: value,
                  rule: NumberRule(min: min, max: max, whole: true),
                  unit: HuiDurationUnit.ticks.suffix,
                  locked: edit.locked,
                  onRefused: edit.refuse,
                  onWrite: (double? next) =>
                      next == null ? edit.clear() : edit.write(next.round()),
                ),
              ),
          ],
        );
      }, hasControlId: context.value(path) != null);
}
