import 'dart:convert';
import 'dart:io';

import 'package:gloss_editor/l10n/hui_localizations.dart';

import 'localization_catalog.dart';

const String _usage = '''
Usage: dart run tool/update_localizations.dart [--check | --merge]
  (no option)  writes the catalogs in their order with the locked words, and
               the install manifests
  --check      writes nothing and names what is missing, wrong or out of date
  --merge      also moves l10n/new/ into the catalogs and drops the sentences
               that the program does not say any more''';

void main(List<String> arguments) {
  final bool check = arguments.contains('--check');
  final bool merge = arguments.contains('--merge');
  if (arguments.length > 1 || arguments.length == 1 && !check && !merge) {
    stderr.writeln(_usage);
    exitCode = 64;
    return;
  }

  final Directory root = _findRoot();
  final LocalizationSource used = collectLocalizationSource(root);
  final LocalizationSource catalogs = catalogLocalizationSource(
    readLocalizationCatalog(File('${root.path}/l10n/en_US.json')),
    used,
  );
  final LocalizationSource all = merge
      ? used
      : joinLocalizationSources(catalogs, used);
  final Map<String, Map<String, Object?>> added = readNewTranslations(root);
  final Map<String, Map<String, String>> glossPreview =
      readGlossPreviewTranslations(root, used.previewMessages.keys.toSet());

  final List<String> errors = <String>[];
  final Map<File, String> files = <File, String>{};
  for (final String locale in localizationLocaleCodes) {
    final File file = File('${root.path}/l10n/$locale.json');
    if (!file.existsSync()) {
      errors.add('${file.path} is missing.');
      continue;
    }
    final LocalizationCatalog existing = readLocalizationCatalog(file);
    final LocalizationCatalog complete = completeLocalizationCatalog(
      existing,
      all,
      added,
      preview: glossPreview[locale],
    );
    errors.addAll(<String>[
      for (final String error in validateLocalizationCatalog(complete, all))
        '$locale: $error',
    ]);
    files[file] = encodeLocalizationCatalog(
      merge
          ? complete
          : completeLocalizationCatalog(
              existing,
              catalogs,
              const <String, Map<String, Object?>>{},
              preview: glossPreview[locale],
            ),
    );
    files[File('${root.path}/../web/web/manifests/$locale.webmanifest')] =
        _encodeInstallManifest(locale, complete);
  }
  errors.addAll(_strangers(Directory('${root.path}/l10n'), '.json'));
  errors.addAll(
    _strangers(Directory('${root.path}/../web/web/manifests'), '.webmanifest'),
  );
  if (check) {
    for (final MapEntry<File, String> file in files.entries) {
      if (!file.key.existsSync() || file.key.readAsStringSync() != file.value) {
        errors.add('${file.key.path} needs regeneration.');
      }
    }
  }
  if (errors.isNotEmpty) {
    stderr.writeln('Localization is not complete:');
    for (final String error in errors) {
      stderr.writeln('  $error');
    }
    exitCode = 1;
    return;
  }

  if (!check) {
    for (final MapEntry<File, String> file in files.entries) {
      file.key.writeAsStringSync(file.value);
    }
  }
  if (merge) {
    final Directory folder = Directory('${root.path}/$newTranslationsFolder');
    if (folder.existsSync()) folder.deleteSync(recursive: true);
  }
  stdout.writeln(
    '${check ? 'Validated' : 'Wrote'} ${localizationLocaleCodes.length} '
    'catalogs and install manifests (${all.messages.length} messages, '
    '${all.contexts.length} contexts, '
    '${all.plurals.length} plurals, '
    '${all.previewMessages.length} preview messages).',
  );
}

/// [catalog] with every sentence of [source]. What neither the catalog nor
/// [added] translates is left out, so that the validation names it.
LocalizationCatalog completeLocalizationCatalog(
  LocalizationCatalog catalog,
  LocalizationSource source,
  Map<String, Map<String, Object?>> added, {
  Map<String, String>? preview,
}) {
  final String locale = catalog.locale;
  final bool english = locale == 'en_US';
  Map<String, String> texts(
    Map<String, String> wanted,
    Map<String, String> existing,
  ) => <String, String>{
    for (final MapEntry<String, String> text in wanted.entries)
      text.key: ?(english
          ? text.value
          : existing[text.key] ?? added[text.key]?[locale] as String?),
  };

  Map<String, String>? forms(MapEntry<String, Map<String, String>> plural) {
    if (english) {
      return <String, String>{
        for (final String form in localizationPluralForms[locale]!)
          form: plural.value[form] ?? plural.value['other']!,
      };
    }
    final Object? fresh = added[plural.key]?[locale];
    return catalog.plurals[plural.key] ??
        (fresh == null
            ? null
            : (fresh as Map<String, Object?>).cast<String, String>());
  }

  return applyLockedLocalizationGlossary(
    LocalizationCatalog(
      locale: locale,
      messages: texts(source.messages, catalog.messages),
      contexts: texts(source.contexts, catalog.contexts),
      plurals: <String, Map<String, String>>{
        for (final MapEntry<String, Map<String, String>> plural
            in source.plurals.entries)
          plural.key: ?forms(plural),
      },
      previewMessages: <String, String>{
        for (final MapEntry<String, String> text
            in source.previewMessages.entries)
          text.key: ?(english
              ? text.value
              : preview?[text.key] ?? catalog.previewMessages[text.key]),
      },
    ),
    source,
  );
}

Iterable<String> _strangers(Directory folder, String extension) => folder
    .listSync()
    .whereType<File>()
    .where(
      (File file) =>
          file.path.endsWith(extension) &&
          !localizationLocaleCodes.contains(
            file.uri.pathSegments.last.replaceFirst(extension, ''),
          ),
    )
    .map((File file) => '${file.path} belongs to no locale.');

/// The ground of the dark page, as `--ground` in page.css has it.
const String _ground = '#1b1c1f';

String _encodeInstallManifest(String locale, LocalizationCatalog catalog) {
  final HuiLocale metadata = huiLocale(locale);
  final Map<String, Object> manifest = <String, Object>{
    'name': catalog.messages[huiDocumentTitleSource] ?? huiDocumentTitleSource,
    'short_name': 'Gloss',
    'description':
        catalog.messages[huiDocumentDescriptionSource] ??
        huiDocumentDescriptionSource,
    'lang': metadata.htmlLanguage,
    'dir': metadata.rightToLeft ? 'rtl' : 'ltr',
    'start_url': '/',
    'display': 'standalone',
    'background_color': _ground,
    'theme_color': _ground,
    'icons': <Map<String, String>>[
      for (final String size in const <String>['192x192', '512x512'])
        <String, String>{
          'src': '../assets/brand/icon-$size.png',
          'sizes': size,
          'type': 'image/png',
        },
    ],
  };
  return '${const JsonEncoder.withIndent('  ').convert(manifest)}\n';
}

Map<String, Map<String, String>> readGlossPreviewTranslations(
  Directory root,
  Set<String> requiredKeys,
) {
  final Directory languageDirectory = Directory(
    '${Platform.environment['GLOSS_REPOSITORY'] ?? '${root.path}/../..'}/src/main/resources/languages',
  );
  if (!languageDirectory.existsSync()) return <String, Map<String, String>>{};
  final Map<String, Map<String, String>> locales =
      <String, Map<String, String>>{};
  for (final String locale in localizationLocaleCodes.skip(1)) {
    final File file = File('${languageDirectory.path}/$locale.toml');
    if (!file.existsSync()) continue;
    final Map<String, String> flattened = _readPreviewToml(file);
    final Map<String, String> preview = <String, String>{
      for (final String key in requiredKeys)
        if (flattened.containsKey(key)) key: flattened[key]!,
    };
    if (preview.keys.toSet().containsAll(requiredKeys) &&
        requiredKeys.containsAll(preview.keys)) {
      locales[locale] = preview;
    }
  }
  return locales;
}

// Gloss generates bare TOML table/key names and JSON-compatible quoted
// strings. Read only its preview tables and fail on unsupported syntax so a
// catalog-format change cannot silently disable the plugin contract check.
Map<String, String> _readPreviewToml(File file) {
  final RegExp tablePattern = RegExp(r'^\[([A-Za-z0-9_.-]+)\]$');
  final RegExp valuePattern = RegExp(
    r'^([A-Za-z0-9_-]+)\s*=\s*("(?:\\.|[^"\\])*")\s*$',
  );
  final Map<String, String> values = <String, String>{};
  String table = '';
  for (final String rawLine in file.readAsLinesSync()) {
    final String line = rawLine.trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    final RegExpMatch? tableMatch = tablePattern.firstMatch(line);
    if (tableMatch != null) {
      table = tableMatch.group(1)!;
      continue;
    }
    if (!table.startsWith('gloss.preview.')) continue;
    final RegExpMatch? valueMatch = valuePattern.firstMatch(line);
    if (valueMatch == null) {
      throw FormatException(
        'Unsupported preview catalog syntax in ${file.path}',
      );
    }
    values['$table.${valueMatch.group(1)!}'] =
        jsonDecode(valueMatch.group(2)!) as String;
  }
  return values;
}

Directory _findRoot() {
  Directory current = Directory.current.absolute;
  while (true) {
    if (File('${current.path}/pubspec.yaml').existsSync() &&
        Directory('${current.path}/lib').existsSync()) {
      return current;
    }
    if (current.parent.path == current.path) {
      throw StateError('Run this tool from inside gloss-web/app.');
    }
    current = current.parent;
  }
}
