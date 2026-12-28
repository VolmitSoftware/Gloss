/// The sidebar: what it cuts off, which look it draws, and its sections, pages
/// and objectives.
library;

import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/stage/playback.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'hud_screen.dart';

Map<String, Object?> _board({
  String title = 'Market',
  List<Object?> lines = const <Object?>['Coins'],
  List<Object?> looks = const <Object?>[],
  Map<String, Object?>? layout,
  Object show = true,
}) => <String, Object?>{
  'schemaVersion': 2,
  'revision': 1,
  'select': <String, Object?>{'priority': 0, 'when': 'true'},
  'show': show,
  'presentation': <String, Object?>{
    'title': title,
    'lines': lines,
    'hideNumbers': false,
    'layout': ?layout,
  },
  'variants': looks,
};

Map<String, Object?> _look(String id, String when, String title) =>
    <String, Object?>{
      'id': id,
      'priority': 1,
      'when': when,
      'presentation': <String, Object?>{
        'title': title,
        'lines': <Object?>['$title line'],
        'hideNumbers': false,
      },
    };

Future<ScreenDriver> _open(
  Map<String, Object?> document, {
  double width = 1440,
}) => openHud(WorkspaceDocKind.scoreboard, document, width: width);

void main() {
  for (final double width in <double>[1440, 390]) {
    test('the 16th line is cut off and counted at $width', () async {
      final ScreenDriver screen = await _open(
        _board(lines: <Object?>[for (int at = 1; at <= 17; at++) 'Row $at.']),
        width: width,
      );
      await screen.showDesign();
      screen
        ..expectText('Row 15.')
        ..expectText('2 lines past the 15-line render cap')
        ..expectNothingWrong();
      expect(screen.shows('Row 16.'), isFalse);
    });
  }

  test('scores count down from 15, and a line can have its own', () async {
    final ScreenDriver screen = await _open(
      _board(
        lines: <Object?>[
          'First',
          <String, Object?>{'text': 'Second', 'value': 'mine'},
          <String, Object?>{'text': 'Third', 'format': 'blank'},
          <String, Object?>{'text': 'Fourth', 'value': '#', 'format': 'styled'},
        ],
      ),
    );
    screen
      ..expectText('15')
      ..expectText('mine')
      ..expectText('12');
    expect(screen.shows('13'), isFalse);
    expect(screen.shows('14'), isFalse);
  });

  group('the look that is drawn', () {
    final Map<String, Object?> document = _board(
      looks: <Object?>[
        _look('hurt', 'viewer.healthPercent <= 25', 'Hurt'),
        _look('nether', "viewer.world == 'world_nether'", 'Nether'),
      ],
    );

    test('goes by the sample while the document is open', () async {
      final ScreenDriver screen = await _open(document);
      screen.expectText('Market');
      screen.page.run(() => screen.session.sample.health = 3);
      await screen.settle();
      screen
        ..expectText('Hurt line')
        ..expectText('hurt, by its condition');
      expect(screen.shows('Coins'), isFalse);
    });

    test('is the open one, whatever its condition says', () async {
      final ScreenDriver screen = await _open(document);
      await screen.openPart(const PartRef('looks', 'nether'));
      screen
        ..expectText('Nether line')
        ..expectText('nether');
      await screen.openPart(defaultLook);
      screen
        ..expectText('Coins')
        ..expectText('Default');
    });
  });

  test('a hidden board says why, and offers the sample', () async {
    final ScreenDriver screen = await _open(
      _board(show: 'viewer.level >= 90'),
    );
    screen.expectText('The show condition is false for this sample.');
    expect(screen.shows('Coins'), isFalse);
    await screen.press('Open Sample');
    await screen.edit('Level', '90');
    screen.expectText('Coins');
  });

  group('sections and pages', () {
    Map<String, Object?> document() => _board(
      lines: <Object?>[
        <String, Object?>{'section': 'stats'},
        'End',
      ],
      layout: <String, Object?>{
        'sections': <String, Object?>{
          'stats': <Object?>['Kills', 'Deaths'],
          'outer': <Object?>[
            <String, Object?>{'section': 'stats'},
          ],
        },
        'pages': <Object?>[
          <String, Object?>{
            'id': 'one',
            'lines': <Object?>[
              <String, Object?>{'section': 'stats'},
            ],
            'durationTicks': 10,
          },
          <String, Object?>{
            'id': 'two',
            'title': 'Second page',
            'lines': <Object?>['Shop'],
            'durationTicks': 10,
          },
        ],
      },
    );

    test('pages take turns, and the open one stays', () async {
      final ScreenDriver screen = await _open(document());
      List<String> board() => <String>[
        for (final String text in screen.textsIn('Scoreboard in game'))
          if (int.tryParse(text) == null) text,
      ];
      await screen.at(0);
      expect(board(), <String>['Market', 'Kills', 'Deaths']);
      await screen.at(500);
      expect(board(), <String>['Second page', 'Shop']);
      await screen.at(0);
      await screen.openPart(const PartRef('pages', 'two', within: defaultLook));
      expect(board(), <String>['Second page', 'Shop']);
      await screen.openPart(const PartRef('pages', 'one', within: defaultLook));
      expect(board(), <String>['Market', 'Kills', 'Deaths']);
    });

    test('the end of a page can be dragged on the time line', () async {
      final ScreenDriver screen = await _open(document());
      final Playback clock = screen.session.playback;
      List<(String, double)> marks() => <(String, double)>[
        for (final PlayMark mark in clock.marks) (mark.words, mark.tick),
      ];
      expect(marks(), <(String, double)>[('one', 0), ('two', 10), ('End', 20)]);
      expect(clock.marks.first.onMove, isNull);
      Future<void> drag(PlayMark mark, double to) async {
        screen.page.run(() => mark.onMove!(to));
        await screen.settle();
        screen.page.run(() => mark.onDone!(true));
        await screen.settle();
      }

      await drag(clock.marks[1], 30);
      expect(marks(), <(String, double)>[('one', 0), ('two', 30), ('End', 40)]);
      await drag(clock.marks.last, 35);
      const String pages = 'presentation.layout.pages';
      expect(screen.file('$pages[0].durationTicks'), 30);
      expect(screen.file('$pages[1].durationTicks'), 5);
      expect(screen.undoLabel, 'change Duration');
      await screen.undo();
      expect(screen.file('$pages[1].durationTicks'), 10);
      screen.expectNothingWrong();
    });

    test('renaming a section takes every line along', () async {
      final ScreenDriver screen = await _open(document());
      await screen.openPart(
        const PartRef('sections', 'stats', within: defaultLook),
      );
      await screen.edit('Id', 'numbers');
      const String layout = 'presentation.layout';
      expect(screen.file('$layout.sections.numbers'), <Object?>[
        'Kills',
        'Deaths',
      ]);
      expect(screen.file('$layout.sections.stats'), isNull);
      expect(screen.file('presentation.lines[0].section'), 'numbers');
      expect(screen.file('$layout.sections.outer[0].section'), 'numbers');
      expect(screen.file('$layout.pages[0].lines[0].section'), 'numbers');
      expect(screen.session.ui.part.key, 'numbers');
      await screen.key('z', mod: true);
      expect(screen.file('presentation.lines[0].section'), 'stats');
    });

    test(
      'a line that stands for a section says which, and has no text',
      () async {
        final ScreenDriver screen = await _open(document());
        await screen.openPart(defaultLook);
        expect(screen.control('1. stats Section'), isNotNull);
        await screen.press('1. stats Section');
        expect(screen.control('Line 1'), isNull);
        expect(screen.control('Line visibility'), isNotNull);
        await screen.press('Text');
        expect(screen.file('presentation.lines[0]'), '');
        expect(screen.control('Line 1'), isNotNull);
      },
    );

    test('a taken or unusable section name is refused', () async {
      final ScreenDriver screen = await _open(document());
      await screen.openPart(
        const PartRef('sections', 'stats', within: defaultLook),
      );
      await screen.edit('Id', 'outer');
      screen.expectText('outer is taken.');
      await screen.edit('Id', 'two words');
      screen.expectText('Use a section ID of');
      expect(screen.file('presentation.layout.sections.stats'), isNotNull);
    });

    test('new ones get a free name and are open at once', () async {
      final ScreenDriver screen = await _open(_board());
      await screen.add('sections', within: defaultLook);
      await screen.add('sections', within: defaultLook);
      expect(
        screen
            .parts('sections', within: defaultLook)
            .map((part) => part.ref.key),
        <String>['section-1', 'section-2'],
      );
      await screen.add('pages', within: defaultLook);
      expect(screen.session.ui.part.key, 'page-1');
      expect(screen.file('presentation.layout.pages[0].durationTicks'), 100);
      await screen.press('Same as the look');
      expect(screen.file('presentation.layout.pages[0].title'), 'Market');
      await screen.press('Same as the look');
      expect(screen.file('presentation.layout.pages[0].title'), isNull);
    });

    test('a page keeps open under its new id', () async {
      final ScreenDriver screen = await _open(document());
      await screen.openPart(const PartRef('pages', 'two', within: defaultLook));
      await screen.edit('Id', 'shop');
      expect(screen.file('presentation.layout.pages[1].id'), 'shop');
      expect(screen.session.ui.part.key, 'shop');
      screen.expectText('Second page');
    });
  });

  test('a refresh interval is automatic until it gets a number', () async {
    final ScreenDriver screen = await _open(_board());
    await screen.openPart(defaultLook);
    await screen.press('Rotation and refresh');
    await screen.press('Title interval, automatic');
    const String path = 'presentation.layout.refresh.titleTicks';
    expect(screen.file(path), 20);
    await screen.edit('Title interval', '40');
    expect(screen.file(path), 40);
    screen.expectText('2 s');
    await screen.type('Title interval', '90000');
    expect(screen.file(path), 40);
    screen.expectText('At most ');
    await screen.leave();
    await screen.press('Title interval, automatic');
    expect(screen.file(path), isNull);
  });

  test('an objective is there or not, and keeps its settings apart', () async {
    final ScreenDriver screen = await _open(_board());
    await screen.openPart(const PartRef('objectives', 'belowName'));
    expect(screen.control('Hearts'), isNull);
    await screen.press('Enabled');
    expect(screen.file('objectives.belowName'), <String, Object?>{});
    await screen.press('Hearts');
    await screen.press('Override');
    expect(screen.file('objectives.belowName.renderType'), 'hearts');
    expect(screen.file('objectives.belowName.conflict'), 'override');
    expect(screen.file('objectives.playerList'), isNull);
    screen.expectNothingWrong();
    await screen.press('Enabled');
    expect(screen.file('objectives.belowName'), isNull);
  });
}
