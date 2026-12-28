import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../session/way_back.dart';
import 'held_texts.dart';

/// A [WorkText] for a value that may refuse a text, or that counts only once
/// it is whole.
///
/// A text that was refused stays in the field, with the reason under the row.
/// Escape puts the last value back.
class EditField extends StatefulWidget {
  const EditField({
    required this.value,
    required this.onText,
    required this.label,
    this.id,
    this.placeholder,
    this.onRefused,
    this.control,
    this.maxLines = 1,
    this.code = false,
    this.playerText = false,
    this.locked = false,
    this.whenLeft = false,
    this.back,
    this.onKey,
    super.key,
  });

  /// The stored value as text.
  final String value;

  /// Writes the text. Null when it was written, else why not.
  final String? Function(String text) onText;
  final ValueChanged<String?>? onRefused;
  final String label;
  final String? id, placeholder;

  /// For a button that puts something in at the caret.
  final CaretControl? control;

  /// The field grows with its lines up to this many.
  final int maxLines;

  /// Letters of one width, always from the left.
  final bool code;

  /// A text of the game, with codes and names in braces in it. It runs like
  /// its own first word, whatever the page does.
  final bool playerText;

  /// The value can still be selected and copied.
  final bool locked;

  /// Writes with Enter and when the field is left, and not while typing.
  final bool whenLeft;

  /// Where Enter and Escape go when somebody came here for this field alone.
  final WayBack? back;

  /// Comes before the field, such as for the keys that make a text bold.
  final KeyHandler? onKey;

  @override
  State<EditField> createState() => _EditFieldState();
}

class _EditFieldState extends State<EditField> {
  String? _draft;
  bool _refused = false, _writes = false;

  /// The browser drops the breaks of a text that stands in a one-line field.
  late bool _breaks = widget.value.contains('\n');

  @override
  void didUpdateWidget(EditField oldWidget) {
    _breaks = _breaks || widget.value.contains('\n');
    if (widget.value == oldWidget.value || _writes) return;
    // Somebody else changed it, such as Undo.
    _draft = null;
    if (!_refused) return;
    _refused = false;
    PageWindow.of(context).afterBuild(() => widget.onRefused?.call(null));
  }

  void _type(String text) {
    setState(() => _draft = text);
    if (!widget.whenLeft) _write(text);
  }

  void _write(String text) {
    _writes = true;
    final String? reason = widget.onText(text);
    PageWindow.of(context).afterBuild(() => _writes = false);
    _refused = reason != null;
    widget.onRefused?.call(reason);
  }

  /// Takes a text that waits for the end of the typing.
  void _finish() {
    final String? draft = _draft;
    if (widget.whenLeft && draft != null && draft != widget.value) {
      _write(draft);
    }
  }

  void _submit() {
    _finish();
    if (!_refused) widget.back?.go();
  }

  void _focus(bool focused) {
    if (focused) return;
    widget.back?.forget();
    _finish();
    if (!_refused && _draft != null) setState(() => _draft = null);
  }

  bool _key(KeyPress press) {
    if (widget.onKey?.call(press) ?? false) return true;
    if (press.key != BoxKey.escape) return false;
    final bool leaves = widget.back?.go() ?? false;
    if (_draft == null || _draft == widget.value) return leaves;
    setState(() {
      _draft = null;
      _refused = false;
    });
    widget.onRefused?.call(null);
    return true;
  }

  static final RegExp _marks = RegExp(
    r'\{\{.*?\}\}|\{[^{}]*\}|<[^<>]*>|%[^%\s]+%|[&§].',
  );
  static final RegExp _leftward = RegExp(
    '^[^\\p{L}]*[\u0590-\u08FF\uFB1D-\uFDFF\uFE70-\uFEFC]',
    unicode: true,
  );

  /// Codes and tokens are Latin letters, so they do not count.
  static BoxReading _readingOf(String text) =>
      _leftward.hasMatch(text.replaceAll(_marks, ''))
      ? BoxReading.rightToLeft
      : BoxReading.leftToRight;

  @override
  Widget build(BuildContext context) {
    final String text = _draft ?? widget.value;
    HeldTexts.note(context, widget.id, held: text != widget.value);
    return WorkText(
      id: widget.id,
      label: widget.label,
      value: text,
      placeholder: widget.placeholder,
      control: widget.control,
      maxLines: _breaks ? math.max(widget.maxLines, 12) : widget.maxLines,
      code: widget.code,
      reading: widget.playerText
          ? _readingOf(text.isEmpty ? widget.placeholder ?? '' : text)
          : null,
      readOnly: widget.locked,
      onChanged: _type,
      onSubmitted: (_) => _submit(),
      onFocus: _focus,
      onKey: _key,
    );
  }
}
