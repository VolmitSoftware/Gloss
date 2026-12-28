import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../commands/key_table.dart';
import '../frame/code_letters.dart';
import '../l10n/hui_localizations.dart';
import '../session/watch.dart';
import '../state/notifier.dart';

/// What the text is now, in a few words. A press goes to where it is wrong.
final class CodeState {
  const CodeState(this.text, this.tone, {this.onTap});

  final String text;
  final WorkTone tone;
  final VoidCallback? onTap;
}

/// Where the caret is, for the bar alone: the text has not changed when only
/// the caret moves.
final class CodePlace extends ChangeNotifier {
  (int line, int column) get place => _place;
  (int, int) _place = (1, 1);

  void follow(CaretText now) {
    final String before = now.text.substring(0, now.caret);
    final int start = before.lastIndexOf('\n') + 1;
    final (int, int) next = (
      '\n'.allMatches(before).length + 1,
      now.caret - start + 1,
    );
    if (next == _place) return;
    _place = next;
    notifyListeners();
  }
}

/// The line under the text: its state, and where the caret is.
class CodeBar extends StatelessWidget {
  const CodeBar({
    required this.state,
    required this.place,
    required this.lines,
    required this.goesTo,
    required this.onGo,
    required this.onBack,
    required this.onLine,
    required this.onExplain,
    required this.onFormat,
    super.key,
  });

  final CodeState? state;
  final CodePlace place;
  final int lines;

  /// Whether the field for a line shows.
  final bool goesTo;

  final ValueChanged<bool> onGo;

  /// Gives the focus back to the text.
  final VoidCallback onBack;
  final ValueChanged<int> onLine;
  final VoidCallback onExplain;

  /// Null while the text cannot be indented anew, or is so already.
  final VoidCallback? onFormat;

  static const String lineField = 'code-line';

  static const BoxStyle _state = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    minWidth: Length.zero,
    grow: 1,
  );
  static const BoxStyle _words = BoxStyle(
    minWidth: Length.zero,
    overflowX: BoxOverflow.hidden,
    whiteSpace: WhiteSpace.nowrap,
    ellipsis: true,
  );
  static const BoxStyle _press = BoxStyle(
    cursor: BoxCursor.pointer,
    decoration: TextDecoration.underline,
  );
  static const BoxStyle _field = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    width: Length.px(96),
  );

  @override
  Widget build(BuildContext context) => WorkBar.footer(
    gap: 4,
    middle: StyledBox(
      semantics: const BoxSemantics(role: BoxRole.status),
      styles: const <BoxStyle>[_state],
      children: <Widget>[
        if (state case final CodeState state)
          StyledBox.text(
            state.text,
            tag: state.onTap == null ? BoxTag.span : BoxTag.button,
            title: state.text,
            onTap: state.onTap,
            styles: <BoxStyle>[
              _words,
              if (state.onTap != null) _press,
              BoxStyle(color: WorkColors.of(context).inkOf(state.tone)),
            ],
          ),
      ],
    ),
    end: <Widget>[
      Button.ghost(
        label: huiText('Format'),
        size: ButtonSize.sm,
        disabled: onFormat == null,
        onPressed: onFormat,
      ),
      IconButton(
        icon: ArcaneIcon.info(size: IconSize.sm),
        size: ButtonSize.iconSm,
        tooltip: _tip(context, 'code-key'),
        semanticLabel: KeyTable.of('code-key').label.text,
        onPressed: onExplain,
      ),
      if (goesTo)
        StyledBox(
          styles: const <BoxStyle>[_field],
          children: <Widget>[
            _LineField(
              lines: lines,
              onLeave: () => onGo(false),
              onBack: onBack,
              onLine: onLine,
            ),
          ],
        )
      else
        Watch<(int, int)>(
          on: <Listenable>[place],
          pick: () => place.place,
          builder: (BuildContext context, (int, int) at) => StyledBox(
            title: _tip(context, 'code-line'),
            styles: <BoxStyle>[codeLetters(context)],
            children: <Widget>[
              Button.ghost(
                label: '${at.$1}:${at.$2}',
                size: ButtonSize.sm,
                semanticLabel:
                    '${KeyTable.of('code-line').label.text}, '
                    '${at.$1}:${at.$2}',
                onPressed: () => onGo(true),
              ),
            ],
          ),
        ),
    ],
  );

  /// The name of a tool with its key.
  static String _tip(BuildContext context, String id) {
    final Shortcut shortcut = KeyTable.of(id);
    return '${shortcut.label.text} (${shortcut.key.text(context)})';
  }
}

class _LineField extends StatefulWidget {
  const _LineField({
    required this.lines,
    required this.onLeave,
    required this.onBack,
    required this.onLine,
  });

  final int lines;
  final VoidCallback onLeave, onBack;
  final ValueChanged<int> onLine;

  @override
  State<_LineField> createState() => _LineFieldState();
}

class _LineFieldState extends State<_LineField> {
  String _text = '';

  void _go() {
    final int? line = int.tryParse(_text.trim());
    if (line == null) {
      widget.onBack();
    } else {
      widget.onLine(line.clamp(1, widget.lines));
    }
  }

  @override
  Widget build(BuildContext context) => WorkText(
    id: CodeBar.lineField,
    label: huiText('Go to line'),
    value: _text,
    placeholder: '1-${widget.lines}',
    code: true,
    onChanged: (String text) => setState(() => _text = text),
    onSubmitted: (_) => _go(),
    onFocus: (bool on) {
      if (!on) widget.onLeave();
    },
    onKey: (KeyPress press) {
      if (press.key != BoxKey.escape) return false;
      widget.onBack();
      return true;
    },
  );
}
