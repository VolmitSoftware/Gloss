/// The parts that every stage of the world is built from: letters with the box
/// behind them, and values that the server works out in steps.
library;

import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/model/gloss_hologram_box.dart';
import 'package:gloss_editor/model/hui_icons.dart';
import 'package:gloss_editor/stage/world_steps.dart';
import 'package:gloss_editor/stage/world_text.dart';
import 'package:test/test.dart';

const List<List<TextRun>> _rows = <List<TextRun>>[
  <TextRun>[TextRun('Welcome')],
];

WorldText _text(HuiIconStyle style, {DisplayPose? pose, double? range}) =>
    textDisplay(
      'text',
      place: Vector3.zero,
      rows: _rows,
      style: style,
      pose: pose,
      range: range,
    ).single;

void main() {
  group('a value that the server works out every two ticks', () {
    double line(double tick) => stepped(
      tick,
      (double told) => told * 10,
      (double from, double to, double part) => from + (to - from) * part,
    );

    test('arrives a step later and moves evenly between', () {
      expect(line(4), 20);
      expect(line(5), 30);
      expect(line(5.5), 35);
      expect(line(6), 40);
    });

    test('has nowhere to come from in the first step', () {
      expect(line(0), 0);
      expect(line(1.5), 0);
    });

    test('jumps where the client does not glide', () {
      double jump(double tick) => stepped(
        tick,
        (double told) => told,
        (double from, double to, double part) => from + (to - from) * part,
        every: 5,
        glide: 0,
      );
      expect(jump(9.9), 5);
      expect(jump(10), 10);
    });
  });

  group('the letters of a display', () {
    test('take over the style', () {
      final WorldText text = _text(
        HuiIconStyle(
          billboard: 'vertical',
          textAlignment: 'right',
          backgroundArgb: '#80102030',
          textOpacity: 51,
          seeThrough: true,
          viewRange: .5,
        ),
      );
      expect(text.billboard, Billboard.vertical);
      expect(text.align, TextAlign.right);
      expect(text.plate, 0x80102030);
      expect(text.opacity, closeTo(.2, 1e-9));
      expect(text.seeThrough, isTrue);
      expect(text.range, clientViewRange / 2);
    });

    test('are centred for a word that the server does not know', () {
      expect(billboardOf(' Sideways '), Billboard.center);
      expect(alignOf('justify'), TextAlign.center);
    });

    test('fade with their pose', () {
      expect(
        _text(HuiIconStyle(), pose: poseOf(2, opacity: .5)).opacity,
        closeTo(.5, 1e-9),
      );
    });

    test('have the light of the world unless the style has one', () {
      expect(_text(HuiIconStyle()).light, isNull);
      expect(_text(HuiIconStyle(blockLight: 15, skyLight: 3)).light, isNotNull);
    });
  });

  group('the box behind them', () {
    List<BoxPart> parts(GlossHologramBox box) => boxParts(_rows, 200, box);

    test('is one plane, and four more with a border', () {
      expect(
        parts(
          GlossHologramBox(
            enabled: true,
            backgroundArgb: '#80000000',
            borderArgb: '#FFFF0000',
            borderWidth: 1,
          ),
        ),
        hasLength(5),
      );
      expect(
        parts(
          GlossHologramBox(
            enabled: true,
            backgroundArgb: '#80000000',
            borderArgb: '#00FF0000',
            borderWidth: 1,
          ),
        ),
        hasLength(1),
      );
    });

    test('lies behind the letters and takes no press', () {
      final List<WorldText> all = textDisplay(
        'text',
        place: Vector3.zero,
        rows: _rows,
        style: HuiIconStyle(),
        box: GlossHologramBox(enabled: true, backgroundArgb: '#80000000'),
      );
      expect(all.last.key, 'text');
      for (final WorldText part in all.take(all.length - 1)) {
        expect(part.pressable, isFalse);
        expect(part.order, lessThan(all.last.order));
      }
    });
  });
}
