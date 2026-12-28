import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../frame/kit_words.dart';
import '../l10n/hui_localizations.dart';
import '../l10n/words.dart';
import '../logic/gloss_text.dart' show GlossEmojiEntry;
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import 'color_field.dart';
import 'expression_field.dart' show readingOf;
import 'moving_texts.dart';
import 'name_field.dart' show matchCount;

/// Puts a colour, a style or a token into a text, at the caret of the field
/// that has the [control].
class InsertButton extends StatelessWidget {
  const InsertButton({required this.control, super.key});

  final CaretControl control;

  /// The keys for bold, italic and underlined, for the field itself.
  static KeyHandler keys(CaretControl control) => (KeyPress press) {
    final bool mod = press.apple ? press.meta : press.control;
    if (!mod || press.alt || press.shift) return false;
    for (final TextTag tag in textTags) {
      if (tag.key != null && tag.key == press.place) {
        tag.put(control);
        return true;
      }
    }
    return false;
  };

  @override
  Widget build(BuildContext context) => WorkPopover(
    label: huiText('Insert'),
    width: 300,
    closeLabel: huiText('Close'),
    trigger: IconButton(
      icon: ArcaneIcon.plus(size: IconSize.sm),
      size: ButtonSize.iconSm,
      tooltip: huiText('Insert'),
      semanticLabel: huiText('Insert'),
    ),
    builder: (VoidCallback close) => _Insert(control: control, close: close),
  );
}

/// A pair of tags, or one that stands alone.
final class TextTag {
  const TextTag(this.label, this.icon, this.open, this.close, {this.key});

  final Words label;
  final IconData icon;
  final String open;
  final String? close;

  /// The letter that does the same with Ctrl or Cmd.
  final String? key;

  /// Around what is selected, or at the caret.
  void put(CaretControl control) {
    final CaretText? now = control.value;
    if (now == null) return;
    final String? close = this.close;
    control.edit(close == null ? now.insert(open) : now.wrap(open, close));
  }
}

const List<TextTag> textTags = <TextTag>[
  TextTag(Words('Bold'), ArcaneIcon.bold, '<bold>', '</bold>', key: 'b'),
  TextTag(
    Words('Italic'),
    ArcaneIcon.italic,
    '<italic>',
    '</italic>',
    key: 'i',
  ),
  TextTag(
    Words('Underlined'),
    ArcaneIcon.underline,
    '<underlined>',
    '</underlined>',
    key: 'u',
  ),
  TextTag(
    Words('Strikethrough'),
    ArcaneIcon.strikethrough,
    '<strikethrough>',
    '</strikethrough>',
  ),
  TextTag(
    Words('Obfuscated'),
    ArcaneIcon.shuffle,
    '<obfuscated>',
    '</obfuscated>',
  ),
  TextTag(
    Words('Gradient'),
    ArcaneIcon.blend,
    '<gradient:#ffffff:#5599ff>',
    '</gradient>',
  ),
  TextTag(
    Words('Reset formatting'),
    ArcaneIcon.removeFormatting,
    '<reset>',
    null,
  ),
];

/// Everything that a text can hold beside letters.
List<WorkMatch<String>> textTokens(
  EditorSession session,
  OpenWorkspace workspace,
  String query,
) {
  final String needle = query.trim().toLowerCase();
  bool has(String text) => text.toLowerCase().contains(needle);
  return <WorkMatch<String>>[
    for (final (String key, Words note) in session.catalogs.placeholders)
      if (has(key))
        WorkMatch<String>(
          key,
          key,
          note: note.text,
          group: huiText('Placeholders'),
        ),
    for (final String id in workspace.store.workspaceAnimations.ids)
      if (has(id))
        WorkMatch<String>('|animation.$id|', id, group: huiText('Animations')),
    for (final MapEntry<String, Object> value
        in session.sample.variables.entries)
      if (has(value.key))
        WorkMatch<String>(
          '{{${value.key}}}',
          value.key,
          detail: readingOf(value.value),
          group: huiText('Values'),
        ),
    for (final GlossEmojiEntry emoji in workspace.store.workspaceEmoji.entries)
      if (emoji.enabled && (has(emoji.id) || has(emoji.trigger)))
        WorkMatch<String>(
          emoji.token,
          emoji.id,
          detail: emoji.glyph,
          group: huiText('Emoji'),
        ),
  ];
}

class _Insert extends StatefulWidget {
  const _Insert({required this.control, required this.close});

  final CaretControl control;
  final VoidCallback close;

  @override
  State<_Insert> createState() => _InsertState();
}

class _InsertState extends State<_Insert> {
  String _query = '';
  bool _searches = false;
  Color? _color;

  void _put(void Function(CaretControl control) put) {
    final PageWindow window = PageWindow.of(context);
    final CaretControl control = widget.control;
    widget.close();
    // The panel gives the focus back when it goes, and the field takes it
    // after that.
    window.afterBuild(() => put(control));
  }

  void _move(MovingText text) => _put((CaretControl control) {
    final CaretText? now = control.value;
    if (now != null) control.edit(text.into(now));
  });

  void _token(String token) => _put((CaretControl control) {
    final CaretText? now = control.value;
    if (now != null) control.edit(now.insert(token));
  });

  /// A colour counts up to the next one, so it is never put around words.
  void _paint() {
    final Color? color = _color;
    if (color == null) return;
    final String tag =
        '<${ColorField.write(color, alpha: false).toLowerCase()}>';
    _put((CaretControl control) {
      final CaretText? now = control.value;
      if (now != null) control.edit(now.replace(now.start, now.start, tag));
    });
  }

  static const BoxStyle _column = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(8),
    minWidth: Length.zero,
    padding: Insets.all(Length.px(10)),
  );
  static const BoxStyle _tools = BoxStyle(
    display: BoxDisplay.flex,
    wrap: true,
    columnGap: Length.px(2),
    rowGap: Length.px(2),
  );

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    final OpenWorkspace? workspace = session.open;
    if (workspace == null) return const SizedBox.shrink();
    return StyledBox(
      styles: const <BoxStyle>[_column],
      children: <Widget>[
        StyledBox(
          styles: const <BoxStyle>[_tools],
          semantics: BoxSemantics(
            role: BoxRole.group,
            label: huiText('Text formatting'),
          ),
          children: <Widget>[
            for (final TextTag tag in textTags)
              IconButton(
                icon: tag.icon(size: IconSize.sm),
                size: ButtonSize.iconSm,
                tooltip: tag.label.text,
                semanticLabel: tag.label.text,
                onPressed: () => _put(tag.put),
              ),
          ],
        ),
        WorkColor(
          label: huiText('Color'),
          value: _color,
          placeholder: huiText('Color'),
          words: KitWords.color,
          swatches: colorSwatches(workspace.store),
          onChanged: (Color? color) => setState(() => _color = color),
          onSettled: _paint,
        ),
        WorkSuggest<String>(
          label: huiText('Insert'),
          word: _query,
          matches: _searches
              ? textTokens(session, workspace, _query)
              : const <WorkMatch<String>>[],
          emptyLabel: huiText('Nothing matches'),
          onChosen: _token,
          countLabel: matchCount,
          builder: (KeyHandler onKey, BoxSemantics semantics) => WorkText(
            label: huiText('Search placeholders, animations and emoji'),
            placeholder: huiText('Placeholder, animation or emoji'),
            value: _query,
            semantics: semantics,
            onKey: onKey,
            onFocus: (bool focused) => setState(() => _searches = focused),
            onChanged: (String query) => setState(() => _query = query),
          ),
        ),
        MovingTexts(onChosen: _move),
      ],
    );
  }
}
