import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../l10n/hui_localizations.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/edit_field.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import '../../value/entry_list.dart';
import '../../value/text_preview.dart';
import '../../value/value_rows.dart';

const JsonPath _section = JsonPath('section');
const JsonPath _show = JsonPath('show');

/// What a line of a scoreboard has beside its text. A line without any of it
/// is a plain text in the file.
const List<RowSpec> scoreboardLineRows = <RowSpec>[
  _RowType(),
  TextRow(
    JsonPath('id'),
    Words('Row ID'),
    code: true,
    advanced: true,
    shownWhen: _isText,
    onWrite: _writeId,
  ),
  TextRow(
    JsonPath('value'),
    Words('Value'),
    preview: true,
    advanced: true,
    shownWhen: _isText,
    onWrite: _writeValue,
  ),
  ChoiceRow(
    JsonPath('format'),
    Words('Score format'),
    advanced: true,
    menu: true,
    none: Words('Automatic'),
    options: scoreFormats,
    shownWhen: _isText,
    onWrite: _writeFormat,
  ),
  ConditionRow(
    _show,
    // The page around the line has a show condition too.
    Words('Line visibility'),
    advanced: true,
    onWrite: _writeShow,
  ),
];

const List<Choice> scoreFormats = <Choice>[
  ('number', Words('Number')),
  ('blank', Words('Blank')),
  ('fixed', Words('Fixed')),
  ('styled', Words('Styled')),
];

/// A line that stands for the lines of a section.
EntryLook? sectionLine(PropertyContext line) => switch (line.value(_section)) {
  null => null,
  final Object section => EntryLook(
    '$section'.isEmpty ? huiText('No sections') : '$section',
    summary: huiText('Section'),
    marks: <Widget>[
      if (line.value(_show) != null)
        WorkMark(
          huiText('Show condition'),
          tone: WorkTone.neutral,
          icon: ArcaneIcon.eye,
        ),
    ],
  ),
};

bool _isText(PropertyContext line) => line.value(_section) == null;

String? _writeId(PropertyContext line, Object? value) =>
    _write(line, 'id', value);
String? _writeValue(PropertyContext line, Object? value) =>
    _write(line, 'value', value);
String? _writeFormat(PropertyContext line, Object? value) =>
    _write(line, 'format', value);
String? _writeShow(PropertyContext line, Object? value) =>
    _write(line, 'show', value == true ? null : value);

/// Writes one key of a line. A plain text becomes an object for it, and an
/// empty value takes the key out.
String? _write(PropertyContext line, String key, Object? value) =>
    line.document.write(line.root, <String, Object?>{
      ...switch (line.value(JsonPath.document)) {
        final Map<String, Object?> map => <String, Object?>{
          ...map,
        }..remove(key),
        final Object? text => <String, Object?>{'text': '${text ?? ''}'},
      },
      if (value != null && value != '') key: value,
    }, step: 'change line');

/// The sections that a line can stand for: the ones of the same look.
List<String> sectionsAround(PropertyContext line) {
  final List<Object> steps = line.root.steps;
  final int look = steps.indexOf('presentation');
  if (look < 0) return const <String>[];
  final Object? sections = line.document.read(
    JsonPath.of(steps.take(look + 1)).join(const JsonPath('layout.sections')),
  );
  return sections is Map<String, Object?>
      ? sections.keys.toList()
      : const <String>[];
}

/// Whether a line is a text or stands for a section. A section brings its own
/// texts, so the line then has nothing but its condition.
final class _RowType extends RowSpec {
  const _RowType() : super(_section, const Words('Row type'), advanced: true);

  @override
  Object? watch(PropertyContext context) =>
      (context.value(path), sectionsAround(context).join('\n'));

  @override
  Widget build(PropertyContext context) => PropertyRow(context, this, (
    RowEdit edit,
  ) {
    final Object? chosen = context.value(path);
    final List<String> sections = sectionsAround(context);
    String? write(String? section) =>
        context.document.write(context.root, <String, Object?>{
          if (section == null) 'text': '' else 'section': section,
          if (context.value(_show) case final Object show when show != true)
            'show': show,
        }, step: 'change line');
    return StyledBox(
      styles: const <BoxStyle>[_stack],
      children: <Widget>[
        WorkChoice<bool>(
          id: edit.id,
          label: edit.label,
          value: chosen != null,
          disabled: edit.locked,
          options: <WorkOption<bool>>[
            WorkOption<bool>(false, huiText('Text')),
            WorkOption<bool>(true, huiText('Section reference')),
          ],
          onChanged: (bool section) =>
              edit.refuse(write(section ? sections.firstOrNull ?? '' : null)),
        ),
        if (chosen != null)
          ArcaneSelect(
            ariaLabel: huiText('Section'),
            disabled: edit.locked,
            value: '$chosen',
            options: <ArcaneSelectOption>[
              for (final String section in sections)
                ArcaneSelectOption(label: section, value: section),
              if (!sections.contains(chosen))
                ArcaneSelectOption(
                  label: chosen == ''
                      ? huiText('No sections')
                      : huiText('{current} (unknown)', <String, Object?>{
                          'current': chosen,
                        }),
                  value: '$chosen',
                ),
            ],
            onChanged: (String section) => edit.refuse(write(section)),
          ),
      ],
    );
  });
}

const BoxStyle _stack = BoxStyle(
  display: BoxDisplay.flex,
  direction: FlexDirection.column,
  align: BoxAlign.stretch,
  rowGap: Length.px(6),
  minWidth: Length.zero,
);

/// The title of a page. Without one it has the title of its look.
final class PageTitleRow extends RowSpec {
  const PageTitleRow() : super(const JsonPath('title'), const Words('Title'));

  static String _titleOf(PropertyContext page) {
    final List<Object> steps = page.root.steps;
    final int look = steps.lastIndexOf('presentation');
    return switch (page.document.read(
      JsonPath.of(steps.take(look + 1)).key('title'),
    )) {
      final String title => title,
      _ => '',
    };
  }

  @override
  Widget build(PropertyContext context) =>
      PropertyRow(context, this, (RowEdit edit) {
        final Object? value = context.value(path);
        return StyledBox(
          styles: const <BoxStyle>[_stack],
          children: <Widget>[
            Checkbox(
              label: huiText('Same as the look'),
              value: value == null,
              onChanged: edit.locked
                  ? null
                  : (bool same) => edit.refuse(
                      same ? edit.clear() : edit.write(_titleOf(context)),
                    ),
            ),
            if (value is String) ...<Widget>[
              EditField(
                id: edit.id,
                label: edit.label,
                value: value,
                playerText: true,
                locked: edit.locked,
                onRefused: edit.refuse,
                onText: edit.write,
              ),
              if (value.isNotEmpty) TextPreview(value, context: context),
            ],
          ],
        );
      }, hasControlId: context.value(path) is String);
}
