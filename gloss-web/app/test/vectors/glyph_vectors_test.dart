import 'package:gloss_editor/logic/preview_expr.dart';
import 'package:gloss_editor/logic/preview_expr_functions.dart';
import 'package:gloss_editor/logic/text/font_measure.dart';
import 'package:gloss_editor/logic/text/glyph_sheet.dart';
import 'package:gloss_editor/model/gloss_glyph.dart';
import 'package:test/test.dart';

import 'cases.dart';

GlyphSheet _sheet(VectorCase row) {
  final VectorCase sizes = objectOf(row['sizes']);
  return GlyphSheet.of(
    <String, GlossGlyphDoc>{
      for (final MapEntry<String, Object?> document in objectOf(
        row['documents'],
      ).entries)
        document.key: GlossGlyphDoc.fromJson(<String, Object?>{
          'schemaVersion': 1,
          'revision': 1,
          ...objectOf(document.value),
        }),
    },
    sizeOf: (String image) => switch (sizes[image]) {
      [final int width, final int height] => (width: width, height: height),
      _ => null,
    },
  );
}

void main() {
  final List<GlyphSheet> sheets = <GlyphSheet>[
    for (final VectorCase row in readCases('glyph-registry')) _sheet(row),
  ];

  vectors('glyph-registry', (VectorCase row) {
    final GlyphSheet sheet = _sheet(row);
    expect(sheet.namespace, row['namespace']);
    expect(sheet.font, row['font']);
    expect(sheet.emoji, row['emoji']);
    final List<VectorCase> wanted = rowsOf(row['glyphs']);
    expect(sheet.glyphs.length + sheet.overlays.length, wanted.length);
    for (final VectorCase glyph in wanted) {
      final SheetGlyph shown = (glyph['overlay']! as bool
          ? sheet.overlays
          : sheet.glyphs)[glyph['id']]!;
      expect(
        <String, Object?>{
          'image': shown.image,
          'height': shown.height,
          'ascent': shown.ascent,
          'fallback': shown.fallback,
          'widthPx': shown.advance,
          'frames': shown.letters.length,
          'codepoints': shown.letters,
          'anchor': shown.anchor,
          'namespace': shown.namespace,
          'font': shown.font,
        },
        <String, Object?>{...glyph}
          ..remove('id')
          ..remove('overlay'),
      );
    }
    final VectorCase spaces = objectOf(row['spaces']);
    expect(<String, int>{
      for (final MapEntry<int, int> space in sheet.spaces.entries)
        '${space.key}': space.value,
    }, spaces['codepoints']);
  });

  vectors('pixel-width', (VectorCase row) {
    expect(
      fontTextWidth(row['text']! as String, own: sheets.first.advances),
      row['width'],
    );
  });

  vectors('pixel-functions', (VectorCase row) {
    final GlyphFunctions functions = GlyphFunctions(
      sheet: sheets[row['spaces']! as bool ? 0 : 1],
      loaded: row['loaded'] == true,
    );
    Object? result;
    try {
      result = functions.call(
        row['name']! as String,
        row['args']! as List<Object?>,
      );
    } on PExprException {
      result = null;
    }
    expect(result, row['result']);
  });
}
