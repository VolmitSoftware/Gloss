/// The marks of the player's screen as calls to the canvas.
library;

import 'package:gloss_editor/stage/hud/hud_mark.dart';
import 'package:gloss_editor/stage/hud/hud_pack.dart';
import 'package:gloss_editor/stage/hud/hud_painter.dart';
import 'package:gloss_editor/stage/hud/hud_text.dart';
import 'package:gloss_editor/stage/world_pack.dart';
import 'package:test/test.dart';

import '../support/memory_host.dart';
import '../support/recording_brush.dart';

final String _sprites = '$worldPackFolder/screen/sprites.png';

typedef _Part = ({double x, double y, double width, double height});

/// Where on the canvas the parts of a sprite went.
List<_Part> _placed(RecordingBrush brush) => <_Part>[
  for (final String call in brush.of('image'))
    if (call.split(' ') case final List<String> words)
      (
        x: double.parse(words[1]),
        y: double.parse(words[2]),
        width: double.parse(words[3]),
        height: double.parse(words[4]),
      ),
];

void main() {
  late HudPack pack;
  late HudSheet sheet;

  setUpAll(() async {
    final MemoryHost host = MemoryHost();
    pack = HudPack.of(host);
    for (int wait = 0; pack.font == null && wait < 2000; wait++) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    pack.sheet;
    host.pictures.arrive(_sprites, 512, 1024);
  });
  setUp(() => sheet = HudSheet(pack.font!, 320, 240));

  RecordingBrush paint({double gui = 1}) {
    final RecordingBrush brush = RecordingBrush();
    HudPainter(pack).paintMarks(brush, sheet.marks, sheet.font, gui);
    expect(brush.depth, 0, reason: 'every save has its restore');
    return brush;
  }

  test('one pixel of the game is a whole number of the screen', () {
    sheet.fill(3, 4, 5, 6, 0x80FF0000);
    final RecordingBrush brush = paint(gui: 3);
    expect(brush.calls.first, 'smoothing false');
    expect(brush.calls, contains('scale 3 3'));
    expect(brush.of('fillRect').single, 'fillRect 3 4 5 6 #ff000080');
  });

  test('a fill that changes colour has no gap and no overlap', () {
    sheet.fill(0, 0, 10, 100, 0xC0101010, below: 0xD0101010);
    final List<List<String>> bands = <List<String>>[
      for (final String call in paint().of('fillRect')) call.split(' '),
    ];
    expect(bands, hasLength(17));
    expect(bands.first.last, '#101010c0');
    expect(bands.last.last, '#101010d0');
    double end = 0;
    for (final List<String> band in bands) {
      expect(double.parse(band[2]), end);
      end += double.parse(band[4]);
    }
    expect(end, 100);
  });

  for (final (String name, bool stretches) in <(String, bool)>[
    ('widget/button', false),
    ('tooltip/frame', true),
  ]) {
    test('$name grows between its corners', () {
      final HudSprite sprite = pack.sprite(name)!;
      expect(sprite.stretches, stretches);
      final int width = sprite.width * 2 + 7, height = sprite.height * 2 + 5;
      sheet.image(name, 10, 20, width: width, height: height);
      final List<_Part> parts = _placed(paint());
      // Nine parts, or as many tiles as the edges and the middle take.
      expect(parts, stretches ? hasLength(9) : hasLength(greaterThan(9)));
      double area = 0;
      for (final _Part part in parts) {
        area += part.width * part.height;
        expect(part.x, greaterThanOrEqualTo(10));
        expect(part.y, greaterThanOrEqualTo(20));
        expect(part.x + part.width, lessThanOrEqualTo(10 + width));
        expect(part.y + part.height, lessThanOrEqualTo(20 + height));
      }
      expect(area, width * height);
    });
  }

  test('a part of a sprite, and one that is half seen', () {
    sheet
      ..image('boss_bar/red_progress', 5, 6, cut: 40)
      ..image('hud/hotbar', 0, 0, alpha: .5);
    final RecordingBrush brush = paint();
    final List<_Part> parts = _placed(brush);
    expect(parts.first, (x: 5.0, y: 6.0, width: 40.0, height: 5.0));
    expect(parts.last.width, 182);
    expect(brush.of('alpha'), <String>['alpha 0.5']);
  });

  test('a text lies over its shadow, a pixel up and to the left', () {
    sheet.words(HudLine.plain('I', color: 0xFFFFFF), 10, 20);
    final List<String> ink = paint().of('fillRect');
    final List<String> shadow = <String>[
      for (final String call in ink)
        if (call.endsWith('#3f3f3f')) call,
    ];
    final List<String> letter = <String>[
      for (final String call in ink)
        if (call.endsWith('#ffffff')) call,
    ];
    expect(ink, <String>[...shadow, ...letter]);
    expect(shadow, isNotEmpty);
    expect(shadow, hasLength(letter.length));
    final List<String> above = letter.first.split(' ');
    final List<String> below = shadow.first.split(' ');
    expect(double.parse(below[1]) - double.parse(above[1]), 1);
    expect(double.parse(below[2]) - double.parse(above[2]), 1);
  });

  test('a cropped list paints nothing outside of its frame', () {
    sheet.marks
      ..add(const HudCrop(1, 2, 30, 40))
      ..add(const HudFill(0, 0, 100, 100, 0xFF000000))
      ..add(const HudUncrop());
    expect(paint().of('clip'), <String>['clip 1 2 30 40']);
  });
}
