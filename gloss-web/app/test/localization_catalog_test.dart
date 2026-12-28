import 'dart:io';

import 'package:test/test.dart';

import '../tool/localization_catalog.dart';
import '../tool/semantic_audit_glossary.dart';
import '../tool/update_localizations.dart' as updater;

void main() {
  final Directory root = Directory.current.absolute;
  late LocalizationSource used, source;

  setUpAll(() {
    used = collectLocalizationSource(root);
    source = joinLocalizationSources(
      catalogLocalizationSource(
        readLocalizationCatalog(File('${root.path}/l10n/en_US.json')),
        used,
      ),
      used,
    );
  });

  test('every sentence of the program is translated in every locale', () {
    final Map<String, Map<String, Object?>> added = readNewTranslations(root);
    for (final String locale in localizationLocaleCodes) {
      final LocalizationCatalog catalog = readLocalizationCatalog(
        File('${root.path}/l10n/$locale.json'),
      );
      expect(catalog.locale, locale);
      expect(
        validateLocalizationCatalog(
          updater.completeLocalizationCatalog(catalog, source, added),
          source,
        ),
        isEmpty,
        reason: locale,
      );
    }
  });

  test('no sentence of the program has an em dash', () {
    expect(<String>[
      for (final String sentence in <String>[
        ...used.messages.keys,
        ...used.contexts.values,
        for (final Map<String, String> forms in used.plurals.values)
          ...forms.values,
        ...used.previewMessages.values,
      ])
        if (sentence.contains('\u2014')) sentence,
    ], isEmpty);
  });

  test('new sentences join the catalogs and unused ones leave them', () {
    const LocalizationSource now = LocalizationSource(
      messages: <String, String>{'Kept': 'Kept', 'New': 'New'},
      contexts: <String, String>{},
      plurals: <String, Map<String, String>>{
        'new.count': <String, String>{
          'one': '{count} new',
          'other': '{count} new',
        },
      },
      previewMessages: <String, String>{},
    );
    LocalizationCatalog catalog(String locale, String kept) =>
        LocalizationCatalog(
          locale: locale,
          messages: <String, String>{'Kept': kept, 'Dropped': 'x'},
          contexts: const <String, String>{},
          plurals: const <String, Map<String, String>>{},
          previewMessages: const <String, String>{},
        );
    const Map<String, Map<String, Object?>> added =
        <String, Map<String, Object?>>{
          'New': <String, Object?>{'de_DE': 'Neu'},
          'new.count': <String, Object?>{
            'de_DE': <String, Object?>{
              'one': '{count} neues',
              'other': '{count} neue',
            },
          },
        };

    final LocalizationCatalog german = updater.completeLocalizationCatalog(
      catalog('de_DE', 'Behalten'),
      now,
      added,
    );
    expect(german.messages, <String, String>{'Kept': 'Behalten', 'New': 'Neu'});
    expect(german.plurals['new.count']!['other'], '{count} neue');
    expect(validateLocalizationCatalog(german, now), isEmpty);

    final LocalizationCatalog french = updater.completeLocalizationCatalog(
      catalog('fr_FR', 'Gardé'),
      now,
      added,
    );
    expect(french.messages, <String, String>{'Kept': 'Gardé'});
    expect(
      validateLocalizationCatalog(french, now),
      containsAll(<Matcher>[contains('New'), contains('new.count')]),
    );

    final LocalizationCatalog english = updater.completeLocalizationCatalog(
      catalog('en_US', 'Kept'),
      now,
      added,
    );
    expect(english.messages['New'], 'New');
    expect(english.plurals['new.count']!['one'], '{count} new');
  });

  test('Gloss preview contract has exactly 55 translated keys', () {
    expect(source.previewMessages, hasLength(55));
    expect(
      source.previewMessages.keys,
      contains('gloss.preview.theme.title.furnace'),
    );
    expect(
      source.previewMessages.keys,
      contains('gloss.preview.state.smelting_item'),
    );
  });

  test('numeric limits are not pathological character repetition', () {
    final LocalizationCatalog catalog = readLocalizationCatalog(
      File('${root.path}/l10n/en_US.json'),
    );
    catalog.messages['1 through 100000000.'] = '1 through 100000000.';
    expect(
      validateLocalizationCatalog(
        catalog,
        source,
      ).where((String error) => error.contains('pathological repetition')),
      isEmpty,
    );
    catalog.messages['1 through 100000000.'] = 'aaaaaaaa';
    expect(
      validateLocalizationCatalog(catalog, source),
      contains(contains('pathological repetition')),
    );
  });

  test('semantic audit corrections remain complete and locked', () {
    for (final MapEntry<String, Map<String, String>> localeEntry
        in semanticAuditGlossary.entries) {
      final LocalizationCatalog catalog = readLocalizationCatalog(
        File('${root.path}/l10n/${localeEntry.key}.json'),
      );
      for (final MapEntry<String, String> messageEntry
          in localeEntry.value.entries) {
        expect(source.messages, contains(messageEntry.key));
        expect(
          catalog.messages[messageEntry.key],
          messageEntry.value,
          reason: '${localeEntry.key}: ${messageEntry.key}',
        );
      }

      final MapEntry<String, String> first = localeEntry.value.entries.first;
      catalog.messages[first.key] = '${first.value} drift';
      expect(
        validateLocalizationCatalog(catalog, source),
        contains(contains('semantic audit glossary')),
        reason: localeEntry.key,
      );
    }

    final Map<String, String> simplifiedChinese =
        semanticAuditGlossary['zh_CN']!;
    final String protocolRange = simplifiedChinese.entries.firstWhere((
      MapEntry<String, String> entry,
    ) {
      return entry.key.startsWith('"{trimmed}" can never resolve');
    }).value;
    expect(protocolRange, contains('A-Z'));
    expect(protocolRange, isNot(contains('A–Z')));
    final String numericRange = simplifiedChinese.entries.firstWhere((
      MapEntry<String, String> entry,
    ) {
      return entry.key.startsWith(
        'Upper bound on the number of display models',
      );
    }).value;
    expect(numericRange, contains('1-5'));
    expect(numericRange, isNot(contains('1–5')));
  });

  test('preview messages match the parent Gloss runtime catalogs', () {
    final Map<String, Map<String, String>> runtime = updater
        .readGlossPreviewTranslations(
          root,
          source.previewMessages.keys.toSet(),
        );
    expect(runtime, isNotEmpty, reason: 'Missing Gloss runtime catalogs');
    for (final String locale in localizationLocaleCodes.skip(1)) {
      expect(runtime, contains(locale));
      final LocalizationCatalog catalog = readLocalizationCatalog(
        File('${root.path}/l10n/$locale.json'),
      );
      expect(catalog.previewMessages, runtime[locale], reason: locale);
    }
  });

  test('every locale has exactly its required plural forms', () {
    expect(source.plurals, contains('validation.integration_metrics'));
    expect(
      source.plurals,
      contains('validation.real_drop_script.variable_count'),
    );
    expect(localizationPluralForms['he_IL'], <String>['one', 'two', 'other']);
    for (final String locale in localizationLocaleCodes) {
      final LocalizationCatalog catalog = readLocalizationCatalog(
        File('${root.path}/l10n/$locale.json'),
      );
      for (final Map<String, String> forms in catalog.plurals.values) {
        expect(
          forms.keys.toSet(),
          localizationPluralForms[locale]!.toSet(),
          reason: locale,
        );
      }
    }

    final LocalizationCatalog hebrew = readLocalizationCatalog(
      File('${root.path}/l10n/he_IL.json'),
    );
    hebrew.plurals.values.first['many'] = 'אסור';
    expect(
      validateLocalizationCatalog(hebrew, source),
      contains(contains('has extra many')),
    );
  });

  test('validator rejects placeholder, token, and delimiter drift', () {
    final String placeholderKey = source.messages.keys.firstWhere(
      (String key) => localizationPlaceholders(key).isNotEmpty,
    );
    LocalizationCatalog catalog = readLocalizationCatalog(
      File('${root.path}/l10n/en_US.json'),
    );
    final String placeholder = RegExp(r'\{[a-z][a-zA-Z0-9_]*\}')
        .firstMatch(placeholderKey)!
        .group(0)!;
    catalog.messages[placeholderKey] = placeholderKey.replaceFirst(
      placeholder,
      '',
    );
    expect(
      validateLocalizationCatalog(catalog, source),
      contains(contains('different placeholders')),
    );

    const String tokenKey = 'Pick a material such as diamond_sword';
    catalog = readLocalizationCatalog(File('${root.path}/l10n/en_US.json'));
    catalog.messages[tokenKey] = 'Pick a material such as gold_sword';
    expect(
      validateLocalizationCatalog(catalog, source),
      contains(contains('changed a protocol or code token')),
    );

    catalog = readLocalizationCatalog(File('${root.path}/l10n/en_US.json'));
    catalog.messages['Gloss Editor'] = 'Glanz Editor';
    expect(
      validateLocalizationCatalog(catalog, source),
      contains(contains('changed a protocol or code token')),
    );

    catalog = readLocalizationCatalog(File('${root.path}/l10n/en_US.json'));
    catalog.messages['Copy JSON'] = 'Copy Jason';
    expect(
      validateLocalizationCatalog(catalog, source),
      contains(contains('changed a protocol or code token')),
    );

    final String platformKey = source.messages.keys.firstWhere(
      (String key) => key.contains('Paper teleport path'),
    );
    catalog = readLocalizationCatalog(File('${root.path}/l10n/en_US.json'));
    catalog.messages[platformKey] = platformKey.replaceFirst('Paper', 'Papier');
    expect(
      validateLocalizationCatalog(catalog, source),
      contains(contains('changed a protocol or code token')),
    );

    const String acceptedValuesKey =
        'Accepted values: center, left, right. Omitted, this is center.';
    catalog = readLocalizationCatalog(File('${root.path}/l10n/en_US.json'));
    catalog.messages[acceptedValuesKey] = acceptedValuesKey.replaceAll(
      'center',
      'middle',
    );
    expect(
      validateLocalizationCatalog(catalog, source),
      contains(contains('changed a contextual code identifier')),
    );

    final String dropScriptKey = source.messages.keys.firstWhere(
      (String key) => key.contains('DROP_SCRIPT_FORMAT.md'),
    );
    catalog = readLocalizationCatalog(File('${root.path}/l10n/en_US.json'));
    catalog.messages[dropScriptKey] = dropScriptKey.replaceFirst(
      'impactSpeed',
      'impactVelocity',
    );
    expect(
      validateLocalizationCatalog(catalog, source),
      contains(contains('changed a contextual code identifier')),
    );

    final String functionKey = source.messages.keys.firstWhere(
      (String key) => key.contains('Functions: clamp, lerp'),
    );
    catalog = readLocalizationCatalog(File('${root.path}/l10n/en_US.json'));
    catalog.messages[functionKey] = functionKey.replaceFirst('clamp', 'limit');
    expect(
      validateLocalizationCatalog(catalog, source),
      contains(contains('changed a contextual code identifier')),
    );

    final String delimiterKey = source.messages.keys.firstWhere(
      (String key) => key.contains('['),
    );
    catalog = readLocalizationCatalog(File('${root.path}/l10n/en_US.json'));
    catalog.messages[delimiterKey] = delimiterKey.replaceFirst('[', '');
    expect(
      validateLocalizationCatalog(catalog, source),
      contains(contains('changed structural delimiters')),
    );
  });

  test('validation and format errors are localization source messages', () {
    expect(source.messages, contains('Expected a JSON object'));
    expect(source.messages, contains('Missing type'));
    for (final String sentence in <String>[
      'The value is missing',
      'Fix the preset catalog and reopen this document before editing.',
      'This workspace was written by a newer editor and was left untouched.',
      'Expected a world-panel object.',
      'PlaceholderAPI: current health points.',
      'The value until an action sets another one.',
      'Optional parent preset name in this collection.',
      'Tray color',
    ]) {
      expect(source.messages, contains(sentence));
    }
    expect(
      source.messages,
      contains('Correct the expression syntax, function, variable, or type.'),
    );
    expect(source.messages, contains('The workspace state is unreadable.'));
    expect(
      source.messages,
      contains(
        'This workspace changed in another browser tab. Export this tab before reloading to choose which version to keep.',
      ),
    );
    expect(
      source.messages,
      contains('The stored image library was unreadable and was ignored.'),
    );
    expect(
      source.messages,
      contains(
        'IndexedDB could not be opened. Existing localStorage data was left '
        'untouched.',
      ),
    );
    expect(
      source.messages,
      contains('Panel metadata was unreadable and defaults are being shown.'),
    );
    expect(source.messages, contains('The relay did not answer.'));
    expect(source.messages, contains('delete {id}'));
    // A link label, read from lib/config/links.dart.
    expect(source.messages, contains('Documentation'));
    expect(
      source.messages,
      contains('namespace:id, or a bare id searched across namespaces'),
    );
    expect(source.messages, contains('Occupied inventory slots'));
    expect(source.messages, contains('The editor link is malformed.'));
    expect(source.messages, contains('That file is not valid JSON.'));
    expect(source.messages, contains('Not valid JSON.'));
    expect(source.messages, contains('Unknown variable: {name}'));
    expect(
      source.messages,
      contains(
        '{name} references provider namespace "{prefix}", which nothing '
        'currently cataloged publishes. It may be supplied by another plugin '
        'at runtime, or it may be a typo.',
      ),
    );
    expect(source.plurals, contains('workspace.repaired_entries.count'));
    expect(source.plurals, contains('workspace.legacy_damaged.count'));
    expect(
      source.messages,
      contains('Navigation mode "{mode}" is not recognized'),
    );
    expect(
      source.messages,
      contains('Push and replace navigation require a target menu'),
    );
  });

  test('contextual labels keep distinct stable ids', () {
    expect(source.contexts['field.pitch.sound'], 'Pitch');
    expect(source.contexts['field.pitch.orientation'], 'Pitch');
    expect(source.contexts['action.open'], 'Open');
    expect(source.contexts['sound_category.master'], 'Master');
    expect(source.contexts['sound_category.block'], 'Blocks');
    expect(source.contexts['sound_category.player'], 'Players');
  });

  test('validator rejects known Minecraft and UI false friends', () {
    final LocalizationCatalog catalog = readLocalizationCatalog(
      File('${root.path}/l10n/de_DE.json'),
    );
    catalog.messages['Blocks the icon leans toward the viewer while hovered.'] =
        'Blockiert das Symbol beim Schweben.';
    catalog.messages['Ticks required to finish the current smelt.'] =
        'Zecken, bis der Ofen riecht.';
    catalog.messages['Custom item'] = 'Benutzerdefinierter Artikel';
    catalog.messages['Scoreboard'] = 'Anzeigetafel';
    catalog.messages['Tab list'] = 'Spielerliste';
    catalog.messages['Menu'] = 'Speisekarte';
    catalog.messages['Panel'] = 'Schild';
    catalog.messages['Billboard'] = 'Werbetafel';
    catalog.messages['Yaw'] = 'Jaaa';
    catalog.messages['Roll'] = 'Rolle';
    catalog.messages['Scale'] = 'Umfang';
    catalog.messages['Offset'] = 'Ausgleich';
    catalog.messages['Light'] = 'Leicht';
    catalog.messages['Light level'] = 'Leichtigkeit';
    catalog.messages['Line'] = 'Leine';
    catalog.messages['Right'] = 'Correct';
    catalog.messages['Furnace'] = 'Backofen';
    catalog.messages['Chest'] = 'Brust';
    catalog.messages['Ender chest'] = 'Endkiste';
    catalog.plurals['duration.tick_count'] = <String, String>{
      'one': '{count} Zecke',
      'other': '{count} Zecken',
    };
    catalog.contexts['action.open'] = 'Offen';
    catalog.contexts['field.pitch.sound'] = 'Neigung';
    catalog.contexts['sound_category.block'] = 'Bausteine';
    final List<String> errors = validateLocalizationCatalog(catalog, source);
    expect(errors, contains(contains('Minecraft game ticks')));
    expect(
      errors,
      contains(contains('plurals["duration.tick_count"].one mistranslates')),
    );
    expect(errors, contains(contains('pointer or gaze hover')));
    expect(errors, contains(contains('distance unit')));
    expect(errors, contains(contains('furnace smelting')));
    expect(errors, contains(contains('custom items')));
    expect(errors, contains(contains('messages["Scoreboard"] must be')));
    expect(errors, contains(contains('messages["Tab list"] must be')));
    expect(errors, contains(contains('messages["Menu"] must be')));
    expect(errors, contains(contains('messages["Panel"] must be')));
    expect(errors, contains(contains('messages["Billboard"] must be')));
    expect(errors, contains(contains('messages["Yaw"] must be')));
    expect(errors, contains(contains('messages["Roll"] must be')));
    expect(errors, contains(contains('messages["Scale"] must be')));
    expect(errors, contains(contains('messages["Offset"] must be')));
    expect(errors, contains(contains('messages["Light"] must be')));
    expect(errors, contains(contains('messages["Light level"] must be')));
    expect(errors, contains(contains('messages["Line"] must be')));
    expect(errors, contains(contains('messages["Right"] must be')));
    expect(errors, contains(contains('messages["Ender chest"] must be')));
    expect(
      errors,
      contains(contains('messages["Furnace"] must match the Gloss runtime')),
    );
    expect(
      errors,
      contains(contains('messages["Chest"] must match the Gloss runtime')),
    );
    expect(errors, contains(contains('contexts["action.open"] must be')));
    expect(errors, contains(contains('contexts["field.pitch.sound"] must be')));
    expect(
      errors,
      contains(contains('contexts["sound_category.block"] must be')),
    );

    final LocalizationCatalog artifactCatalog = readLocalizationCatalog(
      File('${root.path}/l10n/de_DE.json'),
    );
    artifactCatalog.messages['Defines the type of item displayed.'] =
        'In-game in-game item';
    artifactCatalog.messages['Copy JSON'] = 'Wort, Wort, Wort';
    final List<String> artifactErrors = validateLocalizationCatalog(
      artifactCatalog,
      source,
    );
    expect(
      artifactErrors,
      contains(contains('contains an untranslated domain marker')),
    );
    expect(
      artifactErrors,
      contains(contains('contains a doubled domain marker')),
    );
    expect(
      artifactErrors,
      contains(contains('contains pathological repetition')),
    );

    final LocalizationCatalog portuguese = readLocalizationCatalog(
      File('${root.path}/l10n/pt_PT.json'),
    );
    portuguese.messages['Roll'] = 'Rolagem';
    expect(
      validateLocalizationCatalog(portuguese, source),
      contains(contains('messages["Roll"] must be "Rolamento"')),
    );

    final LocalizationCatalog japanese = readLocalizationCatalog(
      File('${root.path}/l10n/ja-JP.json'),
    );
    japanese.messages['Play'] = '遊ぶ';
    final List<String> japaneseErrors = validateLocalizationCatalog(
      japanese,
      source,
    );
    expect(japaneseErrors, contains(contains('messages["Play"] must be "再生"')));

    final LocalizationCatalog simplifiedChinese = readLocalizationCatalog(
      File('${root.path}/l10n/zh_CN.json'),
    );
    simplifiedChinese.messages['Action'] = '行动';
    expect(
      validateLocalizationCatalog(simplifiedChinese, source),
      contains(contains('messages["Action"] must be "操作"')),
    );

    final LocalizationCatalog hebrew = readLocalizationCatalog(
      File('${root.path}/l10n/he_IL.json'),
    );
    hebrew.messages['Clear'] = 'ברור';
    expect(
      validateLocalizationCatalog(hebrew, source),
      contains(contains('messages["Clear"] must be "נקה"')),
    );
  });

  test('source and translations preserve intentional edge whitespace', () {
    final List<String> edgeWhitespaceKeys = source.messages.keys
        .where((String key) => key.trim() != key)
        .toList();
    expect(edgeWhitespaceKeys, isNotEmpty);
    for (final String locale in localizationLocaleCodes) {
      final LocalizationCatalog catalog = readLocalizationCatalog(
        File('${root.path}/l10n/$locale.json'),
      );
      for (final String key in edgeWhitespaceKeys) {
        final String translated = catalog.messages[key]!;
        expect(
          _leadingWhitespace(translated),
          _leadingWhitespace(key),
          reason: '$locale: $key',
        );
        expect(
          _trailingWhitespace(translated),
          _trailingWhitespace(key),
          reason: '$locale: $key',
        );
      }
    }
  });

  test('validator rejects complete and partial English fallback', () {
    LocalizationCatalog catalog = readLocalizationCatalog(
      File('${root.path}/l10n/de_DE.json'),
    );
    const String fullKey =
        'This workspace changed in another browser tab. Export this tab before reloading to choose which version to keep.';
    catalog.messages[fullKey] = fullKey;
    expect(
      validateLocalizationCatalog(catalog, source),
      contains(contains('retains untranslated English prose')),
    );

    catalog = readLocalizationCatalog(File('${root.path}/l10n/de_DE.json'));
    const String partialKey =
        'Blocks the icon leans toward the viewer while hovered.';
    catalog.messages[partialKey] =
        'Abstand: the icon leans toward the viewer while hovered.';
    expect(
      validateLocalizationCatalog(catalog, source),
      contains(contains('retains a long untranslated English fragment')),
    );

    catalog = readLocalizationCatalog(File('${root.path}/l10n/de_DE.json'));
    catalog.messages['Color'] = 'Color';
    expect(
      validateLocalizationCatalog(catalog, source),
      contains(contains('without an allowlist entry')),
    );

    catalog = readLocalizationCatalog(File('${root.path}/l10n/de_DE.json'));
    catalog.messages['Scoreboard'] = 'Scoreboard';
    final List<String> allowedCognateErrors =
        validateLocalizationCatalog(catalog, source).where((String error) {
          return error.contains(
            'messages["Scoreboard"] retains an English term without an '
            'allowlist entry',
          );
        }).toList();
    expect(allowedCognateErrors, isEmpty);
  });
}

String _leadingWhitespace(String value) =>
    RegExp(r'^\s*').firstMatch(value)!.group(0)!;

String _trailingWhitespace(String value) =>
    RegExp(r'\s*$').firstMatch(value)!.group(0)!;
