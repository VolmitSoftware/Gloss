/// Sentences that may read the same in another language, and the check for
/// the ones that may not.
part of '../localization_catalog.dart';

const Map<String, Map<String, Set<String>>>
_unchangedNaturalLanguageAllowlistByReason = <String, Map<String, Set<String>>>{
  'brand and plugin-runtime contract literals': <String, Set<String>>{
    'de_DE': _runtimeContractInvariantLocations,
    'es_ES': _runtimeContractInvariantLocations,
    'fi_FI': _runtimeContractInvariantLocations,
    'fr_FR': _runtimeContractInvariantLocations,
    'he_IL': _runtimeContractInvariantLocations,
    'it_IT': _runtimeContractInvariantLocations,
    'ja-JP': _runtimeContractInvariantLocations,
    'ko_KR': _runtimeContractInvariantLocations,
    'lt_LT': _runtimeContractInvariantLocations,
    'nl_NL': _runtimeContractInvariantLocations,
    'pl_PL': _runtimeContractInvariantLocations,
    'pt_PT': _runtimeContractInvariantLocations,
    'ru_RU': _runtimeContractInvariantLocations,
    'tr_TR': _runtimeContractInvariantLocations,
    'vi_VI': _runtimeContractInvariantLocations,
    'zh_CN': _runtimeContractInvariantLocations,
    'zh_TW': _runtimeContractInvariantLocations,
  },
  'protocol-neutral units, dimensions, and axis labels': <String, Set<String>>{
    'de_DE': _invariantUnitLocations,
    'es_ES': _invariantUnitLocations,
    'fi_FI': _invariantUnitLocations,
    'fr_FR': _invariantUnitLocations,
    'he_IL': _invariantUnitLocations,
    'it_IT': _invariantUnitLocations,
    'ja-JP': _invariantUnitLocations,
    'ko_KR': _invariantUnitLocations,
    'lt_LT': _invariantUnitLocations,
    'nl_NL': _invariantUnitLocations,
    'pl_PL': _invariantUnitLocations,
    'pt_PT': _invariantUnitLocations,
    'ru_RU': _invariantUnitLocations,
    'tr_TR': _invariantUnitLocations,
    'vi_VI': _invariantUnitLocations,
    'zh_CN': _invariantUnitLocations,
    'zh_TW': _invariantUnitLocations,
  },
  'names printed on the keys of a keyboard': <String, Set<String>>{
    'de_DE': _keyboardKeyLocations,
    'es_ES': _keyboardKeyLocations,
    'fi_FI': _keyboardKeyLocations,
    'fr_FR': _keyboardKeyLocations,
    'he_IL': _keyboardKeyLocations,
    'it_IT': _keyboardKeyLocations,
    'ja-JP': _keyboardKeyLocations,
    'ko_KR': _keyboardKeyLocations,
    'lt_LT': _keyboardKeyLocations,
    'nl_NL': _keyboardKeyLocations,
    'pl_PL': _keyboardKeyLocations,
    'pt_PT': _keyboardKeyLocations,
    'ru_RU': _keyboardKeyLocations,
    'tr_TR': _keyboardKeyLocations,
    'vi_VI': _keyboardKeyLocations,
    'zh_CN': _keyboardKeyLocations,
    'zh_TW': _keyboardKeyLocations,
  },
  'Minecraft entity and brand names': <String, Set<String>>{
    'de_DE': <String>{'messages["Zombie"]', 'messages["Creeper"]'},
    'es_ES': <String>{'messages["Creeper"]'},
    'fi_FI': <String>{'messages["Creeper"]'},
    'fr_FR': <String>{'messages["Zombie"]', 'messages["Creeper"]'},
    'it_IT': <String>{'messages["Creeper"]'},
    'nl_NL': <String>{'messages["Zombie"]', 'messages["Creeper"]'},
    'pl_PL': <String>{'messages["Zombie"]', 'messages["Creeper"]'},
    'pt_PT': <String>{'messages["Zombie"]', 'messages["Creeper"]'},
    'tr_TR': <String>{'messages["Creeper"]'},
    'vi_VI': <String>{'messages["Zombie"]', 'messages["Creeper"]'},
  },
  'Gloss runtime feature terminology': <String, Set<String>>{
    'de_DE': <String>{'messages["Scoreboard"]', 'messages["Tab list"]'},
    'es_ES': <String>{'messages["Tab list"]', 'messages["tablist"]'},
    'fr_FR': <String>{
      'messages["Scoreboard"]',
      'messages["scoreboard"]',
      'messages["Tab list"]',
      'messages["tablist"]',
    },
    'it_IT': <String>{
      'messages["Scoreboard"]',
      'messages["scoreboard"]',
      'messages["Tab list"]',
      'messages["tablist"]',
    },
    'nl_NL': <String>{'messages["Tab list"]', 'messages["tablist"]'},
    'pt_PT': <String>{'messages["Tab list"]', 'messages["tablist"]'},
  },
  'official Minecraft client terminology': <String, Set<String>>{
    'de_DE': <String>{'messages["Block"]', 'messages["Tick"]'},
    'es_ES': <String>{
      'messages["{ticks} ticks"]',
      'messages["Tick"]',
      'messages["ticks"]',
    },
    'fr_FR': <String>{
      'messages["{ticks} ticks"]',
      'messages["Tick"]',
      'messages["ticks"]',
    },
    'it_IT': <String>{'messages["Tick"]'},
    'nl_NL': <String>{
      'messages["{ticks} ticks"]',
      'messages["Tick"]',
      'messages["ticks"]',
    },
    'pl_PL': <String>{'messages["Tick"]'},
    'pt_PT': <String>{
      'messages["{ticks} ticks"]',
      'messages["Tick"]',
      'messages["ticks"]',
    },
    'vi_VI': <String>{'messages["Tick"]'},
  },
  'established UI loanwords': <String, Set<String>>{
    'es_ES': <String>{'messages["Panel"]', 'messages["panel"]'},
    'fr_FR': <String>{
      'messages["Collections"]',
      'plurals["flow.menus"].one',
      'plurals["flow.menus"].many',
      'plurals["flow.menus"].other',
      'messages["Menu"]',
      'messages["menu"]',
      'messages["Image"]',
    },
    'it_IT': <String>{
      'messages["Slot {slot}, {name}"]',
      'messages["Menu"]',
      'messages["menu"]',
      'messages["Slot"]',
    },
    'nl_NL': <String>{
      'messages["Route"]',
      'plurals["flow.menus"].one',
      'plurals["flow.routes"].one',
      'plurals["flow.routes"].other',
      'messages["Menu"]',
      'messages["menu"]',
    },
    'pl_PL': <String>{
      'messages["Format"]',
      'messages["Region"]',
      'plurals["flow.menus"].one',
      'messages["Menu"]',
      'messages["menu"]',
      'messages["Model"]',
      'messages["Panel"]',
      'messages["panel"]',
      'messages["Folder"]',
      'messages["Hologram"]',
      'messages["hologram"]',
      'messages["Program"]',
    },
    'pt_PT': <String>{
      'plurals["flow.menus"].one',
      'plurals["flow.menus"].many',
      'plurals["flow.menus"].other',
      'messages["Item"]',
      'messages["Menu"]',
      'messages["menu"]',
    },
    'tr_TR': <String>{
      'messages["Panel"]',
      'messages["panel"]',
      'messages["Program"]',
    },
    'de_DE': <String>{
      'messages["Region"]',
      'messages["Route"]',
      'messages["Slot {slot}, {name}"]',
    },
  },
  'reviewed locale-specific cognates and technical loanwords':
      <String, Set<String>>{
        'de_DE': <String>{
          'messages["Linear"]',
          'messages["Name"]',
          'messages["Details"]',
          'messages["Format"]',
          'messages["Ping"]',
          'messages["Revision"]',
          'messages["Suffix"]',
          'messages["Animation"]',
          'messages["Clip"]',
          'messages["Clips"]',
          'messages["Code"]',
          'messages["Element"]',
          'messages["Emoji"]',
          'messages["Frame"]',
          'messages["Frames"]',
          'messages["Global"]',
          'messages["Hitbox"]',
          'messages["Horizontal"]',
          'messages["Index"]',
          'messages["Level"]',
          'messages["Material"]',
          'messages["Pause"]',
          'messages["Position"]',
          'messages["Push"]',
          'messages["Radius"]',
          'messages["Scoreboards"]',
          'messages["Server"]',
          'messages["Server {id}"]',
          'messages["Simulation"]',
          'messages["Slot"]',
          'messages["Text"]',
          'messages["Var"]',
          'messages["Vars"]',
          'messages["Chat"]',
          'messages["Slot {slot}"]',
        },
        'es_ES': <String>{
          'messages["Clips"]',
          'messages["Var"]',
          'messages["Variables"]',
          'messages["Script"]',
          'messages["Clip"]',
          'messages["Color"]',
          'messages["Linear"]',
          'messages["Radius"]',
          'messages["Vars"]',
          'plurals["problems.errors"].one',
          'messages["Chat"]',
          'messages["Error"]',
          'messages["Global"]',
          'messages["Material"]',
          'messages["emoji"]',
          'messages["material"]',
        },
        'fi_FI': <String>{'messages["Emoji"]', 'messages["emoji"]'},
        'fr_FR': <String>{
          'messages["Cycle"]',
          'messages["Expression"]',
          'messages["Message"]',
          'messages["Mode"]',
          'messages["Pause"]',
          'messages["Rotation"]',
          'messages["Source"]',
          'messages["Style"]',
          'messages["Visible"]',
          'messages["Volume"]',
          'messages["Accent"]',
          'messages["Direct"]',
          'messages["Format"]',
          'messages["Page"]',
          'messages["Script"]',
          'messages["Action"]',
          'messages["Actions"]',
          'messages["Animations"]',
          'messages["Branches"]',
          'messages["Clip"]',
          'messages["Clips"]',
          'messages["Code"]',
          'messages["Condition"]',
          'messages["Conditions"]',
          'messages["Confirmation"]',
          'messages["Documentation"]',
          'messages["Documents"]',
          'messages["Hitbox"]',
          'messages["Image {number}"]',
          'messages["Images"]',
          'messages["Impact"]',
          'messages["Menus"]',
          'messages["Messages"]',
          'messages["Point"]',
          'messages["Projection"]',
          'messages["Rotation X"]',
          'messages["Rotation Y"]',
          'messages["Rotation Z"]',
          'messages["Scoreboards"]',
          'messages["Suggestions"]',
          'messages["Type"]',
          'messages["Var"]',
          'messages["Variables"]',
          'messages["Vars"]',
          'messages["inaudible"]',
          'plurals["actions.count"].one',
          'plurals["actions.count"].many',
          'plurals["actions.count"].other',
          'plurals["start.documents"].one',
          'plurals["start.documents"].other',
          'plurals["start.images"].one',
          'plurals["start.images"].other',
          'previewMessages["gloss.preview.theme.title.dropper"]',
          'previewMessages["gloss.preview.theme.title.jukebox"]',
          'messages["Animation"]',
          'messages["Chat"]',
          'messages["Dimensions"]',
          'messages["Document"]',
          'messages["Global"]',
          'messages["Options"]',
          'messages["Options..."]',
          'messages["Pages"]',
          'messages["Position"]',
          'messages["Public"]',
          'messages["Signature"]',
          'messages["Simulation"]',
          'messages["Surface"]',
          'messages["animation"]',
          'messages["menus"]',
          'messages["surface"]',
        },
        'it_IT': <String>{
          'messages["Clip"]',
          'messages["Emoji"]',
          'messages["Server"]',
          'messages["Volume"]',
          'messages["Script"]',
          'messages["1 slot"]',
          'messages["Hitbox"]',
          'messages["Server {id}"]',
          'messages["Var"]',
          'messages["Vars"]',
          'messages["File"]',
          'messages["Chat"]',
          'messages["Slot {slot}"]',
          'messages["slot"]',
        },
        'nl_NL': <String>{
          'messages["Accent"]',
          'messages["Element"]',
          'messages["Hologram"]',
          'messages["Index"]',
          'messages["Landing"]',
          'messages["Server"]',
          'messages["Variant"]',
          'messages["Volume"]',
          'messages["Script"]',
          'messages["Clip"]',
          'messages["Clips"]',
          'messages["Code"]',
          'messages["Dispenser"]',
          'messages["Emoji"]',
          'messages["Emoji in chat"]',
          'messages["Filters"]',
          'messages["Frame"]',
          'messages["Frames"]',
          'messages["Hitbox"]',
          'messages["Model"]',
          'messages["Overlays"]',
          'messages["Routes"]',
          'messages["Server {id}"]',
          'messages["Servers"]',
          'messages["Spawn"]',
          'messages["Type"]',
          'messages["Vars"]',
          'messages["array"]',
          'messages["boolean"]',
          'messages["element"]',
          'messages["emoji"]',
          'messages["hologram"]',
          'messages["object"]',
          'messages["label"]',
          'messages["via proxy"]',
          'plurals["start.documents"].one',
          'previewMessages["gloss.preview.theme.title.container"]',
          'previewMessages["gloss.preview.theme.title.dispenser"]',
          'previewMessages["gloss.preview.theme.title.dropper"]',
          'messages["variant"]',
          'messages["Chat"]',
          'messages["Conflict"]',
          'messages["Document"]',
          'messages["Overlay"]',
          'messages["Trigger"]',
          'messages["component"]',
        },
        'pl_PL': <String>{'messages["slot"]'},
        'pt_PT': <String>{
          'messages["Script"]',
          'messages["Emoji"]',
          'messages["Hitbox"]',
          'messages["Hitboxes"]',
          'messages["Linear"]',
          'messages["Var"]',
          'messages["Vars"]',
          'messages["Volume"]',
          'messages["Menus"]',
          'plurals["duration.tick_count"].one',
          'plurals["duration.tick_count"].many',
          'plurals["duration.tick_count"].other',
          'previewMessages["gloss.preview.theme.title.jukebox"]',
          'messages["emoji"]',
          'messages["material"]',
          'messages["slot"]',
        },
        'tr_TR': <String>{
          'messages["Emoji"]',
          'messages["Hitbox"]',
          'messages["Hologram"]',
          'messages["Model"]',
          'messages["emoji"]',
        },
        'vi_VI': <String>{
          'plurals["duration.tick_count"].one',
          'plurals["duration.tick_count"].other',
        },
      },
};

const Set<String> _runtimeContractInvariantLocations = <String>{
  'messages["Original Gloss"]',
  // The connections document's fixed runtime id, which the plugin matches
  // literally (`EditorSyncDocumentKind.CONNECTIONS`).
  'messages["connections"]',
  'previewMessages["gloss.preview.stat.xp_gain"]',
  'previewMessages["gloss.preview.stat.xp_zero"]',
  'previewMessages["gloss.preview.state.surge_suffix"]',
};

const Set<String> _keyboardKeyLocations = <String>{
  'contexts["key.alt"]',
  'contexts["key.backspace"]',
  'contexts["key.command"]',
  'contexts["key.control"]',
  'contexts["key.delete"]',
  'contexts["key.end"]',
  'contexts["key.enter"]',
  'contexts["key.escape"]',
  'contexts["key.home"]',
  'contexts["key.option"]',
  'contexts["key.page_down"]',
  'contexts["key.page_up"]',
  'contexts["key.shift"]',
  'contexts["key.tab"]',
};

const Set<String> _invariantUnitLocations = <String>{
  'messages["px"]',
  'messages["250 ms"]',
  'messages["X"]',
  'messages["Y"]',
  'messages["Z"]',
  'messages["i"]',
  'messages["MOTDs"]',
  'messages["*_SHELF glob"]',
  'messages["Packard Mill Cobble"]',
  'messages["Roadhouse 45"]',
  'messages["9x3"]',
  'messages["9x6"]',
};

void _validateEnglishResidue(
  String locale,
  String location,
  String english,
  String translated,
  List<String> errors,
) {
  if (locale == 'en_US') return;
  final List<String> englishWords = _isVisibleQuotedSample(english)
      ? _unmaskedWords(english)
      : _naturalLanguageWords(english, contextualEnglish: english);
  if (englishWords.isEmpty) return;
  if (translated == english) {
    if (_allowsUnchangedNaturalLanguage(locale, location)) return;
    final int letterCount = englishWords.fold<int>(
      0,
      (int count, String word) => count + word.length,
    );
    if (englishWords.length >= 4 || letterCount >= 24) {
      errors.add('$location retains untranslated English prose.');
    } else {
      errors.add(
        '$location retains an English term without an allowlist entry.',
      );
    }
    return;
  }
  if (!_sharesAnyWord(englishWords, translated)) return;
  final List<String> translatedWords = _isVisibleQuotedSample(english)
      ? _unmaskedWords(translated)
      : _naturalLanguageWords(translated, contextualEnglish: english);
  if (_hasLongSharedNaturalLanguageRun(englishWords, translatedWords)) {
    if (location.startsWith(
          'messages["A string in the preview expression DSL,',
        ) ||
        location ==
            'messages["types (command, sound, message, teleport, connect, navigate). "]') {
      return;
    }
    errors.add('$location retains a long untranslated English fragment.');
  }
}

final Map<String, Map<String, List<String>>> _naturalLanguageWordsCache =
    <String, Map<String, List<String>>>{};

List<String> _naturalLanguageWords(
  String value, {
  required String contextualEnglish,
}) => _naturalLanguageWordsCache
    .putIfAbsent(contextualEnglish, () => <String, List<String>>{})
    .putIfAbsent(
      value,
      () => _computeNaturalLanguageWords(
        value,
        contextualEnglish: contextualEnglish,
      ),
    );

List<String> _computeNaturalLanguageWords(
  String value, {
  required String contextualEnglish,
}) {
  String withoutPlaceholders = value.replaceAll(_placeholderTokenPattern, ' ');
  for (final String token in _contextualCodeTokenCounts(
    contextualEnglish,
  ).keys) {
    withoutPlaceholders = withoutPlaceholders.replaceAll(
      _literalTokenPattern(token),
      ' ',
    );
  }
  final String residue = withoutPlaceholders.replaceAll(
    _protectedTokenPattern,
    ' ',
  );
  return _unmaskedWords(residue);
}

bool _sharesAnyWord(List<String> englishWords, String translated) {
  final String lowerTranslated = translated.toLowerCase();
  for (final String word in englishWords) {
    if (lowerTranslated.contains(word.toLowerCase())) return true;
  }
  return false;
}

List<String> _unmaskedWords(String value) {
  return _naturalLanguageWordPattern
      .allMatches(value)
      .map((RegExpMatch match) => match.group(0)!)
      .toList();
}

bool _isVisibleQuotedSample(String english) =>
    english == "'Furnace'" || english == "'Label text'";

bool _hasLongSharedNaturalLanguageRun(
  List<String> english,
  List<String> translated,
) {
  final List<String> lowerEnglish = english
      .map((String word) => word.toLowerCase())
      .toList();
  final List<String> lowerTranslated = translated
      .map((String word) => word.toLowerCase())
      .toList();
  for (int sourceStart = 0; sourceStart < lowerEnglish.length; sourceStart++) {
    for (
      int targetStart = 0;
      targetStart < lowerTranslated.length;
      targetStart++
    ) {
      int words = 0;
      int letters = 0;
      while (sourceStart + words < lowerEnglish.length &&
          targetStart + words < lowerTranslated.length &&
          lowerEnglish[sourceStart + words] ==
              lowerTranslated[targetStart + words]) {
        letters += lowerEnglish[sourceStart + words].length;
        words++;
        if (words >= 5 || letters >= 32) return true;
      }
    }
  }
  return false;
}

bool _allowsUnchangedNaturalLanguage(String locale, String location) {
  for (final Map<String, Set<String>> locales
      in _unchangedNaturalLanguageAllowlistByReason.values) {
    if (locales[locale]?.contains(location) ?? false) return true;
  }
  return false;
}

Map<String, int> _structuralDelimiterCounts(String value) {
  final Map<String, int> counts = <String, int>{};
  for (int index = 0; index < value.length; index++) {
    final String character = value[index];
    if (!_structuralDelimiters.contains(character)) continue;
    counts[character] = (counts[character] ?? 0) + 1;
  }
  return counts;
}

bool _multisetsEqual(Map<String, int> left, Map<String, int> right) {
  if (left.length != right.length) return false;
  for (final MapEntry<String, int> entry in left.entries) {
    if (right[entry.key] != entry.value) return false;
  }
  return true;
}

String _leadingWhitespace(String value) =>
    _leadingWhitespacePattern.firstMatch(value)!.group(0)!;

String _trailingWhitespace(String value) =>
    _trailingWhitespacePattern.firstMatch(value)!.group(0)!;
