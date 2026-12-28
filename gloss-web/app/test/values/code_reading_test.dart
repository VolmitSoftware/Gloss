import 'package:gloss_editor/code/code_reading.dart';
import 'package:gloss_editor/code/json_fault.dart';
import 'package:gloss_editor/logic/validation.dart';
import 'package:gloss_editor/property/json_path.dart';
import 'package:test/test.dart';

void main() {
  group('jsonFault', () {
    test('finds nothing in JSON', () {
      for (final String text in <String>[
        '{}',
        '[]',
        ' 4 ',
        '"a"',
        '{"a": [1, -2.5e3, true, null, {"b": []}], "c": "\\u00e4 \\" }"}',
      ]) {
        expect(jsonFault(text), isNull, reason: text);
      }
    });

    test('names the letter where it stops being JSON', () {
      const Map<String, String> faults = <String, String>{
        '{"a": 1, |}': '}',
        '{"a" |1}': '1',
        '{"a": |x}': 'x',
        '{|a: 1}': 'a',
        '[1 |2]': '2',
        '[1, |]': ']',
        '{"a": 1|]': ']',
        '{} |{}': '{',
        '{"a": |01}': '0',
        '{"a": |"b': '"',
      };
      faults.forEach((String marked, String letter) {
        final int at = marked.indexOf('|');
        final String text = marked.replaceFirst('|', '');
        expect(jsonFault(text), at, reason: text);
        expect(text[at], letter);
      });
    });

    test('names the end of a text that stops too early', () {
      expect(jsonFault('{"a": [1, 2]\n\n'), '{"a": [1, 2]'.length);
      expect(jsonFault(''), 0);
    });
  });

  group('CodeReading', () {
    const String text = '{\n  "color": "red",\n  "box": {"padding": 900}\n}';
    CodeReading read(String now, String path, {HuiSeverity? severity}) =>
        CodeReading(now, <({JsonPath path, HuiIssue issue})>[
          (
            path: JsonPath(path),
            issue: HuiIssue(
              severity: severity ?? HuiSeverity.error,
              path: path,
              message: 'Wrong',
            ),
          ),
        ], applied: text);
    String marked(CodeReading reading) => reading.text.substring(
      reading.problems.single.start!,
      reading.problems.single.end,
    );

    test('marks the value that is wrong', () {
      expect(marked(read(text, 'color')), '"red"');
      expect(marked(read(text, 'box.padding')), '900');
    });

    test('marks the key of an object, and of what is left out in it', () {
      expect(marked(read(text, 'box')), '"box"');
      expect(marked(read(text, 'box.enabled')), '"box"');
    });

    test('says nothing about what was typed since', () {
      final String next = text.replaceFirst('"red"', '"#ff0000"');
      expect(read(next, 'color').problems, isEmpty);
      expect(marked(read(next, 'box.padding')), '900');
    });

    test('of a broken text has nothing but the fault', () {
      final CodeReading reading = read('$text}', 'color');
      expect(reading.faultLine, 4);
      expect(reading.formatted, isNull);
      expect(reading.problems, hasLength(1));
    });

    test('knows an empty text', () {
      expect(read(' \n', 'color').isEmpty, isTrue);
    });
  });
}
