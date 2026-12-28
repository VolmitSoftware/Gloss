import 'package:gloss_editor/code/json_places.dart';
import 'package:gloss_editor/property/json_path.dart';
import 'package:test/test.dart';

const String _text = '''
{
  "id": "shop",
  "components": [
    {"id": "a", "offset": [1, 2, 3]},
    {"id": "b", "data": {"type": "button"}}
  ]
}''';

void main() {
  final JsonPlaces places = JsonPlaces(_text);
  String of(String path) {
    final JsonPlace place = places.of(JsonPath(path))!;
    return _text.substring(place.start, place.end);
  }

  test('a setting stands from its key to the end of its value', () {
    expect(of('id'), '"id": "shop"');
    expect(of('components[0].offset'), '"offset": [1, 2, 3]');
    expect(of('components[0].offset[1]'), '2');
    expect(of('components[1]'), '{"id": "b", "data": {"type": "button"}}');
    expect(of(''), _text);
  });

  test('a setting that is not written stands at what is around it', () {
    expect(
      places.near(const JsonPath('components[1].data.icon.style'))!.path,
      const JsonPath('components[1].data'),
    );
    expect(places.near(const JsonPath('show'))!.path, JsonPath.document);
  });

  test('a letter belongs to the innermost setting', () {
    expect(
      places.at(_text.indexOf('button'))!.path,
      const JsonPath('components[1].data.type'),
    );
    expect(
      places.at(_text.indexOf('offset'))!.path,
      const JsonPath('components[0].offset'),
    );
  });

  test('half a text is read as far as it goes', () {
    final JsonPlaces half = JsonPlaces('{"a": 1, "b": {"c": [1, {"d": "e');
    expect(half.of(const JsonPath('a')), isNotNull);
    expect(half.of(const JsonPath('b.c[1].d')), isNotNull);
    expect(JsonPlaces('').of(JsonPath.document), isNull);
    expect(JsonPlaces(']]}}').at(1), isNull);
  });

  test('the caret stays at its setting when the text changes', () {
    final int caret = _text.indexOf('button') + 3;
    const String longer =
        '{"new": [1, 2], "components": [{"id": "0"}, '
        '{"data": {"type": "button"}}]}';
    expect(longer.substring(caretIn(_text, caret, longer)), startsWith('ton'));
    expect(caretIn(_text, caret, '{"id": "shop"}'), 0);
    expect(caretIn('', 0, _text), 0);
    expect(caretIn(_text, caret, ''), 0);
  });
}
