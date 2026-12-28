import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../frame/kit_words.dart';
import '../../l10n/hui_localizations.dart';
import '../../logic/json_schema.dart';
import '../property_context.dart';
import '../specs.dart';
import 'property_row.dart';

/// On or off.
final class SwitchRow extends RowSpec {
  const SwitchRow(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    super.within,
    this.fallback = false,
  });

  /// What counts when neither the file nor the JSON model says it.
  final bool fallback;

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => ToggleSwitch(
      states: KitWords.onOff,
      id: edit.id,
      value: context.flag(
        path,
        fallback: switch (context.defaultAt(path)) {
          final bool standard => standard,
          _ => fallback,
        },
      ),
      label: '',
      ariaLabel: edit.label,
      onChanged: edit.locked ? null : (bool on) => edit.refuse(edit.write(on)),
    ),
  );
}

/// One accepted value with its name.
typedef Choice = (Object?, Words);

/// One of a few values. Up to four short ones stand side by side, more are a
/// menu.
final class ChoiceRow extends RowSpec {
  const ChoiceRow(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    this.options,
    this.menu = false,
    this.none,
    this.anyCase = false,
    this.also = const <String, String>{},
    this.beside,
  });

  /// Null takes the values that the JSON model accepts, by their own names.
  final List<Choice>? options;

  /// Always a menu, for long names.
  final bool menu;

  /// The name of having no value, which takes it out of the file.
  final Words? none;

  /// Whether the server reads the value in capitals as well.
  final bool anyCase;

  /// More names that the server reads, each with the option it stands for.
  final Map<String, String> also;

  /// A picture of the value next to the menu.
  final Widget Function(PropertyContext context, Object? value)? beside;

  static final Map<GlossJsonField, List<Choice>> _known =
      Map<GlossJsonField, List<Choice>>.identity();

  static List<Choice> valuesOf(GlossJsonField? field) => field == null
      ? const <Choice>[]
      : _known.putIfAbsent(
          field,
          () => <Choice>[
            for (final GlossJsonValue value in field.values)
              (_decode(value.literal), Words(_plain(value.literal))),
          ],
        );

  static Object? _decode(String literal) {
    try {
      return jsonDecode(literal);
    } on FormatException {
      return literal;
    }
  }

  static String _plain(String literal) {
    final Object? value = _decode(literal);
    return value is String ? value : literal;
  }

  @override
  Widget build(PropertyContext context) => PropertyRow(context, this, (
    RowEdit edit,
  ) {
    final List<Choice> choices = <Choice>[
      if (none case final Words none) (null, none),
      ...options ?? valuesOf(context.field(path)),
    ];
    final Object? value = switch (context.value(path) ??
        (none == null ? context.defaultAt(path) : null)) {
      final String text when anyCase =>
        also[text.trim().toLowerCase()] ?? text.trim().toLowerCase(),
      final Object? other => other,
    };
    final int chosen = choices.indexWhere(
      (Choice choice) => sameJson(choice.$1, value),
    );
    String? write(int index) => choices[index].$1 == null
        ? edit.clear()
        : edit.write(choices[index].$1);
    // Names out of the file are no sentences, so they stay as they are.
    String name(Words words) => options == null ? words.english : words.text;
    final bool short =
        !menu &&
        choices.length <= 4 &&
        (chosen >= 0 || value == null) &&
        choices.fold(
              0,
              (int sum, Choice choice) => sum + name(choice.$2).length + 3,
            ) <=
            34;
    if (short) {
      return WorkChoice<int>(
        id: edit.id,
        label: edit.label,
        value: chosen < 0 ? null : chosen,
        disabled: edit.locked,
        options: <WorkOption<int>>[
          for (final (int index, Choice choice) in choices.indexed)
            WorkOption<int>(index, name(choice.$2)),
        ],
        onChanged: (int index) => edit.refuse(write(index)),
      );
    }
    final Widget select = ArcaneSelect(
      id: edit.id,
      ariaLabel: edit.label,
      disabled: edit.locked,
      value: chosen < 0 ? (value == null ? null : 'unknown') : '$chosen',
      options: <ArcaneSelectOption>[
        for (final (int index, Choice choice) in choices.indexed)
          ArcaneSelectOption(label: name(choice.$2), value: '$index'),
        if (chosen < 0 && value != null)
          ArcaneSelectOption(
            label: huiText('{current} (unknown)', <String, Object?>{
              'current': '$value',
            }),
            value: 'unknown',
          ),
      ],
      onChanged: (String index) {
        final int? at = int.tryParse(index);
        if (at != null) edit.refuse(write(at));
      },
    );
    return switch (beside) {
      final Widget Function(PropertyContext, Object?) beside => StyledBox(
        styles: const <BoxStyle>[_pair],
        children: <Widget>[
          StyledBox(
            styles: const <BoxStyle>[BoxStyle(grow: 1, minWidth: Length.zero)],
            children: <Widget>[select],
          ),
          beside(context, value),
        ],
      ),
      null => select,
    };
  });

  static const BoxStyle _pair = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(6),
    minWidth: Length.zero,
  );
}

/// Several of a few values.
final class ChipsRow extends RowSpec {
  const ChipsRow(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    this.options,
  });

  /// Null takes the values that the JSON model accepts in the list.
  final List<Choice>? options;

  @override
  Widget build(PropertyContext context) => PropertyRow(context, this, (
    RowEdit edit,
  ) {
    final GlossJsonField? field = context.field(path);
    final List<Choice> choices =
        options ??
        switch (field?.node) {
          GlossJsonArray(:final List<GlossJsonValue> itemValues) => <Choice>[
            for (final GlossJsonValue value in itemValues)
              (
                ChoiceRow._decode(value.literal),
                Words(ChoiceRow._plain(value.literal)),
              ),
          ],
          _ => ChoiceRow.valuesOf(field),
        };
    final List<Object?> chosen = switch (context.value(path) ??
        context.defaultAt(path)) {
      final List<Object?> list => list,
      _ => const <Object?>[],
    };
    return StyledBox(
      semantics: BoxSemantics(role: BoxRole.group, label: edit.label),
      styles: const <BoxStyle>[
        BoxStyle(
          display: BoxDisplay.flex,
          wrap: true,
          columnGap: Length.px(4),
          rowGap: Length.px(4),
        ),
      ],
      children: <Widget>[
        for (final Choice choice in choices)
          Button(
            label: options == null ? choice.$2.english : choice.$2.text,
            variant: ButtonVariant.outline,
            size: ButtonSize.sm,
            pressed: chosen.contains(choice.$1),
            disabled: edit.locked,
            onPressed: () => edit.refuse(
              edit.write(<Object?>[
                // In the order of the choices, so that the file does not
                // depend on the order of the presses.
                for (final Choice other in choices)
                  if (chosen.contains(other.$1) != identical(other, choice))
                    other.$1,
                for (final Object? unknown in chosen)
                  if (!choices.any((Choice other) => other.$1 == unknown))
                    unknown,
              ]),
            ),
          ),
      ],
    );
  }, hasControlId: false);
}
