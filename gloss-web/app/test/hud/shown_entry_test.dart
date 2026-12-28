/// Which entry of strings and names the stage shows.
library;

import 'package:gloss_editor/kinds/strings/shown_entry.dart';
import 'package:test/test.dart';

void main() {
  late ShownEntry<String> shown;
  setUp(() => shown = ShownEntry<String>());
  tearDown(() => shown.dispose());

  test('the first one, then the one that was written', () {
    expect(shown.among(const <String, String>{'a': '1', 'b': '2'}), 'a');
    expect(shown.among(const <String, String>{'a': '1', 'b': '3'}), 'b');
    expect(shown.before, <String>['a']);
  });

  test('a press goes round', () {
    shown.among(const <String, String>{'a': '1', 'b': '2'});
    shown.next();
    expect(shown.among(const <String, String>{'a': '1', 'b': '2'}), 'b');
    shown.next();
    expect(shown.among(const <String, String>{'a': '1', 'b': '2'}), 'a');
  });

  test('one with another name shows, and the old name is forgotten', () {
    shown.among(const <String, String>{'a': '1', 'b': '2'});
    expect(shown.among(const <String, String>{'c': '1', 'b': '2'}), 'c');
    expect(shown.before, isEmpty);
  });

  test('one that is taken away leaves the first one', () {
    shown.among(const <String, String>{'a': '1', 'b': '2'});
    shown.next();
    expect(shown.among(const <String, String>{'a': '1'}), 'a');
    expect(shown.before, isEmpty);
    expect(shown.among(const <String, String>{}), isNull);
  });
}
