import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../dialogs/dialog_parts.dart';
import '../frame/code_letters.dart';
import '../l10n/hui_localizations.dart';
import '../services/server/pairing.dart';
import 'pair_copy.dart';

/// An address, a fingerprint or a command. It breaks anywhere, so that all of
/// it is there to compare.
class CodeText extends StatelessWidget {
  const CodeText(this.text, {super.key});

  final String text;

  static const BoxStyle _style = BoxStyle(
    wordBreaking: WordBreaking.anywhere,
    minWidth: Length.zero,
    textPicking: TextPicking.auto,
  );

  @override
  Widget build(BuildContext context) => StyledBox.text(
    text,
    reading: BoxReading.leftToRight,
    styles: <BoxStyle>[_style, codeLetters(context)],
  );
}

/// A command to run on the server, with its copy button.
class CommandLine extends StatelessWidget {
  const CommandLine(this.command, {super.key});

  final String command;

  static const BoxStyle _line = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(4),
    minWidth: Length.zero,
  );

  /// Keeps its place beside a command of several lines.
  static const BoxStyle _copy = BoxStyle(shrink: 0);

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: const <BoxStyle>[_line],
    children: <Widget>[
      CodeText(command),
      StyledBox(
        styles: const <BoxStyle>[_copy],
        children: <Widget>[CopyButton(command, name: command)],
      ),
    ],
  );
}

/// [at] as local date and time, "2026-12-27 14:20", in every language the
/// same so that a column of them lines up and sorts.
String dateText(DateTime at) {
  final DateTime local = at.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)} '
      '${two(local.hour)}:${two(local.minute)}';
}

/// Several short facts of one row, one line each.
class TextLines extends StatelessWidget {
  const TextLines(this.lines, {super.key});

  final List<String> lines;

  static const BoxStyle _box = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(2),
    minWidth: Length.zero,
  );

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: const <BoxStyle>[_box],
    children: <Widget>[for (final String line in lines) StyledBox.text(line)],
  );
}

/// A row for a value that can only be read, and copied.
WorkProperty copyRow(String label, String value, {String? tip}) => WorkProperty(
  label: label,
  tip: tip,
  control: CodeText(value),
  tools: <Widget>[CopyButton(value, name: label)],
);

/// Takes a pairing link, or only its code. A complete one is enough: nothing
/// has to be pressed.
class PairLinkField extends StatefulWidget {
  const PairLinkField({
    required this.onCode,
    required this.id,
    this.autofocus = false,
    super.key,
  });

  /// Hears the code that was in what somebody pasted.
  final void Function(String code) onCode;
  final String id;
  final bool autofocus;

  @override
  State<PairLinkField> createState() => _PairLinkFieldState();
}

class _PairLinkFieldState extends State<PairLinkField> {
  String _text = '';
  String? _problem;

  static const BoxStyle _box = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(4),
    minWidth: Length.zero,
  );

  void _take(String text) {
    String? code = extractPairingCode(text);
    try {
      decodePairingCode(code);
    } on PairingCodeError {
      code = null;
    }
    setState(() {
      _text = text;
      _problem = code == null && text.trim().isNotEmpty ? notALink.title : null;
    });
    if (code != null) widget.onCode(code);
  }

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: const <BoxStyle>[_box],
    children: <Widget>[
      WorkText(
        id: widget.id,
        value: _text,
        label: huiText('Pairing link'),
        placeholder: huiText('Pairing link'),
        autofocus: widget.autofocus,
        semantics: BoxSemantics(
          invalid: _problem != null,
          describedBy: _problem == null ? null : '${widget.id}-problem',
        ),
        onChanged: _take,
        onSubmitted: _take,
      ),
      if (_problem case final String problem)
        StyledBox(
          id: '${widget.id}-problem',
          children: <Widget>[
            QuietText(problem, tone: WorkTone.problem, status: true),
          ],
        ),
    ],
  );
}
