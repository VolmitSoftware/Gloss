import 'package:gloss_editor/stage/hud/hud_font.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart';
import 'package:gloss_editor/stage/hud/hud_painter.dart';
import 'package:gloss_editor/stage/hud/hud_state.dart';
import 'package:gloss_editor/stage/hud/hud_text.dart';
import 'package:gloss_editor/stage/hud/parts/boss_bars.dart';
import 'package:gloss_editor/stage/hud/parts/chat.dart';
import 'package:gloss_editor/stage/hud/parts/chest.dart';
import 'package:gloss_editor/stage/hud/parts/hotbar.dart';
import 'package:gloss_editor/stage/hud/parts/item.dart';
import 'package:gloss_editor/stage/hud/parts/messages.dart';
import 'package:gloss_editor/stage/hud/parts/sidebar.dart';
import 'package:gloss_editor/stage/hud/parts/tab_list.dart';
import 'package:test/test.dart';

import 'hud_marks.dart';

/// The places that were measured in the recordings of the game, at 640 by 360.
void main() {
  final HudFont font = clientFont(symbols: false);
  HudSheet sheet({int width = 640, int height = 360, int tick = 0}) =>
      HudSheet(font, width, height, tick: tick);
  HudSheet laid(HudPart part, {int width = 640, int height = 360}) {
    final HudSheet on = sheet(width: width, height: height);
    part.lay(on);
    return on;
  }

  HudLine line(String text) => HudLine.plain(text);
  List<HudWords> wordsOf(HudSheet sheet) =>
      sheet.marks.whereType<HudWords>().toList();
  List<HudImage> imagesOf(HudSheet sheet, String start) => <HudImage>[
    for (final HudImage image in sheet.marks.whereType<HudImage>())
      if (image.sprite.startsWith(start)) image,
  ];

  test('the scale is the largest that leaves 320 by 240', () {
    expect(HudPainter.scaleFor(1920, 1080, 1), 4);
    expect(HudPainter.scaleFor(1600, 900, 1), 3);
    expect(HudPainter.scaleFor(760, 760, 2), 2);
    expect(HudPainter.scaleFor(360, 360, 3), 1);
    expect(HudPainter.scaleFor(200, 200, 1), 1);
    expect(HudPainter.scaleFor(1920, 1080, 1, asked: 2), 2);
    expect(HudPainter.scaleFor(640, 480, 1, asked: 4), 2);
  });

  group('title', () {
    test('stands above the crosshair, the subtitle below it', () {
      final List<HudWords> words = wordsOf(
        laid(HudTitle(line('Welcome'), subtitle: line('Enjoy your stay'))),
      );
      expect(words.first.y, 140);
      expect(words.first.scale, 4);
      expect(words.first.x, 320 - font.widthOf('Welcome') ~/ 2 * 4);
      expect(words.last.y, 190);
      expect(words.last.scale, 2);
    });

    test('one that is too wide runs out of the screen on both sides', () {
      final HudWords words = wordsOf(
        laid(HudTitle(line('A title that is far too long for the screen'))),
      ).single;
      expect(words.scale, 4);
      expect(words.x, lessThan(0));
    });

    test('comes and goes in even steps', () {
      double at(double age) => HudTitle.alphaFor(age, 10, 40, 10);
      expect(at(0), 0);
      expect(at(5), closeTo(.5, .01));
      expect(at(10), 1);
      expect(at(50), 1);
      expect(at(55), closeTo(.5, .01));
      expect(at(60), 0);
      expect(HudTitle.alphaFor(0, 0, 40, 0), 1);
    });
  });

  test('the action bar is one line 72 above the edge', () {
    final HudWords words = wordsOf(laid(HudActionBar(line('Welcome')))).single;
    expect(words.y, 288);
    expect(words.x, 320 - font.widthOf('Welcome') ~/ 2);
    expect(HudActionBar.alphaFor(60), 1);
    expect(HudActionBar.alphaFor(20), 1);
    expect(HudActionBar.alphaFor(10), closeTo(.5, .01));
    expect(HudActionBar.alphaFor(0), 0);
  });

  group('boss bars', () {
    test('every bar is 19 below the one before', () {
      final HudSheet on = laid(
        HudBossBars(<HudBossBar>[
          HudBossBar(line('One'), .5, color: 'pink'),
          HudBossBar(line('Two'), 0, color: 'red', notches: 10),
        ]),
      );
      final List<HudImage> images = imagesOf(on, 'boss_bar/');
      expect(images.first.x, 229);
      expect(
        <(String, int, int?)>[
          for (final HudImage image in images)
            (image.sprite, image.y, image.cut),
        ],
        <(String, int, int?)>[
          ('boss_bar/pink_background', 12, 182),
          ('boss_bar/pink_progress', 12, 91),
          ('boss_bar/red_background', 31, 182),
          ('boss_bar/notched_10_background', 31, 182),
        ],
      );
      expect(wordsOf(on).first.y, 3);
    });

    test('they end at a third of the screen', () {
      final HudSheet on = laid(
        HudBossBars(<HudBossBar>[
          for (int i = 0; i < 8; i++) HudBossBar(line('$i'), 0),
        ]),
        height: 180,
      );
      expect(imagesOf(on, 'boss_bar/').length, 3);
    });

    test('a value is reached within 100 milliseconds', () {
      expect(HudBossBar.moved(.2, .6, 0), .2);
      expect(HudBossBar.moved(.2, .6, 50), closeTo(.4, 1e-9));
      expect(HudBossBar.moved(.2, .6, 500), closeTo(.6, 1e-9));
    });
  });

  group('sidebar', () {
    test('its plates are where the recording has them', () {
      // Four rows, 98 wide with the space at both sides.
      final HudSidebar sidebar = HudSidebar(line('Lobby'), <HudScore>[
        (name: line('Rank'), score: line('Admin')),
        (name: line(''), score: null),
        (name: line('play.example.org'), score: null),
        (name: line('Coins'), score: line('120')),
      ]);
      final HudSheet on = laid(sidebar);
      final List<HudFill> plates = on.marks.whereType<HudFill>().toList();
      expect(plates.first.y, 146);
      expect(plates.last.y + plates.last.height, 192);
      expect(plates.first.x + plates.first.width, 639);
      expect(plates.first.color, 0x66000000);
      expect(plates.last.color, 0x4D000000);
      expect(wordsOf(on).every((HudWords words) => !words.shadow), isTrue);
      final HudWords score = wordsOf(on)
          .firstWhere((HudWords words) => words.line.plain == 'Admin');
      expect(score.x + font.widthOf('Admin'), 639);
    });

    test('it shows 15 rows', () {
      final HudSheet on = laid(
        HudSidebar(line('T'), <HudScore>[
          for (int i = 0; i < 20; i++) (name: line('row $i'), score: null),
        ]),
      );
      expect(wordsOf(on).length, 16);
    });
  });

  group('hotbar', () {
    test('ten hearts, no armour, the level over the bar', () {
      final HudSheet on = laid(const HudHotbar(health: 15, level: 27));
      expect(imagesOf(on, 'hud/heart/container').length, 10);
      expect(imagesOf(on, 'hud/heart/full').length, 7);
      expect(imagesOf(on, 'hud/heart/half').length, 1);
      expect(imagesOf(on, 'hud/armor').length, 0);
      final HudWords level = wordsOf(on).last;
      expect(level.line.plain, '27');
      expect(level.y, 325);
    });

    test('the locator bar takes the place of the experience', () {
      final HudSheet on = laid(
        const HudHotbar(
          dots: <HudDot>[
            HudDot(0, sprite: 'default_0', color: 0xFF0000),
            HudDot(90, sprite: 'default_0', color: 0x00FF00),
          ],
        ),
      );
      expect(imagesOf(on, 'hud/experience'), isEmpty);
      final HudImage dot = imagesOf(on, 'hud/locator_bar_dot/').single;
      expect((dot.x, dot.y), (316, 329));
      expect(dot.tint, 0xFF0000);
    });
  });

  group('chat', () {
    HudChat chat(double age, {String? typed}) => HudChat(<HudChatLine>[
      HudChatLine(line('first'), age: 300),
      HudChatLine(line('second'), age: age),
    ], typed: typed == null ? null : HudTyped(typed));

    test('a line stands on its plate with the grey bar', () {
      final HudSheet on = laid(chat(0));
      final List<HudFill> fills = on.marks.whereType<HudFill>().toList();
      expect(fills.first, const HudFill(0, 311, 332, 9, 0x80000000));
      expect(fills.last, const HudFill(0, 311, 2, 9, 0xFFD0D0D0));
      expect((wordsOf(on).single.x, wordsOf(on).single.y), (4, 312));
    });

    test('offers words over the letters that they stand for', () {
      HudSheet offers(List<String> words, {String typed = '/server '}) => laid(
        HudChat(
          const <HudChatLine>[],
          typed: HudTyped(typed),
          suggestions: words,
        ),
      );
      final HudSheet two = offers(<String>['lobby', 'games']);
      final List<HudWords> words = wordsOf(two).skip(1).toList();
      expect(words.map((HudWords each) => each.line.plain), <String>[
        'lobby',
        'games',
      ]);
      expect(words.map((HudWords each) => each.line.runs.single.color), <int>[
        0xFFFF00,
        0xAAAAAA,
      ]);
      expect(words.first.x, 4 + font.widthOf('/server '));
      final HudSpot last = two.spots.last;
      expect(last.id, const HudSuggestion('games'));
      expect(last.y + last.height, 360 - 15);
      final HudSheet many = offers(<String>[
        for (int i = 0; i < 12; i++) 'world$i',
      ]);
      expect(
        many.spots.where((HudSpot spot) => spot.id is HudSuggestion),
        hasLength(10),
      );
      expect(
        laid(const HudChat(<HudChatLine>[], suggestions: <String>['lobby']))
            .spots,
        isEmpty,
      );
    });

    test('it goes after 180 ticks, slowly at the end', () {
      expect(HudChat.alphaFor(180), closeTo(1, 1e-9));
      expect(HudChat.alphaFor(190), closeTo(.25, 1e-9));
      expect(HudChat.alphaFor(200), 0);
    });

    test('the open chat shows everything and the field', () {
      final HudSheet on = laid(chat(300, typed: 'hi'));
      expect(wordsOf(on).map((HudWords words) => words.line.plain), <String>[
        'second',
        'first',
        'hi',
      ]);
      expect(on.at(10, 350)?.id, HudChat.field);
    });
  });

  test('a line with an id takes presses while one can see it', () {
    HudSpot? on(double age) => laid(
      HudChat(<HudChatLine>[
        HudChatLine(line('join'), id: 'connections', age: age),
        HudChatLine(line('other')),
      ]),
    ).at(10, 305);
    expect(on(0)?.id, 'connections');
    expect(on(0)?.label, 'join');
    expect(on(199)?.id, 'connections');
    expect(on(200), isNull);
  });

  test('what has no press of its own tells its name', () {
    final List<Object> pressed = <Object>[];
    final HudState state = HudState(
      sidebar: HudSidebar(line('Side'), const <HudScore>[], id: 'board'),
      chat: HudChat(<HudChatLine>[HudChatLine(line('Chat'), id: 'chat')]),
      hotbar: HudHotbar(
        dots: <HudDot>[
          HudDot(
            0,
            sprite: 'default_0',
            color: 0,
            id: 'dot',
            label: 'Dot',
            onPress: () => pressed.add('own'),
          ),
        ],
      ),
      onNamed: pressed.add,
    );
    for (final HudSpot spot in state.lay(sheet()).spots) {
      spot.onPress!();
    }
    expect(pressed, unorderedEquals(<Object>['board', 'chat', 'own']));
  });

  group('tab list', () {
    HudTabCell cell(String name, {int ping = 0}) =>
        HudTabCell(line(name), face: 'slim/alex', ping: ping);

    test('one column is as wide as its widest name', () {
      final HudSheet on = laid(HudTab(<HudTabCell>[cell('Morgan')]));
      final HudFill row = on.marks.whereType<HudFill>().last;
      expect(row.width, 9 + font.widthOf('Morgan') + 13);
      expect((row.y, row.height, row.color), (10, 8, 0x20FFFFFF));
      final HudImage bars = imagesOf(on, 'icon/ping_').single;
      expect(bars.x, row.x + row.width - 11);
    });

    test('a column has at most 20 rows', () {
      expect(HudTab.columnsOf(20), 1);
      expect(HudTab.columnsOf(21), 2);
      expect(HudTab.columnsOf(80), 4);
    });

    test('the bars have the limits of the client', () {
      expect(<int>[-1, 0, 149, 150, 300, 600, 1000].map(HudTab.bars), <String>[
        'unknown',
        '5',
        '5',
        '4',
        '3',
        '2',
        '1',
      ]);
    });

    test('header and footer move the names down and widen the plate', () {
      final HudSheet on = laid(
        HudTab(
          <HudTabCell>[cell('A')],
          header: line('One\nTwo'),
          footer: line('A footer that is wider than the list'),
        ),
      );
      final List<HudWords> words = wordsOf(on);
      expect(words.map((HudWords word) => word.y), <int>[10, 19, 29, 39]);
      final Iterable<int> plates = on.marks
          .whereType<HudFill>()
          .where((HudFill fill) => fill.color == 0x80000000)
          .map((HudFill fill) => fill.width);
      expect(plates.toSet().length, 1);
    });
  });

  group('chest', () {
    HudChest chest(int rows, {int columns = 9}) =>
        HudChest(line('Kits'), <HudSlot>[
          for (int i = 0; i < rows * columns; i++)
            HudSlot(
              id: i,
              item: i == 0 ? const HudItem('Sword', count: 3) : null,
              tooltip: <HudLine>[if (i == 0) line('Sword')],
            ),
        ], columns: columns);

    test('the window has the size of the client', () {
      final HudSheet on = laid(chest(3));
      final List<HudImage> parts = imagesOf(on, 'container/generic_54');
      expect((parts.first.x, parts.first.y, parts.first.height), (232, 96, 71));
      expect((parts.last.y, parts.last.top, parts.last.height), (167, 126, 96));
      expect(chest(3).slotOn(on, 10), (x: 232 + 8 + 18, y: 96 + 18 + 18));
      expect(on.at(258, 132)?.id, 10);
    });

    test('a hopper and a dispenser have their own', () {
      expect(
        imagesOf(laid(chest(1, columns: 5)), 'container/hopper').single.y,
        (360 - 133) ~/ 2,
      );
      final HudChest dispenser = chest(3, columns: 3);
      final HudSheet on = laid(dispenser);
      expect(dispenser.slotOn(on, 0), (x: 232 + 62, y: 97 + 17));
    });

    test('the pointer on a slot shows its name in the frame of the game', () {
      final HudSheet on = HudSheet(font, 640, 360, pointer: (x: 245, y: 120));
      chest(3).lay(on);
      expect(imagesOf(on, 'tooltip/').length, 2);
      expect((wordsOf(on).last.x, wordsOf(on).last.y), (257, 108));
      expect(imagesOf(on, 'container/slot_highlight').length, 2);
    });
  });

  test('the screen is drawn in the order of the client', () {
    final HudState state = HudState(
      hotbar: const HudHotbar(),
      bossBars: <HudBossBar>[HudBossBar(line('Bar'), 1)],
      sidebar: HudSidebar(line('Side'), const <HudScore>[]),
      actionBar: HudActionBar(line('Action')),
      title: HudTitle(line('Title')),
      chat: HudChat(<HudChatLine>[HudChatLine(line('Chat'))]),
      tab: HudTab(<HudTabCell>[HudTabCell(line('Tab'), face: 'slim/alex')]),
    );
    expect(
      wordsOf(state.lay(sheet())).map((HudWords words) => words.line.plain),
      <String>['Bar', 'Side', 'Action', 'Title', 'Chat', 'Tab'],
    );
    expect(state.spoken, contains('Title'));
  });
}
