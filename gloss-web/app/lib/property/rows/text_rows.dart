import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../value/insert_button.dart';
import '../../value/text_preview.dart';
import '../json_path.dart';
import '../property_context.dart';
import '../specs.dart';
import 'edit_field.dart';
import 'field_box.dart';
import 'property_row.dart';

/// One line of text.
final class TextRow extends RowSpec {
  const TextRow(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    this.preview = false,
    this.literal = false,
    this.insert = false,
    this.code = false,
    this.placeholder,
    this.limit,
  });

  /// What an entry of a list is known by.
  const TextRow.id({this.limit})
    : preview = false,
      literal = false,
      insert = false,
      code = true,
      placeholder = null,
      super(const JsonPath('id'), const Words('Id'), needed: true);

  /// Text that players see: it is drawn under the field while it holds a
  /// colour, a tag or a token, and the field offers to insert one.
  final bool preview;

  /// Whether other texts read it with an expression. Nothing in it is
  /// calculated then, and the preview shows its braces.
  final bool literal;

  /// Offers to insert something without drawing the text, for one that only
  /// the stage can draw.
  final bool insert;

  /// An id, a key or a condition.
  final bool code;
  final Words? placeholder;
  final int? limit;

  @override
  Widget build(PropertyContext context) =>
      PropertyRow(context, this, (RowEdit edit) {
        final String value = _textOf(context.value(path));
        return _TextField(
          edit: edit,
          value: value,
          placeholder: placeholder?.text ?? _standard(context, path),
          code: code,
          insert: insert || preview,
          preview: preview ? value : null,
          literal: literal,
          limit: limit,
        );
      });
}

/// Several lines of text. It grows with them.
final class TextAreaRow extends RowSpec {
  const TextAreaRow(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    this.preview = false,
    this.code = false,
  });

  final bool preview;
  final bool code;

  @override
  Widget build(PropertyContext context) =>
      PropertyRow(context, this, (RowEdit edit) {
        final String value = _textOf(context.value(path));
        return _TextField(
          edit: edit,
          value: value,
          placeholder: _standard(context, path),
          code: code,
          insert: preview,
          preview: preview ? value : null,
          maxLines: 12,
        );
      }, wide: true);
}

String _textOf(Object? value) => switch (value) {
  null => '',
  final String text => text,
  _ => '$value',
};

String? _standard(PropertyContext context, JsonPath path) =>
    switch (context.defaultAt(path)) {
      null || '' => null,
      final Object value => '$value',
    };

class _TextField extends StatefulWidget {
  const _TextField({
    required this.edit,
    required this.value,
    required this.placeholder,
    required this.code,
    required this.insert,
    required this.preview,
    this.literal = false,
    this.limit,
    this.maxLines = 1,
  });

  final RowEdit edit;
  final String value;
  final String? placeholder;
  final bool code, insert;

  /// The text that is drawn under the field.
  final String? preview;
  final bool literal;
  final int? limit;
  final int maxLines;

  @override
  State<_TextField> createState() => _TextFieldState();
}

class _TextFieldState extends State<_TextField> {
  final CaretControl _control = CaretControl();

  static final RegExp _drawn = RegExp(r'[&§<|{%]|:\w+:');
  static final RegExp _codes = RegExp(r'[&§][0-9A-Fa-fK-Ok-oRrXx]|<[^<>]*>');

  /// A text of colour codes alone draws nothing.
  static bool _shows(String text) =>
      _drawn.hasMatch(text) && text.replaceAll(_codes, '').trim().isNotEmpty;

  String? _write(String text) {
    if (widget.edit.spec.needed && text.trim().isEmpty) {
      return huiText('A name cannot be empty.');
    }
    if (widget.limit case final int limit when text.length > limit) {
      return huiText('At most {count} characters', <String, Object?>{
        'count': limit,
      });
    }
    return widget.edit.write(text);
  }

  @override
  Widget build(BuildContext context) {
    final RowEdit edit = widget.edit;
    final Widget field = EditField(
      id: edit.id,
      label: edit.label,
      value: widget.value,
      placeholder: widget.placeholder,
      code: widget.code,
      playerText: widget.insert && !widget.code,
      maxLines: widget.maxLines,
      locked: edit.locked,
      control: _control,
      onRefused: edit.refuse,
      onText: _write,
      onKey: widget.insert && !edit.locked ? InsertButton.keys(_control) : null,
    );
    final String? text = widget.preview;
    return FieldBox(
      field,
      tools: <Widget>[
        if (widget.insert && !edit.locked) InsertButton(control: _control),
      ],
      under: <Widget>[
        if (text != null && _shows(text))
          TextPreview(text, context: edit.context, literal: widget.literal),
      ],
    );
  }
}
