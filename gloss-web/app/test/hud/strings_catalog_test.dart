import 'package:gloss_editor/logic/gloss_text.dart';
import 'package:gloss_editor/logic/text/strings_catalog.dart';
import 'package:gloss_editor/model/gloss_strings.dart';
import 'package:test/test.dart';

GlossStringsDoc _doc(
  String locale,
  String fallback,
  Map<String, String> entries,
) => GlossStringsDoc(locale: locale, fallback: fallback, entries: entries);

final StringsCatalog _shop = StringsCatalog.of(<GlossStringsDoc>[
  _doc('en_US', '', const <String, String>{
    'shop.title': 'Shop',
    'shop.buy': 'Buy {item} for {price}',
    'hud.only.en': 'English',
  }),
  _doc('de_DE', 'fr_FR', const <String, String>{'shop.title': 'Laden'}),
  _doc('fr_FR', '', const <String, String>{
    'shop.buy': 'Achete {item} pour {price}',
  }),
]);

/// The same cases as `StringsCatalogTest` of the plugin.
void main() {
  test('the entry of the own locale wins', () {
    expect(_shop.resolve('de_DE', 'shop.title'), 'Laden');
  });

  test('a missing entry comes from the fallback, then from English', () {
    expect(_shop.resolve('de_DE', 'shop.buy'), 'Achete {item} pour {price}');
    expect(_shop.resolve('de_DE', 'hud.only.en'), 'English');
  });

  test('an unknown locale reads English, an unknown key has no text', () {
    expect(_shop.resolve('ja_JP', 'shop.title'), 'Shop');
    expect(_shop.resolve('de_DE', 'shop.missing'), isNull);
  });

  test('fallbacks in a circle end at English', () {
    final StringsCatalog circle = StringsCatalog.of(<GlossStringsDoc>[
      _doc('en_US', '', const <String, String>{'a': 'A'}),
      _doc('de_DE', 'fr_FR', const <String, String>{}),
      _doc('fr_FR', 'de_DE', const <String, String>{}),
    ]);
    expect(circle.resolve('de_DE', 'a'), 'A');
    expect(circle.resolve('de_DE', 'b'), isNull);
  });

  test('arguments fill the placeholders in their order', () {
    expect(
      StringsCatalog.bind('Buy {item} for {price}', <Object?>[
        'Iron Ore',
        12.0,
      ]),
      'Buy Iron Ore for 12',
    );
    expect(
      StringsCatalog.bind('{a} {b} {a} {c}', <Object?>['1', '2']),
      '1 2 1 {c}',
    );
    expect(
      StringsCatalog.bind('Buy {item} for {price}', const <Object?>[]),
      'Buy {item} for {price}',
    );
  });

  test('an argument brings no colours', () {
    expect(
      StringsCatalog.bind('Buy {item} for {price}', <Object?>[
        '&cIron Ore',
        '§a12',
      ]),
      'Buy Iron Ore for 12',
    );
  });

  test('a locale is written as language_COUNTRY', () {
    expect(StringsCatalog.canonicalLocale('DE-de'), 'de_DE');
    expect(StringsCatalog.canonicalLocale('en_us'), 'en_US');
    expect(StringsCatalog.canonicalLocale('german'), isNull);
  });

  group('lang() in a text', () {
    String shown(String raw, {String locale = 'de_DE'}) => renderGlossLine(
      raw,
      expressionSamples: GlossTextExpressionSamples(
        strings: GlossStrings(
          _shop,
          locale: locale,
          messages: (String key, List<Object?> args) =>
              key == 'gloss.known' ? 'Known ${args.length}' : null,
        ),
      ),
    ).renderedText;

    test('reads the locale of the player', () {
      expect(shown("{{ lang('shop.title') }}"), 'Laden');
      expect(shown("{{ lang('shop.title') }}", locale: 'en_US'), 'Shop');
    });

    test('fills the values', () {
      expect(
        shown("{{ lang('shop.buy', 'Iron Ore', 12) }}"),
        'Achete Iron Ore pour 12',
      );
    });

    test('falls back to the messages of the plugin, then to the key', () {
      expect(shown("{{ lang('gloss.known', 1) }}"), 'Known 1');
      expect(shown("{{ lang('shop.missing') }}"), 'shop.missing');
    });

    test('without a key it is a fault', () {
      expect(shown('{{ lang() }}'), '{{ lang() }}');
      expect(shown('{{ lang(1) }}'), '{{ lang(1) }}');
    });
  });
}
