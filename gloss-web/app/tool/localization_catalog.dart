import 'dart:convert';
import 'dart:io';

import 'package:gloss_editor/config/field_docs.dart';
import 'package:gloss_editor/config/field_docs.g.dart';
import 'package:gloss_editor/config/gloss_json_schema.dart';
import 'package:gloss_editor/config/preview_templates.dart';
import 'package:gloss_editor/config/showcase_flavor.dart';
import 'package:gloss_editor/config/templates.dart';
import 'package:gloss_editor/logic/json_schema.dart';
import 'package:gloss_editor/l10n/hui_localizations.dart';

import 'semantic_audit_glossary.dart';

part 'localization/glossary.dart';
part 'localization/source_reader.dart';
part 'localization/data_words.dart';
part 'localization/dart_text.dart';
part 'localization/domain_checks.dart';
part 'localization/text_checks.dart';
part 'localization/english_left.dart';

const List<String> localizationLocaleCodes = <String>[
  'en_US',
  'de_DE',
  'es_ES',
  'fi_FI',
  'fr_FR',
  'he_IL',
  'it_IT',
  'ja-JP',
  'ko_KR',
  'lt_LT',
  'nl_NL',
  'pl_PL',
  'pt_PT',
  'ru_RU',
  'tr_TR',
  'vi_VI',
  'zh_CN',
  'zh_TW',
];

const Map<String, List<String>> localizationPluralForms =
    <String, List<String>>{
      'en_US': <String>['one', 'other'],
      'de_DE': <String>['one', 'other'],
      'es_ES': <String>['one', 'many', 'other'],
      'fi_FI': <String>['one', 'other'],
      'fr_FR': <String>['one', 'many', 'other'],
      'he_IL': <String>['one', 'two', 'other'],
      'it_IT': <String>['one', 'many', 'other'],
      'ja-JP': <String>['other'],
      'ko_KR': <String>['other'],
      'lt_LT': <String>['one', 'few', 'other'],
      'nl_NL': <String>['one', 'other'],
      'pl_PL': <String>['one', 'few', 'many', 'other'],
      'pt_PT': <String>['one', 'many', 'other'],
      'ru_RU': <String>['one', 'few', 'many', 'other'],
      'tr_TR': <String>['one', 'other'],
      'vi_VI': <String>['one', 'other'],
      'zh_CN': <String>['other'],
      'zh_TW': <String>['other'],
    };

final class LocalizationSource {
  const LocalizationSource({
    required this.messages,
    required this.contexts,
    required this.plurals,
    required this.previewMessages,
  });

  final Map<String, String> messages;
  final Map<String, String> contexts;
  final Map<String, Map<String, String>> plurals;
  final Map<String, String> previewMessages;
}

final class LocalizationCatalog {
  const LocalizationCatalog({
    required this.locale,
    required this.messages,
    required this.contexts,
    required this.plurals,
    required this.previewMessages,
  });

  factory LocalizationCatalog.fromJson(Map<String, Object?> json) {
    return LocalizationCatalog(
      locale: json['locale'] as String,
      messages: _stringMap(json['messages']),
      contexts: json['contexts'] == null
          ? <String, String>{}
          : _stringMap(json['contexts']),
      plurals: _pluralMap(json['plurals']),
      previewMessages: _stringMap(json['previewMessages']),
    );
  }

  final String locale;
  final Map<String, String> messages;
  final Map<String, String> contexts;
  final Map<String, Map<String, String>> plurals;
  final Map<String, String> previewMessages;

  Map<String, Object> toJson() => <String, Object>{
    'locale': locale,
    'messages': _sortedStringMap(messages),
    'contexts': _sortedStringMap(contexts),
    'plurals': <String, Map<String, String>>{
      for (final String key in plurals.keys.toList()..sort())
        key: _sortedStringMap(plurals[key]!),
    },
    'previewMessages': _sortedStringMap(previewMessages),
  };
}

/// The sentences that the catalogs have, spoken or not.
LocalizationSource catalogLocalizationSource(
  LocalizationCatalog english,
  LocalizationSource used,
) => LocalizationSource(
  messages: english.messages,
  contexts: english.contexts,
  plurals: english.plurals,
  previewMessages: used.previewMessages,
);

/// The sentences of the catalogs and those that only the program has yet.
LocalizationSource joinLocalizationSources(
  LocalizationSource catalogs,
  LocalizationSource used,
) => LocalizationSource(
  messages: <String, String>{...catalogs.messages, ...used.messages},
  contexts: <String, String>{...catalogs.contexts, ...used.contexts},
  plurals: <String, Map<String, String>>{...catalogs.plurals, ...used.plurals},
  previewMessages: used.previewMessages,
);

/// Translations of new sentences, `l10n/new/<owner>.json`: by the English text,
/// or by the id of a context or plural, then by locale. A plural has a map of
/// its forms there.
Map<String, Map<String, Object?>> readNewTranslations(Directory root) {
  final Directory folder = Directory('${root.path}/$newTranslationsFolder');
  if (!folder.existsSync()) return const <String, Map<String, Object?>>{};
  final Map<String, Map<String, Object?>> found =
      <String, Map<String, Object?>>{};
  for (final File file in folder.listSync().whereType<File>()) {
    if (!file.path.endsWith('.json')) continue;
    final Object? decoded = jsonDecode(file.readAsStringSync());
    if (decoded is! Map<String, Object?>) {
      throw FormatException('${file.path} must contain a JSON object.');
    }
    for (final MapEntry<String, Object?> sentence in decoded.entries) {
      final Object? locales = sentence.value;
      if (locales is! Map<String, Object?>) {
        throw FormatException(
          '${sentence.key} has no locales in ${file.path}.',
        );
      }
      (found[sentence.key] ??= <String, Object?>{}).addAll(locales);
    }
  }
  return found;
}

const String newTranslationsFolder = 'l10n/new';

LocalizationCatalog readLocalizationCatalog(File file) {
  final Object? decoded = jsonDecode(file.readAsStringSync());
  if (decoded is! Map<String, Object?>) {
    throw FormatException('${file.path} must contain a JSON object.');
  }
  return LocalizationCatalog.fromJson(decoded);
}

String encodeLocalizationCatalog(LocalizationCatalog catalog) =>
    '${const JsonEncoder.withIndent('  ').convert(catalog.toJson())}\n';

LocalizationCatalog applyLockedLocalizationGlossary(
  LocalizationCatalog catalog,
  LocalizationSource source,
) {
  if (catalog.locale == 'en_US') return catalog;
  final Map<String, String> messages = <String, String>{...catalog.messages};
  final Map<String, String> contexts = <String, String>{...catalog.contexts};
  final Map<String, Map<String, String>> plurals =
      <String, Map<String, String>>{
        for (final MapEntry<String, Map<String, String>> entry
            in catalog.plurals.entries)
          entry.key: <String, String>{...entry.value},
      };

  void applyMessageMap(Map<String, String>? glossary) {
    if (glossary == null) return;
    for (final MapEntry<String, String> entry in glossary.entries) {
      if (source.messages.containsKey(entry.key)) {
        messages[entry.key] = entry.value;
      }
    }
  }

  void applyContextMap(Map<String, String>? glossary) {
    if (glossary == null) return;
    for (final MapEntry<String, String> entry in glossary.entries) {
      if (source.contexts.containsKey(entry.key)) {
        contexts[entry.key] = entry.value;
      }
    }
  }

  final Map<String, String> simpleMessages = <String, String>{};
  void addSimple(String key, Map<String, String> glossary) {
    final String? value = glossary[catalog.locale];
    if (value != null && source.messages.containsKey(key)) {
      simpleMessages[key] = value;
    }
  }

  addSimple('Toggle', _toggleNounGlossary);
  addSimple('Scoreboard', _scoreboardGlossary);
  addSimple('scoreboard', _scoreboardLowerGlossary);
  addSimple('Tab list', _tablistGlossary);
  addSimple('tablist', _tablistLowerGlossary);
  addSimple('Custom item', _customItemGlossary);
  addSimple('Item', _itemGlossary);
  addSimple('Entry', _entryGlossary);
  addSimple('Entries', _entriesGlossary);
  addSimple('Slot', _slotGlossary);
  addSimple('Player head', _playerHeadGlossary);
  addSimple('Ender chest', _enderChestGlossary);
  addSimple('Line', _lineGlossary);
  applyMessageMap(simpleMessages);
  for (final Map<String, String>? glossary in <Map<String, String>?>[
    _blockGlossary[catalog.locale],
    _tickGlossary[catalog.locale],
    _menuGlossary[catalog.locale],
    _panelGlossary[catalog.locale],
    _ambiguousLabelGlossary[catalog.locale],
    _finalActionGlossary[catalog.locale],
    _shortUiLabelGlossary[catalog.locale],
    _semanticUiGlossary[catalog.locale],
    _alignmentDirectionGlossary[catalog.locale],
    _previewSimMinecraftGlossary[catalog.locale],
    _semanticQaGlossary[catalog.locale],
  ]) {
    applyMessageMap(glossary);
  }
  applyMessageMap(semanticAuditGlossary[catalog.locale]);

  for (final Map<String, String>? glossary in <Map<String, String>?>[
    _pitchGlossary[catalog.locale],
    _openGlossary[catalog.locale],
    _soundCategoryGlossary[catalog.locale],
    _historyBooleanGlossary[catalog.locale],
  ]) {
    applyContextMap(glossary);
  }

  for (final MapEntry<String, String> entry
      in _previewDerivedMessageGlossary.entries) {
    if (!source.messages.containsKey(entry.key)) continue;
    final String? styled = catalog.previewMessages[entry.value];
    if (styled == null) continue;
    messages[entry.key] = styled.replaceAll(_legacyColorCodePattern, '');
  }
  if (source.messages.containsKey('Original Gloss')) {
    messages['Original Gloss'] = 'Original Gloss';
  }
  if (catalog.locale == 'fr_FR' && source.messages.containsKey('Image')) {
    messages['Image'] = 'Image';
  }
  if (catalog.locale == 'pl_PL' && source.messages.containsKey('Folder')) {
    messages['Folder'] = 'Folder';
  }
  return LocalizationCatalog(
    locale: catalog.locale,
    messages: messages,
    contexts: contexts,
    plurals: plurals,
    previewMessages: catalog.previewMessages,
  );
}

Set<String> localizationPlaceholders(String value) => _placeholderPattern
    .allMatches(value)
    .map((Match match) => match.group(1)!)
    .toSet();

List<String> validateLocalizationCatalog(
  LocalizationCatalog catalog,
  LocalizationSource source,
) {
  final List<String> errors = <String>[];
  if (!localizationLocaleCodes.contains(catalog.locale)) {
    errors.add('Unsupported locale ${catalog.locale}.');
    return errors;
  }
  _validateKeys(
    'messages',
    catalog.messages.keys,
    source.messages.keys,
    errors,
  );
  _validateKeys(
    'contexts',
    catalog.contexts.keys,
    source.contexts.keys,
    errors,
  );
  _validateKeys('plurals', catalog.plurals.keys, source.plurals.keys, errors);
  _validateKeys(
    'previewMessages',
    catalog.previewMessages.keys,
    source.previewMessages.keys,
    errors,
  );

  for (final MapEntry<String, String> entry in source.messages.entries) {
    final String? translated = catalog.messages[entry.key];
    if (translated == null) continue;
    _validateTranslation(
      catalog.locale,
      'messages[${jsonEncode(entry.key)}]',
      entry.value,
      translated,
      errors,
    );
    if (catalog.locale == 'en_US' && translated != entry.value) {
      errors.add('English message ${jsonEncode(entry.key)} changed.');
    }
  }
  for (final MapEntry<String, String> entry in source.contexts.entries) {
    final String? translated = catalog.contexts[entry.key];
    if (translated == null) continue;
    _validateTranslation(
      catalog.locale,
      'contexts[${jsonEncode(entry.key)}]',
      entry.value,
      translated,
      errors,
    );
    if (catalog.locale == 'en_US' && translated != entry.value) {
      errors.add('English context ${jsonEncode(entry.key)} changed.');
    }
  }

  final List<String> requiredForms = localizationPluralForms[catalog.locale]!;
  for (final MapEntry<String, Map<String, String>> entry
      in source.plurals.entries) {
    final Map<String, String>? translatedForms = catalog.plurals[entry.key];
    if (translatedForms == null) continue;
    _validateKeys(
      'plurals[${jsonEncode(entry.key)}]',
      translatedForms.keys,
      requiredForms,
      errors,
    );
    for (final String form in requiredForms) {
      final String? translated = translatedForms[form];
      if (translated == null) continue;
      final String english = entry.value[form] ?? entry.value['other']!;
      _validateTranslation(
        catalog.locale,
        'plurals[${jsonEncode(entry.key)}].$form',
        english,
        translated,
        errors,
      );
      if (catalog.locale == 'en_US' && translated != english) {
        errors.add('English plural ${jsonEncode(entry.key)}.$form changed.');
      }
    }
  }

  for (final MapEntry<String, String> entry in source.previewMessages.entries) {
    final String? translated = catalog.previewMessages[entry.key];
    if (translated == null) continue;
    _validateTranslation(
      catalog.locale,
      'previewMessages[${jsonEncode(entry.key)}]',
      entry.value,
      translated,
      errors,
    );
    if (catalog.locale == 'en_US' && translated != entry.value) {
      errors.add('English preview message ${jsonEncode(entry.key)} changed.');
    }
  }
  _validateCatalogArtifacts(catalog, errors);
  _validateDomainGlossary(catalog, source, errors);
  return errors;
}

final class _CatalogArtifacts {
  const _CatalogArtifacts({
    required this.replacementCharacter,
    required this.translationMarker,
    required this.untranslatedDomainMarker,
    required this.doubledDomainMarker,
    required this.pathologicalRepetition,
  });

  factory _CatalogArtifacts.of(String value) => _CatalogArtifacts(
    replacementCharacter: value.contains('\uFFFD'),
    translationMarker: _translationMarkerPattern.hasMatch(value),
    untranslatedDomainMarker: _untranslatedDomainMarkerPattern.hasMatch(value),
    doubledDomainMarker: _doubledDomainMarkerPattern.hasMatch(value),
    pathologicalRepetition:
        _repeatedCharacterPattern.hasMatch(
          value.contains('#') ? value.replaceAll(_hexColorPattern, '') : value,
        ) ||
        (_mayRepeatWord(value) && _repeatedWordPattern.hasMatch(value)),
  );

  final bool replacementCharacter;
  final bool translationMarker;
  final bool untranslatedDomainMarker;
  final bool doubledDomainMarker;
  final bool pathologicalRepetition;
}

final Map<String, _CatalogArtifacts> _catalogArtifactsCache =
    <String, _CatalogArtifacts>{};

void _validateCatalogArtifacts(
  LocalizationCatalog catalog,
  List<String> errors,
) {
  final RegExp? forbiddenScript = _forbiddenScript(catalog.locale);
  final bool translated = catalog.locale != 'en_US';
  for (final MapEntry<String, String> entry in _catalogStrings(catalog)) {
    final String value = entry.value;
    final _CatalogArtifacts artifacts = _catalogArtifactsCache.putIfAbsent(
      value,
      () => _CatalogArtifacts.of(value),
    );
    if (artifacts.replacementCharacter) {
      errors.add('${entry.key} contains U+FFFD.');
    }
    if (artifacts.translationMarker) {
      errors.add('${entry.key} contains a translation marker.');
    }
    if (translated && artifacts.untranslatedDomainMarker) {
      errors.add('${entry.key} contains an untranslated domain marker.');
    }
    if (translated && artifacts.doubledDomainMarker) {
      errors.add('${entry.key} contains a doubled domain marker.');
    }
    if (artifacts.pathologicalRepetition) {
      errors.add('${entry.key} contains pathological repetition.');
    }
    if (forbiddenScript != null && forbiddenScript.hasMatch(value)) {
      errors.add('${entry.key} contains an unexpected writing system.');
    }
  }
}
