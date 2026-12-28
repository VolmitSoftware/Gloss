import 'package:arcane_ui/arcane_ui.dart';

import '../l10n/hui_localizations.dart';
import '../property/add_button.dart';
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/rows/plain_rows.dart';
import '../property/rows/property_row.dart';
import '../property/specs.dart';
import 'dialog_rows.dart';
import 'entry_list.dart';
import 'inner_rows.dart';
import 'kept_values.dart';
import 'type_select.dart';

const JsonPath _type = JsonPath('type');
const JsonPath _initial = JsonPath('initial');
const JsonPath _options = JsonPath('options');

/// A control of the game that a dialog can ask with.
enum DialogInput {
  text('text', Words('Text')),
  yesNo('boolean', Words('Checkbox')),
  option('single_option', Words('Options')),
  range('number_range', Words('Slider'));

  const DialogInput(this.type, this.label);

  final String type;
  final Words label;

  /// The control of [input], which is a text while the file does not say it.
  static DialogInput? of(PropertyContext input) {
    final Object type = input.value(_type) ?? text.type;
    return values.where((DialogInput one) => one.type == type).firstOrNull;
  }

  List<RowSpec> get _rows => switch (this) {
    text => const <RowSpec>[
      _labelVisible,
      TextRow(_initial, Words('Initial value')),
      NumberRow(
        JsonPath('maxLength'),
        Words('Text length'),
        rule: NumberRule(min: 1, max: 4096, whole: true),
        fallback: 32,
      ),
      NumberRow(
        JsonPath('maxLines'),
        Words('Line limit'),
        rule: NumberRule(min: 1, max: 4096, whole: true, optional: true),
      ),
      NumberRow(
        JsonPath('height'),
        Words('Text height'),
        rule: NumberRule(min: 1, max: 512, whole: true, optional: true),
      ),
    ],
    yesNo => const <RowSpec>[SwitchRow(_initial, Words('Initial value'))],
    option => const <RowSpec>[_labelVisible, _OptionsRow(), _ChosenRow()],
    range => const <RowSpec>[
      NumberRow(JsonPath('start'), Words('Start')),
      NumberRow(JsonPath('end'), Words('End')),
      NumberRow(
        JsonPath('step'),
        Words('Step'),
        rule: NumberRule(min: .001, optional: true),
      ),
      NumberRow(
        _initial,
        Words('Initial value'),
        rule: NumberRule(optional: true),
      ),
      TextRow(
        JsonPath('labelFormat'),
        Words('Label translation'),
        code: true,
        advanced: true,
      ),
    ],
  };

  /// What only this control has when it is new.
  Map<String, Object?> get _fresh => switch (this) {
    text => <String, Object?>{'maxLength': 32},
    yesNo => <String, Object?>{},
    option => <String, Object?>{
      'options': <Object?>[
        <String, Object?>{'id': 'option', 'label': 'Option'},
      ],
    },
    range => <String, Object?>{'start': 0, 'end': 10, 'step': 1},
  };
}

const RowSpec _labelVisible = SwitchRow(
  JsonPath('labelVisible'),
  Words('Show label'),
  fallback: true,
);

/// The settings of one input: what all have, then those of its control.
class DialogInputBody extends StatelessWidget {
  const DialogInputBody(this.input, {required this.owner, super.key});

  final PropertyContext input;
  final RowSpec owner;

  @override
  Widget build(BuildContext context) {
    final List<RowSpec> rows = <RowSpec>[
      const TextRow(JsonPath('key'), Words('Key'), code: true),
      const _InputTypeRow(),
      const TextRow(JsonPath('label'), Words('Label'), preview: true),
      const NumberRow(
        JsonPath('width'),
        Words('Width'),
        rule: dialogWidth,
        fallback: 200,
      ),
      ...?DialogInput.of(input)?._rows,
    ];
    return InnerRows(
      input,
      <RowSpec>[
        ...rows,
        ...otherKeys(input, <String>{
          for (final RowSpec row in rows) row.path.text,
        }),
      ],
      owner: owner,
      depth: 2,
    );
  }
}

/// Which control asks. The settings of the old one come back with it.
final class _InputTypeRow extends RowSpec {
  const _InputTypeRow() : super(_type, const Words('Input type'));

  static const Set<String> _shared = <String>{
    'key',
    'label',
    'width',
    'labelVisible',
  };

  @override
  List<JsonPath> get paths => const <JsonPath>[];

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => TypeSelect<DialogInput>(
      id: edit.id,
      label: edit.label,
      value: DialogInput.of(context),
      unknown: '${context.value(_type)}',
      locked: edit.locked,
      options: <(DialogInput, Words)>[
        for (final DialogInput one in DialogInput.values) (one, one.label),
      ],
      onChosen: (DialogInput next) {
        final Map<String, Object?> old =
            context.value(JsonPath.document)! as Map<String, Object?>;
        KeptValues.keep(context, '${old['type'] ?? 'text'}', old);
        final Object? kept = KeptValues.of(context, next.type);
        edit.refuse(
          edit.write(<String, Object?>{
            ...kept is Map<String, Object?> ? kept : next._fresh,
            for (final String key in _shared)
              if (old.containsKey(key)) key: old[key],
            'type': next.type,
          }, at: JsonPath.document),
        );
      },
    ),
  );
}

/// What somebody can choose from.
final class _OptionsRow extends RowSpec {
  const _OptionsRow() : super(_options, const Words('Options'));

  static const JsonPath _id = JsonPath('id');
  static const JsonPath _label = JsonPath('label');
  static const List<RowSpec> _rows = <RowSpec>[
    TextRow.id(limit: 256),
    TextRow(_label, Words('Label'), preview: true),
  ];

  @override
  Widget build(PropertyContext context) => WholeRow(
    context,
    this,
    EntryList(
      part: context,
      path: path,
      label: labelOf(context, this),
      entry: 'option',
      empty: huiText('Nothing here yet'),
      least: 1,
      limit: 64,
      firstField: (PropertyContext option) => rowId(option, _id),
      look: (PropertyContext option, int index) =>
          EntryLook(option.text(_id), summary: option.text(_label)),
      body: (PropertyContext option, int index, EntryTools tools) =>
          InnerRows(option, _rows, owner: this, depth: 3),
      unique: (Object? copy, List<Object?> all) => <String, Object?>{
        ...copy! as Map<String, Object?>,
        'id': freeOption(all, '${(copy as Map<String, Object?>)['id']}'),
      },
      add: (void Function(Object? value) add) => AddButton(
        huiText('Add option'),
        () => add(<String, Object?>{
          'id': freeOption(switch (context.value(path)) {
            final List<Object?> options => options,
            _ => const <Object?>[],
          }, 'option'),
          'label': 'Option',
        }),
      ),
    ),
  );
}

/// The option that is chosen at first.
final class _ChosenRow extends RowSpec {
  const _ChosenRow() : super(_initial, const Words('Initial value'));

  @override
  Widget build(PropertyContext context) => PropertyRow(context, this, (
    RowEdit edit,
  ) {
    final Object? value = context.value(path);
    final List<String> ids = <String>[
      if (context.value(_options) case final List<Object?> options)
        for (final Object? option in options)
          if (option case {'id': final String id}) id,
    ];
    return ArcaneSelect(
      id: edit.id,
      ariaLabel: edit.label,
      disabled: edit.locked,
      value: value == null ? '' : '$value',
      options: <ArcaneSelectOption>[
        ArcaneSelectOption(label: huiText('None'), value: ''),
        for (final String id in ids) ArcaneSelectOption(label: id, value: id),
        if (value != null && !ids.contains(value))
          ArcaneSelectOption(
            label: huiText('{current} (unknown)', <String, Object?>{
              'current': '$value',
            }),
            value: '$value',
          ),
      ],
      onChanged: (String next) =>
          edit.refuse(next.isEmpty ? edit.clear() : edit.write(next)),
    );
  });
}
