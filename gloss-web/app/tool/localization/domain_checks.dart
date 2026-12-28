/// Checks that a translation uses the words of the glossary.
part of '../localization_catalog.dart';

bool _mayRepeatWord(String value) {
  if (value.length < 8) return false;
  final String folded = value.toLowerCase();
  final Map<int, int> bigrams = <int, int>{};
  for (int index = 0; index + 1 < folded.length; index++) {
    final int bigram =
        (folded.codeUnitAt(index) << 16) | folded.codeUnitAt(index + 1);
    final int count = (bigrams[bigram] ?? 0) + 1;
    if (count >= 3) return true;
    bigrams[bigram] = count;
  }
  return false;
}

void _validateDomainGlossary(
  LocalizationCatalog catalog,
  LocalizationSource source,
  List<String> errors,
) {
  if (catalog.locale == 'en_US') return;
  final List<String> skinTerms =
      _skinHeadTranslationBans[catalog.locale] ?? const <String>[];
  final List<String> itemTerms =
      _customItemTranslationBans[catalog.locale] ?? const <String>[];
  final List<String> playerTerms =
      _playerTranslationBans[catalog.locale] ?? const <String>[];
  final List<String> skinTermsGeneral =
      _skinTranslationBans[catalog.locale] ?? const <String>[];
  final List<String> tickTerms =
      _tickTranslationBans[catalog.locale] ?? const <String>[];
  final List<String> hoverTerms =
      _hoverTranslationBans[catalog.locale] ?? const <String>[];
  final List<String> blockDistanceTerms =
      _blockDistanceTranslationBans[catalog.locale] ?? const <String>[];
  final List<String> smeltTerms =
      _smeltTranslationBans[catalog.locale] ?? const <String>[];
  final List<String> brewTerms =
      _brewTranslationBans[catalog.locale] ?? const <String>[];
  final List<String> menuTerms =
      _menuTranslationBans[catalog.locale] ?? const <String>[];
  final List<String> panelTerms =
      _panelTranslationBans[catalog.locale] ?? const <String>[];
  final List<String> minecraftItemTerms =
      _minecraftItemTranslationBans[catalog.locale] ?? const <String>[];
  final List<String> pitchTerms =
      _pitchTranslationBans[catalog.locale] ?? const <String>[];
  for (final MapEntry<String, String> entry in catalog.messages.entries) {
    final String? english = source.messages[entry.key];
    if (english == null) continue;
    final String lowerEnglish = english.toLowerCase();
    final String lowerTranslation = entry.value.toLowerCase();
    if (lowerEnglish.contains('skin head') ||
        lowerEnglish.contains('player heads from skins')) {
      for (final String banned in skinTerms) {
        if (lowerTranslation.contains(banned)) {
          errors.add(
            'messages[${jsonEncode(entry.key)}] mistranslates Minecraft '
            'player heads from skins.',
          );
        }
      }
    }
    if (lowerEnglish.contains('custom item')) {
      for (final String banned in itemTerms) {
        if (lowerTranslation.contains(banned)) {
          errors.add(
            'messages[${jsonEncode(entry.key)}] mistranslates Minecraft '
            'custom items.',
          );
        }
      }
    }
    if (_playerWordPattern.hasMatch(lowerEnglish)) {
      _rejectDomainTerms(
        entry.key,
        lowerTranslation,
        playerTerms,
        'mistranslates a Minecraft player as a media player',
        errors,
      );
    }
    if (_skinWordPattern.hasMatch(lowerEnglish)) {
      _rejectDomainTerms(
        entry.key,
        lowerTranslation,
        skinTermsGeneral,
        'mistranslates Minecraft skin terminology',
        errors,
      );
    }
    if (_tickWordPattern.hasMatch(lowerEnglish)) {
      _rejectDomainTerms(
        entry.key,
        lowerTranslation,
        tickTerms,
        'mistranslates Minecraft game ticks',
        errors,
      );
    }
    if (_hoverWordPattern.hasMatch(lowerEnglish)) {
      _rejectDomainTerms(
        entry.key,
        lowerTranslation,
        hoverTerms,
        'mistranslates pointer or gaze hover state',
        errors,
      );
    }
    if (english.startsWith('Blocks ')) {
      _rejectDomainTerms(
        entry.key,
        lowerTranslation,
        blockDistanceTerms,
        'mistranslates blocks as a verb instead of a distance unit',
        errors,
      );
    }
    if (_smeltWordPattern.hasMatch(lowerEnglish)) {
      _rejectDomainTerms(
        entry.key,
        lowerTranslation,
        smeltTerms,
        'mistranslates furnace smelting',
        errors,
      );
    }
    if (_brewWordPattern.hasMatch(lowerEnglish)) {
      _rejectDomainTerms(
        entry.key,
        lowerTranslation,
        brewTerms,
        'mistranslates potion brewing as a beverage',
        errors,
      );
    }
    if (_menuWordPattern.hasMatch(lowerEnglish)) {
      _rejectDomainTerms(
        entry.key,
        lowerTranslation,
        menuTerms,
        'mistranslates a UI menu as a restaurant menu',
        errors,
      );
    }
    if (_panelWordPattern.hasMatch(lowerEnglish)) {
      _rejectDomainTerms(
        entry.key,
        lowerTranslation,
        panelTerms,
        'mistranslates an editor panel as a shield',
        errors,
      );
    }
    if (_itemWordPattern.hasMatch(lowerEnglish)) {
      final String location = 'messages[${jsonEncode(entry.key)}]';
      if (!(_minecraftItemDomainAllowlist[catalog.locale]?.contains(location) ??
          false)) {
        _rejectDomainTerms(
          entry.key,
          lowerTranslation,
          minecraftItemTerms,
          'mistranslates a Minecraft item as a generic entry or product',
          errors,
        );
      }
    }
    if (_pitchWordPattern.hasMatch(lowerEnglish)) {
      _rejectDomainTerms(
        entry.key,
        lowerTranslation,
        pitchTerms,
        'mistranslates pitch as a field or playing area',
        errors,
      );
    }
  }
  for (final MapEntry<String, Map<String, String>> entry
      in catalog.plurals.entries) {
    final Map<String, String>? englishForms = source.plurals[entry.key];
    if (englishForms == null) continue;
    for (final MapEntry<String, String> form in entry.value.entries) {
      final String? english = englishForms[form.key] ?? englishForms['other'];
      if (english == null) continue;
      final String lowerEnglish = english.toLowerCase();
      final String lowerTranslation = form.value.toLowerCase();
      final String location = 'plurals[${jsonEncode(entry.key)}].${form.key}';
      if (lowerEnglish.contains('skin head') ||
          lowerEnglish.contains('player heads from skins')) {
        _rejectDomainTermsAt(
          location,
          lowerTranslation,
          skinTerms,
          'mistranslates Minecraft player heads from skins',
          errors,
        );
      }
      if (lowerEnglish.contains('custom item')) {
        _rejectDomainTermsAt(
          location,
          lowerTranslation,
          itemTerms,
          'mistranslates Minecraft custom items',
          errors,
        );
      }
      if (_playerWordPattern.hasMatch(lowerEnglish)) {
        _rejectDomainTermsAt(
          location,
          lowerTranslation,
          playerTerms,
          'mistranslates a Minecraft player as a media player',
          errors,
        );
      }
      if (_skinWordPattern.hasMatch(lowerEnglish)) {
        _rejectDomainTermsAt(
          location,
          lowerTranslation,
          skinTermsGeneral,
          'mistranslates Minecraft skin terminology',
          errors,
        );
      }
      if (_tickWordPattern.hasMatch(lowerEnglish)) {
        _rejectDomainTermsAt(
          location,
          lowerTranslation,
          tickTerms,
          'mistranslates Minecraft game ticks',
          errors,
        );
      }
      if (_pitchWordPattern.hasMatch(lowerEnglish)) {
        _rejectDomainTermsAt(
          location,
          lowerTranslation,
          pitchTerms,
          'mistranslates pitch as a field or playing area',
          errors,
        );
      }
      if (_hoverWordPattern.hasMatch(lowerEnglish)) {
        _rejectDomainTermsAt(
          location,
          lowerTranslation,
          hoverTerms,
          'mistranslates pointer or gaze hover state',
          errors,
        );
      }
      if (_smeltWordPattern.hasMatch(lowerEnglish)) {
        _rejectDomainTermsAt(
          location,
          lowerTranslation,
          smeltTerms,
          'mistranslates furnace smelting',
          errors,
        );
      }
      if (_brewWordPattern.hasMatch(lowerEnglish)) {
        _rejectDomainTermsAt(
          location,
          lowerTranslation,
          brewTerms,
          'mistranslates potion brewing as a beverage',
          errors,
        );
      }
      if (_itemWordPattern.hasMatch(lowerEnglish)) {
        _rejectDomainTermsAt(
          location,
          lowerTranslation,
          minecraftItemTerms,
          'mistranslates a Minecraft item as a generic entry or product',
          errors,
        );
      }
    }
  }

  final Map<String, String>? expectedPitch = _pitchGlossary[catalog.locale];
  if (expectedPitch != null) {
    for (final MapEntry<String, String> entry in expectedPitch.entries) {
      if (source.contexts.containsKey(entry.key) &&
          catalog.contexts[entry.key] != entry.value) {
        errors.add(
          'contexts[${jsonEncode(entry.key)}] must be '
          '${jsonEncode(entry.value)}.',
        );
      }
    }
  }
  final Map<String, String>? expectedOpen = _openGlossary[catalog.locale];
  if (expectedOpen != null) {
    for (final MapEntry<String, String> entry in expectedOpen.entries) {
      if (source.contexts.containsKey(entry.key) &&
          catalog.contexts[entry.key] != entry.value) {
        errors.add(
          'contexts[${jsonEncode(entry.key)}] must be '
          '${jsonEncode(entry.value)}.',
        );
      }
    }
  }
  for (final Map<String, String>? glossary in <Map<String, String>?>[
    _soundCategoryGlossary[catalog.locale],
    _historyBooleanGlossary[catalog.locale],
  ]) {
    if (glossary == null) continue;
    for (final MapEntry<String, String> entry in glossary.entries) {
      if (source.contexts.containsKey(entry.key) &&
          catalog.contexts[entry.key] != entry.value) {
        errors.add(
          'contexts[${jsonEncode(entry.key)}] must be '
          '${jsonEncode(entry.value)}.',
        );
      }
    }
  }
  final String? expectedToggle = _toggleNounGlossary[catalog.locale];
  if (expectedToggle != null &&
      source.messages.containsKey('Toggle') &&
      catalog.messages['Toggle'] != expectedToggle) {
    errors.add('messages["Toggle"] must be ${jsonEncode(expectedToggle)}.');
  }
  final String? expectedScoreboard = _scoreboardGlossary[catalog.locale];
  if (expectedScoreboard != null &&
      source.messages.containsKey('Scoreboard') &&
      catalog.messages['Scoreboard'] != expectedScoreboard) {
    errors.add(
      'messages["Scoreboard"] must be ${jsonEncode(expectedScoreboard)}.',
    );
  }
  final String? expectedTablist = _tablistGlossary[catalog.locale];
  if (expectedTablist != null &&
      source.messages.containsKey('Tab list') &&
      catalog.messages['Tab list'] != expectedTablist) {
    errors.add('messages["Tab list"] must be ${jsonEncode(expectedTablist)}.');
  }
  final String? expectedScoreboardLower =
      _scoreboardLowerGlossary[catalog.locale];
  if (expectedScoreboardLower != null &&
      source.messages.containsKey('scoreboard') &&
      catalog.messages['scoreboard'] != expectedScoreboardLower) {
    errors.add(
      'messages["scoreboard"] must be '
      '${jsonEncode(expectedScoreboardLower)}.',
    );
  }
  final String? expectedTablistLower = _tablistLowerGlossary[catalog.locale];
  if (expectedTablistLower != null &&
      source.messages.containsKey('tablist') &&
      catalog.messages['tablist'] != expectedTablistLower) {
    errors.add(
      'messages["tablist"] must be ${jsonEncode(expectedTablistLower)}.',
    );
  }
  final String? expectedCustomItem = _customItemGlossary[catalog.locale];
  if (expectedCustomItem != null &&
      source.messages.containsKey('Custom item') &&
      catalog.messages['Custom item'] != expectedCustomItem) {
    errors.add(
      'messages["Custom item"] must be ${jsonEncode(expectedCustomItem)}.',
    );
  }
  final String? expectedItem = _itemGlossary[catalog.locale];
  if (expectedItem != null &&
      source.messages.containsKey('Item') &&
      catalog.messages['Item'] != expectedItem) {
    errors.add('messages["Item"] must be ${jsonEncode(expectedItem)}.');
  }
  final Map<String, String>? expectedBlocks = _blockGlossary[catalog.locale];
  if (expectedBlocks != null) {
    for (final MapEntry<String, String> entry in expectedBlocks.entries) {
      if (source.messages.containsKey(entry.key) &&
          catalog.messages[entry.key] != entry.value) {
        errors.add(
          'messages[${jsonEncode(entry.key)}] must be '
          '${jsonEncode(entry.value)}.',
        );
      }
    }
  }
  final Map<String, String>? expectedTicks = _tickGlossary[catalog.locale];
  if (expectedTicks != null) {
    for (final MapEntry<String, String> entry in expectedTicks.entries) {
      if (source.messages.containsKey(entry.key) &&
          catalog.messages[entry.key] != entry.value) {
        errors.add(
          'messages[${jsonEncode(entry.key)}] must be '
          '${jsonEncode(entry.value)}.',
        );
      }
    }
  }
  for (final MapEntry<String, Map<String, String>> glossary
      in const <MapEntry<String, Map<String, String>>>[
        MapEntry<String, Map<String, String>>('Entry', _entryGlossary),
        MapEntry<String, Map<String, String>>('Entries', _entriesGlossary),
        MapEntry<String, Map<String, String>>('Slot', _slotGlossary),
        MapEntry<String, Map<String, String>>(
          'Player head',
          _playerHeadGlossary,
        ),
        MapEntry<String, Map<String, String>>(
          'Ender chest',
          _enderChestGlossary,
        ),
      ]) {
    final String? expected = glossary.value[catalog.locale];
    if (expected != null &&
        source.messages.containsKey(glossary.key) &&
        catalog.messages[glossary.key] != expected) {
      errors.add(
        'messages[${jsonEncode(glossary.key)}] must be '
        '${jsonEncode(expected)}.',
      );
    }
  }
  for (final Map<String, String>? glossary in <Map<String, String>?>[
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
    if (glossary == null) continue;
    for (final MapEntry<String, String> entry in glossary.entries) {
      if (semanticAuditGlossary[catalog.locale]?.containsKey(entry.key) ??
          false) {
        continue;
      }
      if (source.messages.containsKey(entry.key) &&
          catalog.messages[entry.key] != entry.value) {
        errors.add(
          'messages[${jsonEncode(entry.key)}] must be '
          '${jsonEncode(entry.value)}.',
        );
      }
    }
  }
  final Map<String, String>? auditedMessages =
      semanticAuditGlossary[catalog.locale];
  if (auditedMessages != null) {
    for (final MapEntry<String, String> entry in auditedMessages.entries) {
      if (source.messages.containsKey(entry.key) &&
          catalog.messages[entry.key] != entry.value) {
        errors.add(
          'messages[${jsonEncode(entry.key)}] must be '
          '${jsonEncode(entry.value)} (semantic audit glossary).',
        );
      }
    }
  }
  final String? expectedLine = _lineGlossary[catalog.locale];
  if (expectedLine != null &&
      source.messages.containsKey('Line') &&
      catalog.messages['Line'] != expectedLine) {
    errors.add('messages["Line"] must be ${jsonEncode(expectedLine)}.');
  }
  for (final MapEntry<String, String> entry
      in _previewDerivedMessageGlossary.entries) {
    if (!source.messages.containsKey(entry.key)) continue;
    final String? styledRuntimeValue = catalog.previewMessages[entry.value];
    if (styledRuntimeValue == null) continue;
    final String expected = styledRuntimeValue.replaceAll(
      _legacyColorCodePattern,
      '',
    );
    if (catalog.messages[entry.key] != expected) {
      errors.add(
        'messages[${jsonEncode(entry.key)}] must match the Gloss runtime '
        'term ${jsonEncode(expected)}.',
      );
    }
  }
  if (catalog.locale == 'fr_FR' &&
      source.messages.containsKey('Image') &&
      catalog.messages['Image'] != 'Image') {
    errors.add('messages["Image"] must be "Image".');
  }
  if (catalog.locale == 'pl_PL' &&
      source.messages.containsKey('Folder') &&
      catalog.messages['Folder'] != 'Folder') {
    errors.add('messages["Folder"] must be "Folder".');
  }
}

void _rejectDomainTerms(
  String key,
  String translation,
  List<String> banned,
  String description,
  List<String> errors,
) {
  _rejectDomainTermsAt(
    'messages[${jsonEncode(key)}]',
    translation,
    banned,
    description,
    errors,
  );
}

void _rejectDomainTermsAt(
  String location,
  String translation,
  List<String> banned,
  String description,
  List<String> errors,
) {
  for (final String term in banned) {
    if (!_containsDomainTerm(translation, term)) continue;
    errors.add('$location $description.');
    return;
  }
}

bool _containsDomainTerm(String translation, String term) {
  if (term == 'עור') {
    return _hebrewSkinTermPattern.hasMatch(translation);
  }
  if (term == 'soittim') {
    return _finnishPlayerTermPattern.hasMatch(translation);
  }
  return translation.contains(term);
}

Iterable<MapEntry<String, String>> _catalogStrings(
  LocalizationCatalog catalog,
) sync* {
  for (final MapEntry<String, String> entry in catalog.messages.entries) {
    yield MapEntry<String, String>(
      'messages[${jsonEncode(entry.key)}]',
      entry.value,
    );
  }
  for (final MapEntry<String, String> entry in catalog.contexts.entries) {
    yield MapEntry<String, String>(
      'contexts[${jsonEncode(entry.key)}]',
      entry.value,
    );
  }
  for (final MapEntry<String, Map<String, String>> entry
      in catalog.plurals.entries) {
    for (final MapEntry<String, String> form in entry.value.entries) {
      yield MapEntry<String, String>(
        'plurals[${jsonEncode(entry.key)}].${form.key}',
        form.value,
      );
    }
  }
  for (final MapEntry<String, String> entry
      in catalog.previewMessages.entries) {
    yield MapEntry<String, String>(
      'previewMessages[${jsonEncode(entry.key)}]',
      entry.value,
    );
  }
}
