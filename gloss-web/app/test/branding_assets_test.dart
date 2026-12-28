import 'dart:convert';
import 'dart:io';

import 'package:gloss_editor/l10n/hui_locale_preferences.dart';
import 'package:gloss_editor/l10n/hui_localizations.dart';
import 'package:test/test.dart';

import 'support/memory_host.dart';

const String _web = '../web/web';

String _read(String path) => File(path).readAsStringSync();

void main() {
  test('the head names Gloss and links its icons', () {
    final String index = _read('$_web/index.html');
    expect(RegExp(r'<title>').allMatches(index), hasLength(1));
    expect(RegExp(r'<meta name="description"').allMatches(index), hasLength(1));
    expect(index, contains('<title>$huiDocumentTitleSource</title>'));
    expect(index, contains('content="$huiDocumentDescriptionSource"'));

    const List<String> linked = <String>[
      'assets/brand/favicon-16x16.png',
      'assets/brand/favicon-32x32.png',
      'assets/brand/apple-touch-icon.png',
      'favicon.ico',
    ];
    for (final String asset in linked) {
      expect(index, contains('"$asset"'));
    }
    // A shared link needs the whole address of its picture.
    expect(
      index,
      contains('"https://gloss.volmitsoftware.com/assets/brand/preview.jpg"'),
    );
    for (final String asset in <String>[
      ...linked,
      'assets/brand/preview.jpg',
      'assets/brand/icon-192x192.png',
      'assets/brand/icon-512x512.png',
      'assets/brand/logo.png',
    ]) {
      expect(File('$_web/$asset').lengthSync(), greaterThan(0), reason: asset);
    }
  });

  test('every path of the page works from disk', () {
    final Iterable<String> paths = RegExp(r'(?:src|href)="([^"]+)"')
        .allMatches(_read('$_web/index.html'))
        .map((RegExpMatch m) => m.group(1)!);
    expect(paths, isNotEmpty);
    expect(
      paths.where((String path) => path.startsWith('/') || path.contains(':')),
      isEmpty,
    );
  });

  test('the first paint takes the stored theme and language', () {
    final String boot = _read('$_web/boot.js');
    expect(boot, contains("read('gloss.theme')"));
    expect(boot, contains("read('$huiLocaleStorageKey')"));
    expect(boot, contains("'manifests/' + locale.code + '.webmanifest'"));
    // The list comes from hui_localizations.dart when the site is built.
    expect(boot, contains('[/* locales */]'));
  });

  test('every locale has matching install metadata and Gloss icons', () {
    final List<String> manifests =
        Directory('$_web/manifests')
            .listSync()
            .whereType<File>()
            .map((File file) => file.uri.pathSegments.last)
            .toList()
          ..sort();
    expect(
      manifests,
      huiSupportedLocales
          .map((HuiLocale locale) => '${locale.code}.webmanifest')
          .toList()
        ..sort(),
    );

    for (final HuiLocale locale in huiSupportedLocales) {
      final Map<String, Object?> catalog =
          jsonDecode(_read('l10n/${locale.code}.json')) as Map<String, Object?>;
      final Map<String, Object?> messages =
          catalog['messages']! as Map<String, Object?>;
      final Map<String, Object?> manifest = jsonDecode(
        _read('$_web/${huiLocaleManifestPath(locale.code)}'),
      ) as Map<String, Object?>;
      expect(
        manifest,
        allOf(
          containsPair('name', messages[huiDocumentTitleSource]),
          containsPair('description', messages[huiDocumentDescriptionSource]),
          containsPair('short_name', 'Gloss'),
          containsPair('lang', locale.htmlLanguage),
          containsPair('dir', locale.rightToLeft ? 'rtl' : 'ltr'),
          containsPair('start_url', '/'),
        ),
        reason: locale.code,
      );
      expect(
        jsonEncode(manifest['icons']),
        allOf(contains('icon-192x192.png'), contains('icon-512x512.png')),
        reason: locale.code,
      );
    }
  });

  test('a change of language tells the document everything it shows', () {
    final MemoryPage page = MemoryPage();
    stampHuiLocaleDocument(page, 'he-IL', dark: true);
    expect(page.stamped, (
      locale: huiLocale('he_IL'),
      title: huiDocumentTitleSource,
      description: huiDocumentDescriptionSource,
      manifestPath: 'manifests/he_IL.webmanifest',
      dark: true,
    ));
  });
}
