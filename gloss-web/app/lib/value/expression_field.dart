import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../l10n/hui_localizations.dart';
import '../logic/preview_expr.dart';
import '../model/preview_doc.dart' show previewShowExpression;
import '../property/property_context.dart';
import '../property/rows/held_texts.dart';
import 'expression_words.dart';
import 'name_field.dart' show matchCount;

/// A field for a condition or a calculation. It lists the names that fit at
/// the caret. The text is written with Enter and when the field is left, since
/// the first half of one is often another one. A text that cannot be read
/// stays in the field and is marked where it stops making sense; the document
/// keeps the value it had.
class ExpressionField extends StatefulWidget {
  const ExpressionField({
    required this.context,
    required this.value,
    required this.onText,
    required this.label,
    this.scope = const <String>[],
    this.check,
    this.id,
    this.placeholder,
    this.locked = false,
    this.onRefused,
    super.key,
  });

  /// Where the expression stands, for the names it may use.
  final PropertyContext context;
  final String value;

  /// Writes the text. Null when it was written, else why not.
  final String? Function(String text) onText;
  final String label;
  final List<String> scope;

  /// Throws a [PExprException] for an expression that is well written and
  /// still cannot stand here.
  final void Function(PExpr expression)? check;
  final String? id, placeholder;
  final bool locked;
  final ValueChanged<String?>? onRefused;

  @override
  State<ExpressionField> createState() => _ExpressionFieldState();
}

class _ExpressionFieldState extends State<ExpressionField> {
  final CaretControl _control = CaretControl();
  String? _draft;
  PExprException? _fault;
  bool _refused = false, _writes = false, _focused = false, _asked = false;
  int _caret = 0;
  List<ExpressionWord>? _words;

  @override
  void didUpdateWidget(ExpressionField oldWidget) {
    if (widget.value == oldWidget.value || _writes) return;
    // Somebody else changed it, such as Undo.
    _draft = null;
    _fault = null;
    _words = null;
    if (!_refused) return;
    _refused = false;
    PageWindow.of(context).afterBuild(() => widget.onRefused?.call(null));
  }

  /// What is wrong with [text], or null.
  PExprException? _read(String text) {
    final Object? source = previewShowExpression(text);
    if (source is! String || source.isEmpty) return null;
    try {
      final PExpr expression = parsePreviewExpr(source);
      widget.check?.call(expression);
      return null;
    } on PExprException catch (error) {
      return error;
    }
  }

  void _type(String text) {
    final PExprException? fault = _read(text);
    _refused = fault != null;
    setState(() {
      // The field tells the new place of the caret within its own build, where
      // it would come too late for the list.
      _caret = _control.value?.caret ?? text.length;
      _draft = text;
      _fault = fault;
    });
    widget.onRefused?.call(fault == null ? null : expressionFault(fault));
  }

  /// Writes a text that can be read.
  void _finish() {
    final String? draft = _draft;
    if (draft == null || _fault != null || draft == widget.value) return;
    _writes = true;
    final String? reason = widget.onText(draft);
    PageWindow.of(context).afterBuild(() => _writes = false);
    _refused = reason != null;
    widget.onRefused?.call(reason);
  }

  void _focus(bool focused) {
    if (focused == _focused) return;
    if (!focused) _finish();
    if (!mounted) return;
    setState(() {
      _focused = focused;
      _asked = false;
      _words = null;
      if (!focused && !_refused) _draft = null;
    });
  }

  bool _key(KeyPress press) {
    if (press.key != BoxKey.escape || _draft == null) return false;
    if (_draft == widget.value && !_refused) return false;
    setState(() {
      _draft = null;
      _fault = null;
      _refused = false;
    });
    widget.onRefused?.call(null);
    return true;
  }

  List<WorkMatch<ExpressionWord>> _matches(String text, TypedWord? word) {
    if (!_focused || widget.locked || word == null) {
      return const <WorkMatch<ExpressionWord>>[];
    }
    if (word.text.isEmpty && text.trim().isNotEmpty && !_asked) {
      return const <WorkMatch<ExpressionWord>>[];
    }
    final PropertyContext part = widget.context;
    final List<ExpressionWord> words = word.quoted
        ? placeholderWords(part.session.catalogs)
        : _words ??= expressionWords(part, widget.scope);
    final PExprScope scope = sampleScope(part);
    return <WorkMatch<ExpressionWord>>[
      for (final ExpressionWord found in matchingWords(
        words,
        word.text,
      ).take(WorkSuggest.most))
        WorkMatch<ExpressionWord>(
          found,
          found.name,
          note: found.note,
          detail: found.call || word.quoted
              ? null
              : readingOf(_valueOf(scope, found.name)),
        ),
    ];
  }

  static Object? _valueOf(PExprScope scope, String name) {
    try {
      return scope.variable(name);
    } on PExprException {
      return null;
    }
  }

  void _take(ExpressionWord word) {
    final CaretText? now = _control.value;
    if (now == null) return;
    final TypedWord? typed = wordAt(now.text, now.caret);
    if (typed == null) return;
    String insert = word.insert ?? word.name;
    // The brackets of a call that is there already stay.
    if (word.call &&
        typed.end < now.text.length &&
        now.text[typed.end] == '(') {
      insert = word.name;
    }
    final int mark = insert.indexOf('|');
    final String text = insert.replaceFirst('|', '');
    final CaretText next = now.replace(typed.start, typed.end, text);
    _asked = false;
    _control.edit(
      mark < 0 ? next : CaretText(next.text, caret: typed.start + mark),
    );
  }

  List<CaretMark> _marks(String text) {
    final PExprException? fault = _draft == null ? null : _fault;
    if (fault == null || fault.position == previewNoPosition) {
      return const <CaretMark>[];
    }
    final Object? source = previewShowExpression(text);
    final int before = source is String ? text.indexOf(source) : 0;
    final int at = (before + fault.position).clamp(0, text.length);
    return <CaretMark>[
      CaretMark(
        at < text.length ? at : (at - 1).clamp(0, text.length),
        at < text.length ? at + 1 : text.length,
        fault.message,
        tone: WorkColors.of(context).problem,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final String text = _draft ?? widget.value;
    HeldTexts.note(context, widget.id, held: text != widget.value);
    final TypedWord? word = wordAt(text, _caret);
    final List<WorkMatch<ExpressionWord>> matches = _matches(text, word);
    return WorkSuggest<ExpressionWord>(
      label: widget.label,
      word: word?.text ?? '',
      matches: matches,
      emptyLabel: widget.locked ? null : huiText('Nothing matches'),
      onAsked: () => setState(() => _asked = true),
      onChosen: _take,
      at: () => _control.area,
      countLabel: matchCount,
      // A name that is whole stays as it is on Enter.
      takesFirst:
          !(_words?.any((ExpressionWord known) {
                return known.name == word?.text;
              }) ??
              false),
      builder: (KeyHandler onKey, BoxSemantics semantics) => WorkText(
        id: widget.id,
        label: widget.label,
        value: text,
        control: _control,
        placeholder: widget.placeholder,
        code: true,
        readOnly: widget.locked,
        semantics: semantics,
        marks: _marks(text),
        onChanged: _type,
        onSubmitted: (_) => _finish(),
        onFocus: _focus,
        onCaret: (CaretText now, BoxArea? _) {
          if (now.caret == _caret) return;
          setState(() => _caret = now.caret);
        },
        onKey: (KeyPress press) => onKey(press) || _key(press),
      ),
    );
  }
}

/// Why an expression was refused, with the place where it went wrong.
String expressionFault(PExprException fault) =>
    fault.position == previewNoPosition
    ? fault.message
    : huiText('{message} at position {position}', <String, Object?>{
        'message': fault.message,
        'position': fault.position,
      });

/// A value of the sample as somebody reads it.
String? readingOf(Object? value) => switch (value) {
  null => null,
  final bool on => on ? 'true' : 'false',
  final num number => previewStringify(number.toDouble()),
  final List<Object?> list => previewStringify(list),
  final Object other => '$other',
};
