/// Checks what a translation has to keep: names in braces, code, colours.
part of '../localization_catalog.dart';

RegExp? _forbiddenScript(String locale) => switch (locale) {
  'en_US' ||
  'de_DE' ||
  'es_ES' ||
  'fi_FI' ||
  'fr_FR' ||
  'it_IT' ||
  'lt_LT' ||
  'nl_NL' ||
  'pl_PL' ||
  'pt_PT' ||
  'tr_TR' ||
  'vi_VI' => RegExp(
    r'[\p{Script=Cyrillic}\p{Script=Hebrew}\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}\p{Script=Hangul}]',
    unicode: true,
  ),
  'he_IL' => RegExp(
    r'[\p{Script=Cyrillic}\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}\p{Script=Hangul}]',
    unicode: true,
  ),
  'ru_RU' => RegExp(
    r'[\p{Script=Hebrew}\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}\p{Script=Hangul}]',
    unicode: true,
  ),
  'ja-JP' => RegExp(
    r'[\p{Script=Cyrillic}\p{Script=Hebrew}\p{Script=Hangul}]',
    unicode: true,
  ),
  'ko_KR' => RegExp(
    r'[\p{Script=Cyrillic}\p{Script=Hebrew}\p{Script=Hiragana}\p{Script=Katakana}]',
    unicode: true,
  ),
  'zh_CN' || 'zh_TW' => RegExp(
    r'[\p{Script=Cyrillic}\p{Script=Hebrew}\p{Script=Hiragana}\p{Script=Katakana}\p{Script=Hangul}]',
    unicode: true,
  ),
  _ => null,
};

void _validateTranslation(
  String locale,
  String location,
  String english,
  String translated,
  List<String> errors,
) {
  if (translated.trim().isEmpty) {
    errors.add('$location is empty.');
    return;
  }
  if (!_multisetsEqual(
    _placeholderCounts(english),
    _placeholderCounts(translated),
  )) {
    errors.add('$location has different placeholders.');
  }
  if (!_skipsProtectedTokenParity(location) &&
      !_isVisibleQuotedSample(english) &&
      !_multisetsEqual(
        _protectedTokenCounts(english),
        _protectedTokenCounts(translated),
      )) {
    errors.add('$location changed a protocol or code token.');
  }
  for (final MapEntry<String, int> entry in _contextualCodeTokenCounts(
    english,
  ).entries) {
    if (_literalTokenCount(translated, entry.key) < entry.value) {
      errors.add('$location changed a contextual code identifier.');
      break;
    }
  }
  if (!_multisetsEqual(
    _structuralDelimiterCounts(english),
    _structuralDelimiterCounts(translated),
  )) {
    errors.add('$location changed structural delimiters.');
  }
  if (_leadingWhitespace(english) != _leadingWhitespace(translated) ||
      _trailingWhitespace(english) != _trailingWhitespace(translated)) {
    errors.add('$location changed leading or trailing whitespace.');
  }
  _validateEnglishResidue(locale, location, english, translated, errors);
}

const Set<String> _localizedCodeLikeLocations = <String>{
  'messages["CLOSED"]',
  'contexts["history.boolean.true"]',
  'contexts["history.boolean.false"]',
  'contexts["sound_category.music"]',
  'messages["Preview false icon"]',
  'messages["Preview the false icon"]',
  'messages["Preview true icon"]',
  'messages["Preview the true icon"]',
};

bool _skipsProtectedTokenParity(String location) =>
    _localizedCodeLikeLocations.contains(location) ||
    location.startsWith('plurals["export.missing_image_count"].') ||
    location ==
        'messages["Velocity removed per tick in water. Clamped to 0..1."]';

void _validateKeys(
  String location,
  Iterable<String> actual,
  Iterable<String> expected,
  List<String> errors,
) {
  final Set<String> actualSet = actual.toSet();
  final Set<String> expectedSet = expected.toSet();
  final List<String> missing = expectedSet.difference(actualSet).toList()
    ..sort();
  final List<String> extra = actualSet.difference(expectedSet).toList()..sort();
  if (missing.isNotEmpty) {
    errors.add('$location is missing ${missing.join(', ')}.');
  }
  if (extra.isNotEmpty) {
    errors.add('$location has extra ${extra.join(', ')}.');
  }
}

Map<String, int> _placeholderCounts(String value) {
  final Map<String, int> counts = <String, int>{};
  for (final RegExpMatch match in _placeholderPattern.allMatches(value)) {
    final String name = match.group(1)!;
    counts[name] = (counts[name] ?? 0) + 1;
  }
  return counts;
}

const String _structuralDelimiters = '[]{}<>|';

final RegExp _placeholderPattern = RegExp(r'\{([a-z][a-zA-Z0-9_]*)\}');

final RegExp _placeholderTokenPattern = RegExp(r'\{[a-z][a-zA-Z0-9_]*\}');

final RegExp _translationMarkerPattern = RegExp(
  r'(?:HUIKEEP|HUITOKEN|ZXQVTKN|XYZ\d{4}XYZ|QQQ\d{4}QQQ)',
  caseSensitive: false,
);

final RegExp _untranslatedDomainMarkerPattern = RegExp(
  r'\b(?:in-game|human player|pointer hover|distance in blocks|game ticks?|game)\b',
  caseSensitive: false,
);

final RegExp _doubledDomainMarkerPattern = RegExp(
  r'\b(in-game|game|human|player|item|skin|tick)(?:[\s-]+\1)\b',
  caseSensitive: false,
);

final RegExp _hexColorPattern = RegExp(r'#[0-9A-Fa-f]{3,8}\b');

final RegExp _repeatedCharacterPattern = RegExp(
  r'([^0-9])\1{7,}',
  dotAll: true,
);

final RegExp _repeatedWordPattern = RegExp(
  r'\b([\p{L}\p{N}]{2,})(?:[\s,;:|/·—–-]+\1){2,}\b',
  caseSensitive: false,
  unicode: true,
);

final RegExp _legacyColorCodePattern = RegExp(r'&[0-9A-FK-ORa-fk-or]');

final RegExp _playerWordPattern = RegExp(r'\bplayer\b');

final RegExp _skinWordPattern = RegExp(r'\bskins?\b');

final RegExp _tickWordPattern = RegExp(r'\bticks?\b');

final RegExp _hoverWordPattern = RegExp(r'\bhover(?:ed|ing)?\b');

final RegExp _smeltWordPattern = RegExp(r'\bsmelt(?:s|ed|ing)?\b');

final RegExp _brewWordPattern = RegExp(r'\bbrew(?:s|ed|ing)?\b');

final RegExp _menuWordPattern = RegExp(r'\bmenus?\b');

final RegExp _panelWordPattern = RegExp(r'\bpanels?\b');

final RegExp _itemWordPattern = RegExp(r'\bitems?\b');

final RegExp _pitchWordPattern = RegExp(r'\bpitch\b');

final RegExp _hebrewSkinTermPattern = RegExp(
  r'(?<![\p{L}])(?:ה|ל|ב)?עור(?![\p{L}])',
  unicode: true,
);

final RegExp _finnishPlayerTermPattern = RegExp(
  r'(?<![\p{L}])soittim',
  unicode: true,
);

final RegExp _callableIdentifierPattern = RegExp(
  r'\b([A-Za-z][A-Za-z0-9_]*)(?=\()',
);

final RegExp _identifierPattern = RegExp(r'\b[A-Za-z][A-Za-z0-9_]*\b');

final RegExp _naturalLanguageWordPattern = RegExp(
  r"\p{L}+(?:['’]\p{L}+)?",
  unicode: true,
);

final RegExp _leadingWhitespacePattern = RegExp(r'^\s*');

final RegExp _trailingWhitespacePattern = RegExp(r'\s*$');

final RegExp _whitespacePattern = RegExp(r'\s');

final Map<String, RegExp> _literalTokenPatterns = <String, RegExp>{};

RegExp _literalTokenPattern(String token) => _literalTokenPatterns.putIfAbsent(
  token,
  () => RegExp('(?<![A-Za-z0-9_])${RegExp.escape(token)}(?![A-Za-z0-9_])'),
);

final RegExp _protectedTokenPattern = RegExp(
  r'\{\{.*?\}\}|%[^%\s]+%|\|[^|\n]+\||`[^`\n]+`|https?://[A-Za-z0-9_./?=&%#:+~-]+|'
  r'(?:&[0-9A-FK-ORa-fk-or])+Gloss|'
  r'(?:/gloss|/hui)/[A-Za-z0-9][A-Za-z0-9_-]*|'
  r'(?:/gloss|/hui|/holoui)(?:\s+(?:item|menu|hologram))?(?:\s+(?:export|status|close|new|open|create|edit))?(?:\s+<[^>\n]+>)?(?:\s+\[[^\]\n]+\])?|'
  r'(?:plugins/Gloss|VolmitSoftware/docs|animations|shops|real-drops|menus|images)(?:/[A-Za-z0-9_{}<>-]+(?:\.[A-Za-z0-9_{}<>-]+)?)+/?|'
  r'(?:VolmitSoftware|volmit)\.com|'
  r'\b(?:Gloss|HoloUI|Paper|Bukkit|Folia|Mojang|TextDisplay|BungeeCord|Velocity|ViaVersion|EssentialsX|PlaceholderAPI|MiniMessage|IndexedDB|localStorage|Java|Dart|React|Iris|Volmit|VolmLib|GitHub|Discord|CraftEngine|ItemsAdder|Oraxen|Nexo|MMOItems|ExecutableItems|EcoItems|Slimefun|MythicMobs|HeadDatabase)\b|'
  r'''(?:"[A-Za-z0-9_.*:/+<>-]+"|'[A-Za-z0-9_.*:/+<>-]+')|'''
  r'\b[a-z][a-z0-9_.-]*:[a-z][a-z0-9_.*{}<>-]*\b|'
  r':[A-Za-z0-9_{}<>-]+:|U\+[A-Fa-f0-9X]+|\d+(?:\.\d+){1,}\+?|\d+(?:-by-|x)\d+|'
  r'[A-Za-z0-9_{}<>-]+\.(?:json|ya?ml|png|gif|zip|java|dart|md|txt|css|net)|'
  r'(?:gloss|ui|cell|label|vars|script|inventory|animation|minecraft|surge|player|papi|preview)(?:\.[A-Za-z0-9_*{}<>-]+)+|'
  r'(?:\bvip\b|\b(?:true|false|null|motd)\b|\b[A-Za-z0-9_]+\*)|'
  r'[A-Za-z][A-Za-z0-9]*_[A-Za-z0-9_]+|'
  r'[A-Z][A-Z0-9_]{2,}|'
  r'[a-z]+(?:[A-Z][A-Za-z0-9]*)+|'
  r'<[^>\n]+>|&[0-9A-FK-ORa-fk-or]|#[0-9A-Fa-f]{3,8}',
);

final Map<String, Map<String, int>> _protectedTokenCountsCache =
    <String, Map<String, int>>{};

Map<String, int> _protectedTokenCounts(String value) =>
    _protectedTokenCountsCache.putIfAbsent(
      value,
      () => _computeProtectedTokenCounts(value),
    );

Map<String, int> _computeProtectedTokenCounts(String value) {
  final Map<String, int> counts = <String, int>{};
  for (final RegExpMatch match in _protectedTokenPattern.allMatches(value)) {
    final String token = match.group(0)!;
    counts[token] = (counts[token] ?? 0) + 1;
  }
  return counts;
}

final Map<String, Map<String, int>> _contextualCodeTokenCountsCache =
    <String, Map<String, int>>{};

Map<String, int> _contextualCodeTokenCounts(String english) =>
    _contextualCodeTokenCountsCache.putIfAbsent(
      english,
      () => _computeContextualCodeTokenCounts(english),
    );

Map<String, int> _computeContextualCodeTokenCounts(String english) {
  final Map<String, int> counts = <String, int>{};
  void add(String token) {
    counts[token] = (counts[token] ?? 0) + 1;
  }

  for (final RegExpMatch match in _callableIdentifierPattern.allMatches(
    english,
  )) {
    add(match.group(1)!);
  }
  for (final String heading in <String>['Accepted values:', 'Functions:']) {
    int cursor = 0;
    while (true) {
      final int start = english.indexOf(heading, cursor);
      if (start < 0) break;
      final int valueStart = start + heading.length;
      final int period = english.indexOf('.', valueStart);
      final int end = period < 0 ? english.length : period;
      for (final RegExpMatch match in _identifierPattern.allMatches(
        english.substring(valueStart, end),
      )) {
        add(match.group(0)!);
      }
      cursor = end;
    }
  }
  if (english.contains('DROP_SCRIPT_FORMAT.md') &&
      english.contains('Variables include t, age, index, count, amount')) {
    for (final String token in <String>[
      't',
      'age',
      'index',
      'count',
      'amount',
      'onGround',
      'settled',
      'phase',
      'stateTime',
      'impactSpeed',
      'inWater',
      'inLava',
      'bounces',
      'velocityX',
      'velocityY',
      'velocityZ',
      'speed',
      'height',
      'blockLight',
      'skyLight',
      'random',
      'material',
      'isBlock',
      'isFlat',
      'isThin',
      'pi',
      'materialIs',
      'name',
      'materialMatches',
      'glob',
      'DROP_SCRIPT_FORMAT.md',
    ]) {
      counts.putIfAbsent(token, () => 1);
    }
  }
  return counts;
}

int _literalTokenCount(String value, String token) =>
    _literalTokenPattern(token).allMatches(value).length;
