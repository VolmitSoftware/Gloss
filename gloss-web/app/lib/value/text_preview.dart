import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../kinds/kinds.dart';
import '../l10n/hui_localizations.dart';
import '../logic/gloss_text.dart';
import '../logic/mc_text.dart';
import '../property/property_context.dart';
import '../session/watch.dart';
import '../stage/mc_text_view.dart';
import '../state/editor_store.dart';
import '../state/notifier.dart';

/// The text of a field as the game draws it for the sample, under the field,
/// with what the parser would like to say about it.
class TextPreview extends StatelessWidget {
  const TextPreview(
    this.text, {
    required this.context,
    this.literal = false,
    super.key,
  });

  final String text;

  /// Whether another text puts it in as the value of an expression, so that
  /// braces in it stay letters.
  final bool literal;
  final PropertyContext context;

  static const BoxStyle _surface = BoxStyle(
    minWidth: Length.zero,
    maxHeight: Length.px(160),
    padding: Insets.symmetric(
      horizontal: Length.px(10),
      vertical: Length.px(6),
    ),
    overflowY: BoxOverflow.auto,
    corners: BoxCorners.all(Length.px(4)),
    background: mcTextGround,
  );

  static const String _value = 'shown.text';

  McTextResult _read() {
    final EditorStore store = context.workspace.store;
    return parseMcText(
      glossRenderMenuText(
        literal ? '{{ $_value }}' : text,
        animations: store.workspaceAnimations,
        emoji: store.workspaceEmoji,
        expressionSamples: literal
            ? GlossTextExpressionSamples(values: <String, Object>{_value: text})
            : specOf(context.kind).textSamples(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Watch<int>(
    on: <Listenable>[this.context.session.sample],
    pick: () => this.context.session.sample.revision,
    builder: (BuildContext context, int revision) => _drawn(context, _read()),
  );

  Widget _drawn(BuildContext context, McTextResult result) {
    final WorkColors c = WorkColors.of(context);
    return StyledBox(
      styles: const <BoxStyle>[
        BoxStyle(
          display: BoxDisplay.flex,
          direction: FlexDirection.column,
          rowGap: Length.px(4),
          minWidth: Length.zero,
        ),
      ],
      children: <Widget>[
        StyledBox(
          semantics: BoxSemantics(
            role: BoxRole.img,
            label: huiText('In the game: {text}', <String, Object?>{
              'text': <String>[
                for (final List<McSpan> line in result.lines)
                  line.map((McSpan span) => span.text).join(),
              ].join('\n'),
            }),
          ),
          styles: const <BoxStyle>[_surface],
          children: <Widget>[
            McTextView.spans(result.lines, pixel: 1.75, wraps: true),
          ],
        ),
        if (result.lineCount > 1)
          StyledBox.text(
            huiText('{lines} · longest {characters}', <String, Object?>{
              'lines': huiPlural(
                'text_preview.line_count',
                result.lineCount,
                oneEnglish: '{count} line',
                otherEnglish: '{count} lines',
              ),
              'characters': huiPlural(
                'text_preview.character_count',
                result.maxLineLength,
                oneEnglish: '{count} character',
                otherEnglish: '{count} characters',
              ),
            }),
            styles: <BoxStyle>[
              BoxStyle(color: c.muted, fontSize: const Length.rem(.75)),
            ],
          ),
        for (final String warning in result.warnings)
          StyledBox.text(
            warning,
            styles: <BoxStyle>[
              BoxStyle(color: c.warning, fontSize: const Length.rem(.75)),
            ],
          ),
      ],
    );
  }
}
