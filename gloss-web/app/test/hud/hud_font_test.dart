/// The letters of the player's screen have the widths of the client.
library;

import 'dart:io';

import 'package:gloss_editor/stage/hud/hud_font.dart';
import 'package:gloss_editor/stage/hud/hud_text.dart';
import 'package:test/test.dart';

import 'hud_marks.dart';

void main() {
  final HudFont font = clientFont();

  test('letters have the widths of the client', () {
    // default.json: a space is 4, an i 2, a l 3, a t 4, a k 5, an @ 7.
    for (final (String letter, double advance) in const <(String, double)>[
      (' ', 4),
      ('i', 2),
      ('l', 3),
      ('t', 4),
      ('k', 5),
      ('A', 6),
      ('@', 7),
      ('é', 6),
      ('Ж', 8),
    ]) {
      expect(font.of(letter.runes.first).advance, advance, reason: letter);
    }
    expect(font.widthOf('Mining Kit'), 44);
    expect(font.width(const HudLine(<HudRun>[HudRun('AA', bold: true)])), 14);
  });

  test('a letter is drawn from few rectangles', () {
    // An upright stroke of 7 with a bar of 4 under it.
    expect(font.of('L'.runes.first).ink, <HudInk>[
      (x: 0, y: 0, width: 1, height: 6),
      (x: 0, y: 6, width: 5, height: 1),
    ]);
    expect(font.of(' '.runes.first).ink, isEmpty);
  });

  test('symbols come from Unifont at half the size', () {
    final HudFont fresh = clientFont(symbols: false);
    int asked = 0;
    fresh.onMissing = () => asked++;
    expect(fresh.of(0x272A).letter, '✪');
    expect(asked, 1);
    fresh.addSymbols(
      File('$screenPack/symbols.json').readAsBytesSync(),
      File('$screenPack/symbols.png').readAsBytesSync(),
    );
    final HudGlyph star = fresh.of(0x272A);
    expect(star.letter, isNull);
    expect(star.offset, .5);
    expect(star.advance, inInclusiveRange(5, 9));
    expect(star.ink, isNotEmpty);
    expect(fresh.of('A'.runes.first).offset, 1);
  });

  test('obfuscated letters keep their width', () {
    final HudGlyph i = font.of('i'.runes.first);
    for (int roll = 0; roll < 50; roll++) {
      expect(font.scrambled(i, roll).advance, i.advance);
    }
  });

  group('a long line', () {
    List<String> wrapped(String text, int width) => <String>[
      for (final HudLine line in font.wrap(HudLine.plain(text), width))
        line.plain,
    ];

    test('breaks at its last space', () {
      expect(wrapped('one two three', 40), <String>['one two', 'three']);
    });

    test('breaks inside of a word that has no space', () {
      expect(wrapped('AAAAAAAA', 24), <String>['AAAA', 'AAAA']);
    });

    test('keeps its colours, and lines that were written', () {
      final List<HudLine> lines = font.wrap(
        const HudLine(<HudRun>[
          HudRun('red ', color: 0xFF5555),
          HudRun('blue\nnext', color: 0x5555FF),
        ]),
        30,
      );
      expect(
        <String>[for (final HudLine line in lines) line.plain],
        <String>['red', 'blue', 'next'],
      );
      expect(lines[1].runs.single.color, 0x5555FF);
    });

    test('is set in by a space in chat', () {
      expect(
        <String>[
          for (final HudLine line in font.wrapChat(
            HudLine.plain('one two\nthree four'),
            30,
          ))
            line.plain,
        ],
        <String>['one', ' two', 'three', ' four'],
      );
    });
  });
}
