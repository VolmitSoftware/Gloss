import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../l10n/hui_localizations.dart';
import '../../model/gloss_emoji.dart';
import '../../property/property_context.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import '../../stage/mc_text_view.dart';
import '../../value/catalog.dart';
import '../../value/name_field.dart' show matchCount;
import '../../value/name_source.dart';

/// A glyph, typed as itself or as `U+2764;`. The list under the field finds
/// one by the name or the trigger that it has in the catalog.
final class GlyphRow extends RowSpec {
  const GlyphRow(super.path, super.label);

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => _GlyphField(context.text(path), edit),
  );
}

class _GlyphField extends StatefulWidget {
  const _GlyphField(this.value, this.edit);

  final String value;
  final RowEdit edit;

  @override
  State<_GlyphField> createState() => _GlyphFieldState();
}

class _GlyphFieldState extends State<_GlyphField> {
  bool _focused = false;

  /// What was typed since the field got the focus. The value itself is no
  /// search: the list starts with everything.
  String _typed = '';

  static const BoxStyle _line = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(6),
    grow: 1,
    minWidth: Length.zero,
  );
  static const BoxStyle _glyph = BoxStyle(
    shrink: 0,
    minWidth: Length.px(20),
    textAlign: TextAlign.center,
    fonts: McTextView.fonts,
    fontSize: Length.rem(1),
    leading: 1.25,
  );

  List<WorkMatch<String>> _matches() {
    if (!_focused || widget.edit.locked) return const <WorkMatch<String>>[];
    final PropertyContext part = widget.edit.context;
    return <WorkMatch<String>>[
      for (final FoundName emoji in NameSource(
        part.session,
        part.workspace,
        Catalog.emoji,
      ).find(_typed))
        if (emoji.detail case final String glyph when glyph.isNotEmpty)
          WorkMatch<String>(
            glyph,
            emoji.value,
            note: emoji.note,
            detail: glyph,
          ),
    ];
  }

  void _write(String text) {
    setState(() => _typed = text);
    widget.edit.refuse(widget.edit.write(text));
  }

  /// Shipped files spell a glyph as its code points.
  void _choose(String glyph) {
    setState(() => _typed = '');
    widget.edit.refuse(widget.edit.write(spelled(glyph)));
  }

  void _focus(bool focused) => setState(() {
    _focused = focused;
    _typed = '';
  });

  @override
  Widget build(BuildContext context) {
    final String glyph = glossParseUnicodeText(widget.value).trim();
    return StyledBox(
      styles: const <BoxStyle>[_line],
      children: <Widget>[
        StyledBox(
          styles: const <BoxStyle>[_glyph],
          children: <Widget>[TextRun(glyph.isEmpty ? '\u00B7' : glyph)],
        ),
        WorkSuggest<String>(
          label: widget.edit.label,
          word: _typed,
          matches: _matches(),
          emptyLabel: widget.edit.locked ? null : huiText('Nothing matches'),
          onChosen: _choose,
          countLabel: matchCount,
          builder: (KeyHandler onKey, BoxSemantics semantics) => WorkText(
            id: widget.edit.id,
            label: widget.edit.label,
            value: widget.value,
            placeholder: 'U+2764;',
            code: true,
            readOnly: widget.edit.locked,
            semantics: semantics,
            onChanged: _write,
            onFocus: _focus,
            onKey: onKey,
          ),
        ),
      ],
    );
  }
}

/// [glyph] as `U+2764;`, with plain letters left as they are.
String spelled(String glyph) => <String>[
  for (final int rune in glyph.runes)
    rune < 0x7F
        ? String.fromCharCode(rune)
        : 'U+${rune.toRadixString(16).toUpperCase()};',
].join();
