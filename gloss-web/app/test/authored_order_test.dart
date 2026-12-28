import 'dart:convert';

import 'package:gloss_editor/logic/authored_source.dart';
import 'package:test/test.dart';

/// The names of a map can stand in an order that counts, such as the
/// variables of a script, where each one may use those above it.
void main() {
  Map<String, Object?> file(Map<String, String> vars, {int size = 1}) =>
      <String, Object?>{
        'note': 'mine',
        'script': <String, Object?>{'vars': vars, 'size': size},
      };

  /// What the file says after the model went from [before] to [after]. The
  /// model writes `glow` and `size`, whether the file has them or not.
  String edited(
    Map<String, Object?> source,
    Map<String, String> before,
    Map<String, String> after, {
    String glow = '',
  }) => AuthoredSource(
    jsonEncode(source),
    jsonEncode(<String, Object?>{...file(before), 'glow': ''}),
  ).encode(jsonEncode(<String, Object?>{...file(after), 'glow': glow}));

  List<String> names(String text) =>
      (((jsonDecode(text) as Map<String, Object?>)['script']!
                  as Map<String, Object?>)['vars']!
              as Map<String, Object?>)
          .keys
          .toList();

  const Map<String, String> three = <String, String>{
    'a': '1',
    'b': 'a + 1',
    'c': '2',
  };

  test('names that only change places are written in their new order', () {
    final String text = edited(file(three), three, <String, String>{
      'c': '2',
      'a': '1',
      'b': 'a + 1',
    });
    expect(names(text), <String>['c', 'a', 'b']);
    expect(text, contains('mine'));
    expect(text, isNot(contains('glow')));
  });

  test('another name stands where the old one stood', () {
    final String text = edited(file(three), three, <String, String>{
      'a': '1',
      'speed': 'a + 1',
      'c': '2',
    });
    expect(names(text), <String>['a', 'speed', 'c']);
    expect(
      names(
        edited(file(three), three, <String, String>{
          'first': '1',
          'b': 'a + 1',
          'c': '2',
        }),
      ),
      <String>['first', 'b', 'c'],
    );
  });

  test('a change elsewhere keeps the order that the author wrote', () {
    final Map<String, Object?> source = <String, Object?>{
      'script': <String, Object?>{'size': 1, 'vars': three},
      'note': 'mine',
    };
    final String text = edited(source, three, three, glow: 'red');
    expect((jsonDecode(text) as Map<String, Object?>).keys, <String>[
      'script',
      'note',
      'glow',
    ]);
    expect(
      ((jsonDecode(text) as Map<String, Object?>)['script']!
              as Map<String, Object?>)
          .keys,
      <String>['size', 'vars'],
    );
  });

  test('names that are back in their places give the bytes of the file', () {
    final String source = jsonEncode(file(three));
    final String canonical = jsonEncode(file(three));
    final AuthoredSource authored = AuthoredSource(source, canonical);
    authored.encode(
      jsonEncode(file(<String, String>{'b': 'a + 1', 'a': '1', 'c': '2'})),
    );
    expect(authored.encode(canonical), source);
  });
}
