import 'package:gloss_editor/property/json_path.dart';
import 'package:test/test.dart';

void main() {
  const Map<String, Object?> document = <String, Object?>{
    'title': 'Shop',
    'offset': <Object?>[0, 1.5, 2],
    'names': <String, Object?>{'minecraft:a.b': 'Dot', 'plain': null},
    'components': <Object?>[
      <String, Object?>{
        'id': 'a',
        'data': <String, Object?>{'text': 'One'},
      },
      <String, Object?>{'id': 'b'},
    ],
  };

  group('a path', () {
    test('reads what it names', () {
      expect(const JsonPath('components[0].data.text').read(document), 'One');
      expect(const JsonPath('offset[1]').read(document), 1.5);
      expect(const JsonPath('names["minecraft:a.b"]').read(document), 'Dot');
      expect(JsonPath.document.read(document), same(document));
    });

    test('answers null for a place that is not there', () {
      expect(const JsonPath('components[7].id').read(document), isNull);
      expect(const JsonPath('title.text').read(document), isNull);
    });

    test('keeps a written null apart from nothing', () {
      expect(const JsonPath('names.plain').exists(document), isTrue);
      expect(const JsonPath('names.other').exists(document), isFalse);
      expect(const JsonPath('offset[3]').exists(document), isFalse);
    });

    test('quotes a name with a dot, a bracket or a quote', () {
      for (final String name in <String>[
        'a.b',
        'a[0]',
        'say "hi"',
        r'c:\d',
        '',
      ]) {
        final JsonPath path = const JsonPath('names').key(name);
        expect(path.steps, <Object>['names', name], reason: path.text);
        expect(path.last, name);
        expect(path.parent, const JsonPath('names'));
      }
    });

    test('knows what lies inside it', () {
      const JsonPath list = JsonPath('components[1]');
      expect(list.contains(const JsonPath('components[1].id')), isTrue);
      expect(list.contains(const JsonPath('components[10].id')), isFalse);
      expect(list.contains(list), isTrue);
      expect(
        const JsonPath('components[1].id').from(list),
        const JsonPath('id'),
      );
      expect(list.from(const JsonPath('offset')), isNull);
      expect(list.join(const JsonPath('[0]')).text, 'components[1][0]');
    });
  });

  group('the place of a problem', () {
    test('has a sign for the document or none', () {
      expect(
        JsonPath.ofIssue(r'$.components[1].id', document),
        const JsonPath('components[1].id'),
      );
      expect(
        JsonPath.ofIssue('offset[1]', document),
        const JsonPath('offset[1]'),
      );
      expect(JsonPath.ofIssue(r'$', document), JsonPath.document);
    });

    test('finds a name with a dot, which the checks do not quote', () {
      expect(
        JsonPath.ofIssue(r'$.names.minecraft:a.b', document),
        const JsonPath('names["minecraft:a.b"]'),
      );
    });
  });

  group('a changed copy', () {
    test('leaves the document as it was', () {
      final Object? next = jsonWith(
        document,
        const JsonPath('components[0].data.text'),
        'Two',
      );
      expect(const JsonPath('components[0].data.text').read(next), 'Two');
      expect(const JsonPath('components[0].data.text').read(document), 'One');
      expect(
        const JsonPath('components[1]').read(next),
        same(const JsonPath('components[1]').read(document)),
      );
    });

    test('makes what is missing on the way', () {
      expect(
        jsonWith(document, const JsonPath('hitbox.size[0]'), 2),
        containsPair('hitbox', <String, Object?>{
          'size': <Object?>[2],
        }),
      );
    });

    test('is refused where something else stands on the way', () {
      expect(jsonWith(document, const JsonPath('title.text'), 'x'), isNull);
      expect(jsonWith(document, const JsonPath('offset[9]'), 1), isNull);
      expect(jsonWithout(document, const JsonPath('title[0]')), isNull);
    });

    test('drops a name or an entry', () {
      final Object? next = jsonWithout(document, const JsonPath('offset[0]'));
      expect(const JsonPath('offset').read(next), <Object?>[1.5, 2]);
      expect(
        jsonWithout(document, const JsonPath('names')),
        isNot(contains('names')),
      );
    });
  });
}
