import 'package:gloss_editor/library/line_changes.dart';
import 'package:test/test.dart';

void main() {
  test('the same text has no changed line', () {
    expect(changedLines('a\nb\nc', 'a\nb\nc'), isEmpty);
  });

  test('a changed line and a new one are named, a missing one is not', () {
    expect(changedLines('a\nb\nc', 'a\nx\nc'), <int>{1});
    expect(changedLines('a\nc', 'a\nb\nc\nd'), <int>{1, 3});
    expect(changedLines('a\nb\nc', 'a\nc'), isEmpty);
  });

  test('equal lines count in their order', () {
    expect(changedLines('{\n}\n{\n}', '{\n}\nx\n{\n}'), <int>{2});
    expect(changedLines('one\ntwo', 'two\none'), hasLength(1));
  });

  test('two long texts without a line in common are all changed', () {
    final String before = List<String>.generate(
      3000,
      (int i) => 'a$i',
    ).join('\n');
    final String after = List<String>.generate(
      3000,
      (int i) => 'b$i',
    ).join('\n');
    expect(changedLines(before, after), hasLength(3000));
  });
}
