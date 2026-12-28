import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../frame/code_letters.dart';
import '../../l10n/hui_localizations.dart';
import '../../logic/json_value.dart';
import '../../session/editor_session.dart';
import '../json_path.dart';
import '../property_context.dart';
import '../specs.dart';
import 'edit_field.dart';
import 'property_row.dart';

/// Any value as JSON on one line. It is read when the field is left.
final class RawRow extends RowSpec {
  const RawRow(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
  });

  @override
  Widget build(PropertyContext context) => rawValue(context, this);
}

/// The control of a [RawRow] for [spec].
Widget rawValue(PropertyContext context, RowSpec spec) =>
    PropertyRow(context, spec, (RowEdit edit) {
      final Object? value = context.value(spec.path);
      return EditField(
        id: edit.id,
        label: edit.label,
        value: value == null && !context.isWritten(spec.path)
            ? ''
            : formatJsonValue(value),
        placeholder: switch (context.defaultAt(spec.path)) {
          null => null,
          final Object standard => jsonEncode(standard),
        },
        code: true,
        whenLeft: true,
        locked: edit.locked,
        onRefused: edit.refuse,
        onText: (String text) {
          if (text.trim().isEmpty) return edit.clear();
          final JsonParseResult result = parseJsonValue(text);
          return result.ok ? edit.write(result.value) : result.error;
        },
      );
    });

/// Something to read and to copy, such as a path or a command.
final class FactRow extends RowSpec {
  const FactRow(
    Words label,
    this.read, {
    this.copies = true,
    this.code = true,
    super.help,
    super.advanced,
    super.shownWhen,
  }) : super(JsonPath.document, label);

  final String Function(PropertyContext context) read;
  final bool copies;
  final bool code;

  @override
  List<JsonPath> get paths => const <JsonPath>[];

  @override
  Object? watch(PropertyContext context) => read(context);

  @override
  Widget build(PropertyContext context) => _Fact(this, context);
}

class _Fact extends StatelessWidget {
  const _Fact(this.row, this.context);

  final FactRow row;
  final PropertyContext context;

  @override
  Widget build(BuildContext context) {
    final String text = row.read(this.context);
    return WorkProperty(
      label: row.label!.text,
      control: StyledBox(
        styles: const <BoxStyle>[
          BoxStyle(
            display: BoxDisplay.flex,
            align: BoxAlign.center,
            columnGap: Length.px(6),
            minWidth: Length.zero,
          ),
        ],
        children: <Widget>[
          StyledBox.text(
            text,
            styles: <BoxStyle>[
              const BoxStyle(
                minWidth: Length.zero,
                wordBreaking: WordBreaking.anywhere,
              ),
              if (row.code) codeLetters(context),
            ],
          ),
          if (row.copies && text.isNotEmpty)
            IconButton(
              icon: ArcaneIcon.copy(size: IconSize.sm),
              size: ButtonSize.iconSm,
              tooltip: huiText('Copy {name}', <String, Object?>{
                'name': row.label!.text,
              }),
              onPressed: () => this.context.session.copy(text),
            ),
        ],
      ),
    );
  }
}
