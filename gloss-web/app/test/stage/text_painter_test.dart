import 'package:gloss_editor/stage/text_painter.dart';
import 'package:test/test.dart';

void main() {
  test('scrambled letters stay as wide as the ones they stand for', () {
    final String now = scrambled('ill it Wide', 3);
    expect(now, hasLength('ill it Wide'.length));
    expect(now, scrambled('ill it Wide', 3));
    expect(now, isNot(scrambled('ill it Wide', 4)));
    expect(now[3], ' ');
    expect('i!.,:;|\''.contains(now[0]), isTrue);
    expect('l`'.contains(now[1]), isTrue);
  });
}
