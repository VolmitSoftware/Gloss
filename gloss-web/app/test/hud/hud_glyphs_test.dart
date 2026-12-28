/// The pictures of a resource pack stand in the texts of the screen as the
/// client sets them.
library;

import 'dart:convert';

import 'package:gloss_editor/logic/gloss_text.dart';
import 'package:gloss_editor/logic/mc_text.dart';
import 'package:gloss_editor/logic/preview_expr_functions.dart';
import 'package:gloss_editor/logic/text/glyph_sheet.dart';
import 'package:gloss_editor/model/gloss_glyph.dart';
import 'package:gloss_editor/stage/hud/hud_font.dart';
import 'package:gloss_editor/stage/hud/hud_glyphs.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart';
import 'package:gloss_editor/stage/hud/hud_painter.dart';
import 'package:gloss_editor/stage/hud/hud_pack.dart';
import 'package:gloss_editor/stage/hud/hud_text.dart';
import 'package:image/image.dart' as img;
import 'package:test/test.dart';

import '../support/memory_host.dart';
import '../support/recording_brush.dart';
import 'hud_marks.dart';

/// [frames] cells of 8 by 8 side by side. The ink of each ends after 5.
String _picture(int frames) {
  final img.Image image = img.Image(
    width: 8 * frames,
    height: 8,
    numChannels: 4,
  );
  for (int frame = 0; frame < frames; frame++) {
    img.fillRect(
      image,
      x1: frame * 8,
      y1: 0,
      x2: frame * 8 + 4,
      y2: 7,
      color: img.ColorRgba8(200, 100, 50, 255),
    );
  }
  return 'data:image/png;base64,${base64Encode(img.encodePng(image))}';
}

final Map<String, String> _images = <String, String>{
  'coin.png': _picture(1),
  'meter.png': _picture(4),
};

GlyphSheet _sheet() => GlyphSheet.of(<String, GlossGlyphDoc>{
  'hud': GlossGlyphDoc(
    namespace: 'garden',
    font: 'hud',
    glyphs: <GlossGlyph>[
      GlossGlyph(id: 'coin', image: 'coin.png', fallback: r'$', emoji: 'pay'),
      GlossGlyph(id: 'meter', image: 'meter.png', frames: 4, fallback: '|'),
      GlossGlyph(id: 'tall', image: 'coin.png', height: 16, ascent: 12),
    ],
    space: GlossGlyphSpace(range: <int>[-4, 4]),
  ),
}, sizeOf: (String image) => (width: image == 'meter.png' ? 32 : 8, height: 8));

final class _Emoji implements GlossEmojiResolver {
  const _Emoji();

  @override
  List<GlossEmojiEntry> get entries => const <GlossEmojiEntry>[
    GlossEmojiEntry(id: 'pay', trigger: '', glyph: '€', enabled: true),
  ];
}

GlossTextExpressionSamples _reader({required bool loaded}) =>
    GlossTextExpressionSamples(
      glyphs: GlyphFunctions(sheet: _sheet(), loaded: loaded),
    );

HudLine _line(String raw, {bool loaded = true}) => HudLine.of(
  renderGlossLine(
    raw,
    richText: true,
    emoji: const _Emoji(),
    expressionSamples: _reader(loaded: loaded),
  ),
);

void main() {
  final HudFont font = clientFont();
  setUp(() => font.glyphs = HudGlyphs(_sheet(), (String at) => _images[at]));

  test('a font tag holds for the letters in it', () {
    final McTextResult text = parseMcText(
      '<red>a<font:garden:hud>b</font>c<font:alt>d',
    );
    expect(text.warnings, isEmpty);
    expect(
      <(String, String?, int)>[
        for (final McSpan span in text.lines.single)
          (span.text, span.font, span.color),
      ],
      <(String, String?, int)>[
        ('a', null, 0xFF5555),
        ('b', 'garden:hud', 0xFF5555),
        ('c', null, 0xFF5555),
        ('d', 'minecraft:alt', 0xFF5555),
      ],
    );
  });

  test('a glyph is as wide as its ink, not as its cell', () {
    // int(0.5 + 5) + 1, and int(0.5 + 10) + 1 at twice the size.
    expect(font.width(_line("{{ glyph('coin') }}")), 6);
    expect(font.width(_line("{{ glyph('tall') }}")), 11);
    expect(font.width(_line("a{{ shift(3) }}b{{ shift(-2) }}")), 13);
  });

  test('without the pack its text stands there', () {
    expect(_line("{{ glyph('coin') }} 5", loaded: false).plain, r'$ 5');
    expect(_line("{{ meter('meter', 1, 2) }}", loaded: false).plain, '||');
    expect(_line('{{ shift(4) }}5', loaded: false).plain, '5');
  });

  test('a letter that the pack lacks is a frame', () {
    const HudRun run = HudRun('\uE7FF', font: 'garden:hud');
    expect(font.widthOfRun(run), 6);
    expect(font.inRun(0xE7FF, run).ink, hasLength(4));
  });

  test('a glyph takes the place of an emoji for those with the pack', () {
    expect(_line(':pay:', loaded: false).plain, '€');
    expect(_line(':pay:').runs.single.font, 'garden:hud');
    final List<McSpan> typed = glossTypedSpans(
      '&cgive :pay:!',
      const _Emoji(),
      glyphs: GlyphFunctions(sheet: _sheet(), loaded: true),
    );
    expect(
      <(String, String?)>[
        for (final McSpan span in typed) (span.text, span.font),
      ],
      <(String, String?)>[
        ('&cgive ', null),
        (
          String.fromCharCode(_sheet().glyphs['coin']!.letters.single),
          'garden:hud',
        ),
        ('!', null),
      ],
    );
  });

  group('painted', () {
    RecordingBrush paint(HudLine line, {bool shadow = false}) {
      final MemoryHost host = MemoryHost();
      final MemoryPictures pictures = host.pictures;
      for (final String address in _images.values) {
        pictures.arrive(address, 8, 8);
      }
      final RecordingBrush brush = RecordingBrush();
      HudPainter(HudPack.of(host)).paintMarks(
        brush,
        <HudMark>[HudWords(line, 10, 20, shadow: shadow)],
        font,
        2,
      );
      return brush;
    }

    test('in its own colours, from its cell', () {
      expect(
        paint(_line("{{ meter('meter', 1, 4) }}")).of('image').first,
        allOf(startsWith('image 10 20 8 8'), contains('24 0 8 8')),
      );
    });

    test('at its height over the line', () {
      expect(
        paint(_line("{{ glyph('tall') }}")).of('image').single,
        startsWith('image 10 15 16 16'),
      );
    });

    test('with a shadow, as letters have one', () {
      expect(
        paint(_line("{{ glyph('coin') }}"), shadow: true).of('image'),
        <Matcher>[startsWith('image 11 21 8 8'), startsWith('image 10 20 8 8')],
      );
    });
  });
}
