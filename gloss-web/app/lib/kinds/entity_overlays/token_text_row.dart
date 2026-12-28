import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../property/property_context.dart';
import '../../property/rows/edit_field.dart';
import '../../property/rows/field_box.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import '../../session/watch.dart';
import '../../state/notifier.dart';
import '../../value/insert_button.dart';
import '../../value/text_preview.dart';

/// A text with words in braces that only its place knows, such as `{health}`.
/// A menu puts them in, and the drawing under the field shows what they read
/// like.
///
/// ```dart
/// TokenTextRow(
///   JsonPath('format'),
///   Words('Text format'),
///   tokens: <String, String>{'{amount}': '7.25'},
/// )
/// ```
final class TokenTextRow extends RowSpec {
  const TokenTextRow(
    super.path,
    super.label, {
    required this.tokens,
    this.now,
    this.limit,
    super.help,
    super.advanced,
    super.shownWhen,
  });

  /// Each word with what stands for it in the drawing.
  final Map<String, String> tokens;

  /// What stands for the words that the sample of the stage decides.
  final Map<String, String> Function(PropertyContext part)? now;
  final int? limit;

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => _TokenText(this, context, edit),
  );
}

class _TokenText extends StatefulWidget {
  const _TokenText(this.spec, this.part, this.edit);

  final TokenTextRow spec;
  final PropertyContext part;
  final RowEdit edit;

  @override
  State<_TokenText> createState() => _TokenTextState();
}

class _TokenTextState extends State<_TokenText> {
  final CaretControl _control = CaretControl();

  String? _write(String text) {
    final int? limit = widget.spec.limit;
    return limit != null && text.length > limit
        ? huiText('At most {count} characters', <String, Object?>{
            'count': limit,
          })
        : widget.edit.write(text);
  }

  String _fill(String text) =>
      <String, String>{
        ...widget.spec.tokens,
        ...?widget.spec.now?.call(widget.part),
      }.entries.fold(
        text,
        (String drawn, MapEntry<String, String> token) =>
            drawn.replaceAll(token.key, token.value),
      );

  /// The menu gives the focus back when it goes, and the field takes it after
  /// that.
  void _put(String token) => PageWindow.of(context).afterBuild(() {
    final CaretText? now = _control.value;
    if (now != null) _control.edit(now.insert(token));
  });

  @override
  Widget build(BuildContext context) {
    final RowEdit edit = widget.edit;
    final String text = widget.part.text(widget.spec.path);
    final String standard = switch (widget.part.defaultAt(widget.spec.path)) {
      final String text => text,
      _ => '',
    };
    final String drawn = text.isEmpty ? standard : text;
    return FieldBox(
      EditField(
        id: edit.id,
        label: edit.label,
        value: text,
        placeholder: standard,
        playerText: true,
        locked: edit.locked,
        control: _control,
        onRefused: edit.refuse,
        onText: _write,
        onKey: edit.locked ? null : InsertButton.keys(_control),
      ),
      tools: <Widget>[
        if (!edit.locked) ...<Widget>[
          ArcaneDropdownMenu(
            trigger: IconButton(
              icon: ArcaneIcon.braces(size: IconSize.sm),
              size: ButtonSize.iconSm,
              tooltip: huiText('Insert value'),
              semanticLabel: huiText('Insert value'),
            ),
            items: <ArcaneMenuItem>[
              for (final String token in widget.spec.tokens.keys)
                MenuItemAction(label: token, onSelect: () => _put(token)),
            ],
          ),
          InsertButton(control: _control),
        ],
      ],
      under: <Widget>[
        if (drawn.isNotEmpty)
          Watch<String>(
            on: <Listenable>[widget.part.session.sample],
            pick: () => _fill(drawn),
            builder: (BuildContext context, String filled) =>
                TextPreview(filled, context: widget.part),
          ),
      ],
    );
  }
}
