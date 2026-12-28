import 'package:arcane_ui/arcane_ui.dart';

import '../frame/kit_words.dart';
import '../l10n/hui_localizations.dart';
import '../property/add_button.dart';
import '../property/json_path.dart';
import '../property/looks.dart' show freeName;
import '../property/property_context.dart';
import '../property/rows/plain_rows.dart';
import '../property/rows/property_row.dart';
import '../property/specs.dart';
import 'action_rows.dart';
import 'dialog_input_rows.dart';
import 'drawn_line.dart';
import 'entry_list.dart';
import 'inner_rows.dart';

/// The settings of the action that opens a dialog of the game.
List<RowSpec> dialogRows() => <RowSpec>[
  const TextRow(JsonPath('title'), Words('Title'), preview: true),
  const ChoiceRow(
    JsonPath('kind'),
    Words('Dialog kind'),
    onWrite: _writeKind,
    options: <Choice>[
      ('notice', Words('Notice')),
      ('confirmation', Words('Confirmation')),
      ('multi_action', Words('Several buttons')),
    ],
  ),
  const BodyRow(),
  const InputsRow(),
  const ButtonsRow(),
  const NumberRow(
    JsonPath('columns'),
    Words('Columns'),
    rule: NumberRule(min: 1, max: 64, whole: true),
    shownWhen: _hasSeveral,
  ),
  const TimeRow(
    JsonPath('timeoutTicks'),
    Words('Timeout'),
    rule: NumberRule(min: 1, max: 72000, whole: true),
  ),
  const SwitchRow(JsonPath('escape'), Words('Escape closes'), fallback: true),
  const ExitButtonRow(),
  const ActionRows.inside(
    JsonPath('onTimeout'),
    Words('Timeout actions'),
    advanced: true,
  ),
  const ActionRows.inside(
    JsonPath('unsupported'),
    Words('Unsupported client'),
    advanced: true,
  ),
];

const JsonPath _kind = JsonPath('kind');
const JsonPath _buttons = JsonPath('buttons');

/// The widths that the game takes for a part of a dialog.
const NumberRule dialogWidth = NumberRule(min: 1, max: 1024, whole: true);

bool _hasSeveral(PropertyContext dialog) =>
    dialog.text(_kind) == 'multi_action';

/// How many buttons a dialog has to have.
({int least, int most}) _buttonsOf(String kind) => switch (kind) {
  'confirmation' => (least: 2, most: 2),
  'multi_action' => (least: 1, most: 64),
  _ => (least: 1, most: 1),
};

/// A kind that needs more buttons gets them with the same step.
String? _writeKind(PropertyContext dialog, Object? value) {
  final Object? now = dialog.value(_buttons);
  final List<Object?> buttons = now is List<Object?> ? now : <Object?>[];
  final int missing = _buttonsOf('$value').least - buttons.length;
  return dialog.document.writeAll(<JsonPath, Object?>{
    dialog.root.join(_kind): value,
    if (missing > 0)
      dialog.root.join(_buttons): <Object?>[
        ...buttons,
        for (int index = 0; index < missing; index++)
          _newButton(buttons.length + index == 0 ? 'Continue' : 'Cancel'),
      ],
  }, step: 'change type');
}

Map<String, Object?> _newButton(String label) => <String, Object?>{
  'label': label,
  'actions': <Object?>[],
};

/// The texts of a dialog, one under the other.
final class BodyRow extends RowSpec {
  const BodyRow() : super(const JsonPath('body'), const Words('Body'));

  static const List<RowSpec> _rows = <RowSpec>[
    TextAreaRow(JsonPath('text'), Words('Text'), preview: true),
    NumberRow(
      JsonPath('width'),
      Words('Width'),
      rule: dialogWidth,
      fallback: 200,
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
      entry: 'body text',
      empty: huiText('Nothing here yet'),
      limit: 64,
      firstField: (PropertyContext text) => rowId(text, const JsonPath('text')),
      look: (PropertyContext text, int index) {
        final String own = text.text(const JsonPath('text'));
        final String plain = plainText(text, own).trim();
        return EntryLook(
          plain.isEmpty ? huiText('Text') : plain,
          drawn: plain.isEmpty ? null : DrawnLine(own, context: text),
          muted: plain.isEmpty,
        );
      },
      body: (PropertyContext text, int index, EntryTools tools) =>
          InnerRows(text, _rows, owner: this, depth: 2),
      add: (void Function(Object? value) add) => AddButton(
        huiText('Add text'),
        () => add(<String, Object?>{'text': '', 'width': 200}),
      ),
    ),
  );
}

const List<RowSpec> _buttonRows = <RowSpec>[
  TextRow(JsonPath('label'), Words('Label'), preview: true),
  TextRow(JsonPath('tooltip'), Words('Tooltip'), preview: true),
  NumberRow(
    JsonPath('width'),
    Words('Width'),
    rule: dialogWidth,
    fallback: 150,
  ),
  ActionRows.inside(JsonPath('actions'), Words('Actions')),
];

/// The buttons of a dialog. Its kind says how many there are.
final class ButtonsRow extends RowSpec {
  const ButtonsRow() : super(_buttons, const Words('Buttons'));

  @override
  Widget build(PropertyContext context) {
    final ({int least, int most}) count = _buttonsOf(context.text(_kind));
    return WholeRow(
      context,
      this,
      EntryList(
        part: context,
        path: path,
        label: labelOf(context, this),
        entry: 'dialog button',
        empty: huiText('Nothing here yet'),
        least: count.least,
        limit: count.most,
        firstField: (PropertyContext button) =>
            rowId(button, const JsonPath('label')),
        look: (PropertyContext button, int index) => EntryLook(
          plainText(button, button.text(const JsonPath('label'))),
          summary: switch (button.value(const JsonPath('actions'))) {
            final List<Object?> actions when actions.isNotEmpty => huiPlural(
              'actions.count',
              actions.length,
              oneEnglish: '{count} action',
              otherEnglish: '{count} actions',
            ),
            _ => null,
          },
        ),
        body: (PropertyContext button, int index, EntryTools tools) =>
            InnerRows(button, _buttonRows, owner: this, depth: 2),
        add: (void Function(Object? value) add) =>
            AddButton(huiText('Add button'), () => add(_newButton('Continue'))),
      ),
    );
  }
}

/// The button that leaves a dialog with several buttons.
final class ExitButtonRow extends RowSpec {
  const ExitButtonRow()
    : super(
        const JsonPath('exitButton'),
        const Words('Exit button'),
        advanced: true,
        shownWhen: _shown,
      );

  /// One that a dialog of another kind still has shows as well, so that it can
  /// go.
  static bool _shown(PropertyContext dialog) =>
      _hasSeveral(dialog) || dialog.isWritten(const JsonPath('exitButton'));

  @override
  Widget build(PropertyContext context) {
    final bool has = context.value(path) is Map<String, Object?>;
    return StyledBox(
      styles: const <BoxStyle>[
        BoxStyle(
          display: BoxDisplay.flex,
          direction: FlexDirection.column,
          minWidth: Length.zero,
        ),
      ],
      children: <Widget>[
        PropertyRow(
          context,
          this,
          (RowEdit edit) => ToggleSwitch(
            states: KitWords.onOff,
            id: edit.id,
            value: has,
            label: '',
            ariaLabel: edit.label,
            onChanged: edit.locked
                ? null
                : (bool on) => edit.refuse(
                    on ? edit.write(_newButton('Close')) : edit.clear(),
                  ),
          ),
        ),
        if (has) InnerRows(context.below(path), _buttonRows, depth: 2),
      ],
    );
  }
}

/// What a dialog asks for. The actions of its buttons read the answers as
/// `input.<key>`.
final class InputsRow extends RowSpec {
  const InputsRow() : super(const JsonPath('inputs'), const Words('Inputs'));

  @override
  Widget build(PropertyContext context) => WholeRow(
    context,
    this,
    EntryList(
      part: context,
      path: path,
      label: labelOf(context, this),
      entry: 'dialog input',
      empty: huiText('Nothing here yet'),
      limit: 64,
      firstField: (PropertyContext input) =>
          rowId(input, const JsonPath('key')),
      look: (PropertyContext input, int index) => EntryLook(
        input.text(const JsonPath('key')),
        summary: DialogInput.of(input)?.label.text,
      ),
      body: (PropertyContext input, int index, EntryTools tools) =>
          DialogInputBody(input, owner: this),
      unique: (Object? copy, List<Object?> all) => <String, Object?>{
        ...copy! as Map<String, Object?>,
        'key': _freeKey(all, '${(copy as Map<String, Object?>)['key']}'),
      },
      add: (void Function(Object? value) add) => AddButton(
        huiText('Add input'),
        () => add(<String, Object?>{
          'key': _freeKey(switch (context.value(path)) {
            final List<Object?> inputs => inputs,
            _ => const <Object?>[],
          }, 'input1'),
          'type': 'text',
          'label': 'Input',
          'maxLength': 32,
        }),
      ),
    ),
  );

  /// `input2` where `input1` is taken: a dash may not stand in a key.
  static String _freeKey(List<Object?> inputs, String wanted) {
    final Set<Object?> taken = <Object?>{
      for (final Object? input in inputs)
        if (input is Map<String, Object?>) input['key'],
    };
    final String stem = wanted.replaceFirst(RegExp(r'\d+$'), '');
    int number = 1;
    while (taken.contains('$stem$number')) {
      number++;
    }
    return taken.contains(wanted) ? '$stem$number' : wanted;
  }
}

/// An id for one more option of an input.
String freeOption(List<Object?> options, String wanted) =>
    freeName(wanted, <String>{
      for (final Object? option in options)
        if (option case {'id': final String id}) id,
    });
