import 'package:gloss_editor/logic/hui_geometry.dart';
import 'package:test/test.dart';

import 'support/recording_brush.dart';

void main() {
  test('a chip is as wide as its text and answers its width', () {
    final RecordingBrush brush = RecordingBrush();
    final double width = brush.chip('shop', 100, 50, color: '#ffffff');
    expect(width, 4 * 10.5 * RecordingBrush.letterWidth + 10);
    expect(brush.of('roundedRect').single, startsWith('roundedRect 100 '));
    expect(brush.of('text').single, endsWith('#ffffff shop'));
    expect(brush.depth, 0);
  });

  test('a chip on the right ends where it was asked to', () {
    final RecordingBrush brush = RecordingBrush();
    final double width = brush.chip(
      'shop',
      100,
      50,
      color: '#ffffff',
      alignRight: true,
    );
    expect(
      brush.of('roundedRect').single,
      startsWith('roundedRect ${_text(100 - width)} '),
    );
  });

  test('a long text is cut to its room and a short one is not', () {
    final RecordingBrush brush = RecordingBrush()..setUiFont(10);
    expect(brush.ellipsize('decoration', 50), 'decoration');
    final String cut = brush.ellipsize('decoration', 40);
    expect(cut, 'decor...');
    expect(brush.measure(cut), lessThanOrEqualTo(40));
    expect(brush.ellipsize('decoration', 0), '');
  });

  test('blocks are painted with y up from the centre of the viewport', () {
    final RecordingBrush brush = RecordingBrush();
    expect(brush.sx(0), 400);
    expect(brush.sy(0), 300);
    expect(brush.sy(1), lessThan(300));
    brush
      ..fill = '#123456'
      ..fillWorldRect(const HuiRect(x: 0, y: 0, w: 2, h: 2));
    final double side = 2 * brush.px(1);
    expect(
      brush.of('fillRect').single,
      'fillRect ${_text(400 - side / 2)} ${_text(300 - side / 2)} '
      '${_text(side)} ${_text(side)} #123456',
    );
  });
}

String _text(double value) =>
    value == value.roundToDouble() ? '${value.round()}' : '$value';
