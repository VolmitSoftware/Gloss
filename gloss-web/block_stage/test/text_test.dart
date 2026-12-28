import 'dart:convert';
import 'dart:io';

import 'package:block_stage/block_stage.dart';
import 'package:test/test.dart';

GameFont clientFont() => GameFont.fromJson(
  jsonDecode(File('test/data/font.json').readAsStringSync())
      as Map<String, Object?>,
);

TextLayout lay(
  List<TextRun> runs, {
  double lineWidth = 200,
  TextAlign align = TextAlign.center,
}) => TextLayout.of(
  <List<TextRun>>[runs],
  clientFont(),
  lineWidth: lineWidth,
  align: align,
);

void main() {
  final GameFont font = clientFont();

  test('letters advance as in the client', () {
    // From Font.width of the 26.4 client.
    const Map<String, double> advances = <String, double>{
      'A': 6,
      'i': 2,
      'l': 3,
      't': 4,
      'I': 4,
      'f': 5,
      'k': 5,
      '.': 2,
      '!': 2,
      ' ': 4,
      '@': 7,
      '~': 7,
      '"': 4,
      '1': 6,
      '*': 4,
    };
    advances.forEach((String char, double advance) {
      expect(font.of(char.runes.first).advance, advance, reason: char);
    });
  });

  test('accented letters stand higher', () {
    final Glyph letter = font.of('É'.runes.first);
    expect(letter.ascent, 10);
    expect(letter.height, 12);
  });

  test('a line is as wide as its letters', () {
    expect(lay(<TextRun>[const TextRun('Hello')]).width, 6 + 6 + 3 + 3 + 6);
    expect(
      lay(<TextRun>[const TextRun('Hello', bold: true)]).width,
      6 + 6 + 3 + 3 + 6 + 5,
    );
  });

  test('long text breaks at the last space that fits', () {
    final TextLayout layout = lay(<TextRun>[
      const TextRun('one two '),
      const TextRun('three', bold: true),
    ], lineWidth: 44);
    expect(layout.rows.map((TextRow row) => row.text), <String>[
      'one two',
      'three',
    ]);
  });

  test('a word longer than the line breaks inside', () {
    final TextLayout layout = lay(<TextRun>[
      const TextRun('AAAAAAAA'),
    ], lineWidth: 20);
    expect(layout.rows.map((TextRow row) => row.text), <String>[
      'AAA',
      'AAA',
      'AA',
    ]);
  });

  test('a new line starts a row and an empty one keeps its height', () {
    final TextLayout layout = lay(<TextRun>[const TextRun('a\n\nb')]);
    expect(layout.rows, hasLength(3));
    expect(layout.height, 29);
  });

  test('rows align to either side', () {
    const List<TextRun> runs = <TextRun>[TextRun('wide row\ni')];
    expect(lay(runs, align: TextAlign.left).rows[1].start, 0);
    final TextLayout right = lay(runs, align: TextAlign.right);
    expect(right.rows[1].start, right.width - 2);
  });

  test('a place finds its row and letter', () {
    final TextLayout layout = lay(<TextRun>[
      const TextRun('Hi\nyou'),
    ], align: TextAlign.left);
    expect(layout.at(1, 3), (0, 0));
    expect(layout.at(6.5, 3), (0, 1));
    expect(layout.at(13, 14), (1, 2));
    expect(layout.at(60, 14), (1, -1));
  });

  test('scrambled letters keep the width', () {
    final Glyph letter = font.of('A'.runes.first);
    for (int roll = 0; roll < 50; roll++) {
      expect(font.scrambled(letter, roll * 7919).advance, letter.advance);
    }
  });

  test('a glyph of a pack takes the place of the letter', () {
    final GameFont own = clientFont();
    const Glyph heart = Glyph(
      texture: 'emoji',
      uv: <double>[0, 0, 1, 1],
      width: 9,
      height: 9,
      ascent: 8,
      advance: 10,
      coloured: true,
    );
    own.add(0xE001, heart);
    expect(own.of(0xE001), same(heart));
    expect(own.of(0x1F600).advance, 6);
  });
}
