/// Finds the sentences of the interface in Dart source.
part of '../localization_catalog.dart';

/// Every sentence of the program. New code says them with `huiText`,
/// `huiTextKey`, `huiPlural`, `Words` or `Words.of`; the other rules are for the checks and
/// stores that carry a sentence in an exception or a problem.
LocalizationSource collectLocalizationSource(Directory root) {
  final Set<String> messages = <String>{};
  final Map<String, String> contexts = <String, String>{};
  final Map<String, Map<String, String>> plurals =
      <String, Map<String, String>>{};

  final List<FileSystemEntity> files = <FileSystemEntity>[
    for (final String folder in const <String>['lib', '../web/lib'])
      ...Directory('${root.path}/$folder').listSync(recursive: true),
  ];
  for (final FileSystemEntity entity in files) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    if (entity.path.contains(
      '${Platform.pathSeparator}l10n${Platform.pathSeparator}',
    )) {
      continue;
    }
    final String source = entity.readAsStringSync();
    final String path = _libraryOf(entity, source);
    _collectCalls(source, messages, contexts, plurals, path);
    if (path.endsWith(
      '${Platform.pathSeparator}entity_overlay_validation.dart',
    )) {
      _collectLiteralArgumentAt(source, messages, '_error', 2, path);
    }
    _collectNamedString(source, messages, <String>{'message', 'fix'});
    _collectFirstLiteralArgument(source, messages, 'HuiFormatException');
    _collectFirstLiteralArgument(
      source,
      messages,
      'PExprException',
      rejectInterpolated: true,
      path: path,
    );
    _collectFirstLiteralArgument(
      source,
      messages,
      'JsonParseResult.failure',
      rejectInterpolated: true,
      path: path,
    );
    _collectLiteralArgumentAt(
      source,
      messages,
      'PreviewVarProblem',
      1,
      path,
      requireLiteral: true,
      skipFieldFormalConstructor: true,
    );
    if (path.endsWith('${Platform.pathSeparator}validation.dart')) {
      _collectLiteralArgumentAt(source, messages, '_add', 2, path);
    }
    if (path.endsWith('${Platform.pathSeparator}real_drop_script.dart')) {
      _collectLiteralArgumentAt(source, messages, '_add', 2, path);
      _collectStrictNamedString(source, messages, <String>{
        'message',
        'fix',
      }, path);
    }
    _collectAssignedString(source, messages, <String>{
      '_lastError',
      '_lastFailure',
      '_indexedDbUnavailable',
    });
    _collectLiteralArguments(source, messages, 'WorkspaceRepositoryCorruption');
    if (path.endsWith('${Platform.pathSeparator}workspace.dart')) {
      _collectNamedString(source, messages, <String>{
        'warning',
        'error',
        'fallbackError',
      });
      _collectFirstLiteralArgument(source, messages, '_workspaceText');
      _collectFirstLiteralArgument(source, messages, '_FutureWorkspaceVersion');
    }
    if (path.endsWith('${Platform.pathSeparator}workspace_panel.dart')) {
      _collectAssignedString(source, messages, <String>{'warning'});
      _collectLiteralArguments(source, messages, 'WorkspacePanelDecodeResult');
    }
    if (path.endsWith('${Platform.pathSeparator}editor_store.dart')) {
      _collectStringCollectionInitializer(
        source,
        messages,
        '_directHistoryLabels',
      );
      for (final String helper in <String>[
        '_fail',
        '_inform',
        '_Typed.words',
      ]) {
        _collectFirstLiteralArgument(source, messages, helper);
      }
    }
    if (path.endsWith('${Platform.pathSeparator}editor_sync.dart')) {
      _collectRequiredThrownMessage(
        source,
        messages,
        'EditorSyncFailure',
        path,
      );
      _collectRequiredThrownMessage(
        source,
        messages,
        'EditorSyncConflict',
        path,
      );
      _collectLiteralArguments(source, messages, 'super');
      _collectFirstLiteralArgument(source, messages, 'FormatException');
    }
    if (path.endsWith('${Platform.pathSeparator}workspace.dart') ||
        path.endsWith('${Platform.pathSeparator}workspace_route.dart') ||
        path.endsWith('${Platform.pathSeparator}panel_setup.dart') ||
        entity.path.endsWith('${Platform.pathSeparator}imports.dart')) {
      _collectFirstLiteralArgument(source, messages, 'FormatException');
    }
    if (path.endsWith('${Platform.pathSeparator}workspace_bundle.dart') ||
        path.endsWith('${Platform.pathSeparator}workspace_route.dart')) {
      _collectNamedString(source, messages, <String>{'error'});
    }
    if (path.endsWith('${Platform.pathSeparator}workspace_bundle.dart')) {
      _collectFirstLiteralArgument(
        source,
        messages,
        'WorkspaceBundleImportResult.failure',
      );
    }
  }

  for (final HuiFieldDoc doc in <HuiFieldDoc>[
    ...huiFieldDocs.values,
    ...huiGeneratedFieldDocs.values,
  ]) {
    _addMessage(messages, doc.title);
    _addMessage(messages, doc.body);
  }

  final Set<GlossJsonNode> visited = Set<GlossJsonNode>.identity();
  for (final GlossJsonObject schema in glossJsonSchemas.values) {
    _collectSchema(schema, messages, visited);
  }
  for (final GlossJsonType type in GlossJsonType.values) {
    _addMessage(messages, type.label);
  }

  for (final HuiTemplate template in huiTemplates) {
    _addMessage(messages, template.name);
    _addMessage(messages, template.description);
    if (template.detail case final String detail) {
      _addMessage(messages, detail);
    }
  }
  for (final HuiPreviewTemplate template in huiPreviewTemplates) {
    _addMessage(messages, template.name);
    _addMessage(messages, template.description);
    if (template.detail case final String detail) {
      _addMessage(messages, detail);
    }
  }
  for (final ShowcaseDrop drop in showcaseDrops) {
    _addMessage(messages, drop.displayName);
  }

  _collectFiniteDartMetadata(root, messages);
  _collectPreviewVariableDescriptions(root, messages);
  _addMessage(messages, huiDocumentTitleSource);
  _addMessage(messages, huiDocumentDescriptionSource);

  final Map<String, String> previewMessages = _readEnglishPreviewMessages(root);
  return LocalizationSource(
    messages: _sortedStringMap(<String, String>{
      for (final String message in messages) message: message,
    }),
    contexts: _sortedStringMap(contexts),
    plurals: <String, Map<String, String>>{
      for (final String key in plurals.keys.toList()..sort())
        key: _sortedStringMap(plurals[key]!),
    },
    previewMessages: _sortedStringMap(previewMessages),
  );
}

final RegExp _partOf = RegExp(r"^part of '([^']+)';", multiLine: true);

/// The library of a file. Some rules go by its name, and a part follows the
/// rules of its library.
String _libraryOf(File file, String source) =>
    switch (_partOf.firstMatch(source)?.group(1)) {
      final String owner => file.uri.resolve(owner).toFilePath(),
      null => file.path,
    };

void _collectFirstLiteralArgument(
  String source,
  Set<String> messages,
  String callName, {
  bool rejectInterpolated = false,
  String? path,
}) {
  for (final _Call call in _callsNamed(source, callName)) {
    final _DartString? literal = _readAdjacentStrings(
      source,
      _skipTrivia(source, call.openParenthesis + 1),
    );
    if (literal == null) continue;
    if (literal.interpolated) {
      if (rejectInterpolated) {
        throw FormatException(
          '$callName must use a placeholder template, not interpolation, '
          'in $path.',
        );
      }
      continue;
    }
    _addMessage(messages, literal.value);
  }
}

void _collectLiteralArgumentAt(
  String source,
  Set<String> messages,
  String callName,
  int argumentIndex,
  String path, {
  bool requireLiteral = false,
  bool skipFieldFormalConstructor = false,
}) {
  for (final _Call call in _callsNamed(source, callName)) {
    int cursor = call.openParenthesis + 1;
    cursor = _skipTrivia(source, cursor);
    if (skipFieldFormalConstructor && source.startsWith('this.', cursor)) {
      continue;
    }
    bool foundArgument = false;
    for (int index = 0; index <= argumentIndex; index++) {
      cursor = _skipTrivia(source, cursor);
      if (cursor >= call.closeParenthesis) break;
      final int end = _firstArgumentEnd(source, cursor, call.closeParenthesis);
      if (index == argumentIndex) {
        foundArgument = true;
        final _DartString? literal = _readAdjacentStrings(source, cursor);
        if (literal != null) {
          if (literal.interpolated) {
            throw FormatException(
              '$callName argument ${argumentIndex + 1} must use a '
              'placeholder template, not interpolation, in $path.',
            );
          }
          _addMessage(messages, literal.value);
        } else if (requireLiteral) {
          throw FormatException(
            '$callName argument ${argumentIndex + 1} must be a literal '
            'placeholder template in $path.',
          );
        }
        break;
      }
      cursor = end + 1;
    }
    if (requireLiteral && !foundArgument) {
      throw FormatException(
        '$callName must provide literal argument ${argumentIndex + 1} in '
        '$path.',
      );
    }
  }
}

void _collectAssignedString(
  String source,
  Set<String> messages,
  Set<String> names,
) {
  final RegExp pattern = RegExp('\\b(${names.join('|')})\\s*(?:\\?\\?=|=)');
  for (final RegExpMatch match in pattern.allMatches(source)) {
    final _DartString? literal = _readAdjacentStrings(
      source,
      _skipTrivia(source, match.end),
    );
    if (literal != null) {
      if (!literal.interpolated) _addMessage(messages, literal.value);
      continue;
    }
    final int end = _statementEnd(source, match.end);
    if (end < 0) continue;
    final String expression = source.substring(match.end, end);
    if (!expression.contains('??') &&
        !RegExp(r'\?[^?]*:').hasMatch(expression)) {
      continue;
    }
    _collectLiteralStringsInRange(source, messages, match.end, end);
  }
}

void _collectStrictNamedString(
  String source,
  Set<String> messages,
  Set<String> names,
  String path,
) {
  final RegExp pattern = RegExp('\\b(${names.join('|')})\\s*:');
  for (final RegExpMatch match in pattern.allMatches(source)) {
    final _DartString? literal = _readAdjacentStrings(
      source,
      _skipTrivia(source, match.end),
    );
    if (literal == null) continue;
    if (literal.interpolated) {
      throw FormatException(
        '${match.group(1)} must use a placeholder template, not '
        'interpolation, in $path.',
      );
    }
    _addMessage(messages, literal.value);
  }
}

void _collectLiteralArguments(
  String source,
  Set<String> messages,
  String callName,
) {
  for (final _Call call in _callsNamed(source, callName)) {
    int cursor = call.openParenthesis + 1;
    while (cursor < call.closeParenthesis) {
      final _DartString? literal = _readString(source, cursor);
      if (literal != null) {
        if (!literal.interpolated) _addMessage(messages, literal.value);
        cursor = literal.end;
        continue;
      }
      if (source.startsWith('//', cursor)) {
        final int newline = source.indexOf('\n', cursor + 2);
        cursor = newline < 0 ? call.closeParenthesis : newline + 1;
        continue;
      }
      if (source.startsWith('/*', cursor)) {
        final int close = source.indexOf('*/', cursor + 2);
        cursor = close < 0 ? call.closeParenthesis : close + 2;
        continue;
      }
      cursor++;
    }
  }
}

void _collectRequiredThrownMessage(
  String source,
  Set<String> messages,
  String callName,
  String path,
) {
  for (final _Call call in _thrownCallsNamed(source, callName)) {
    final int start = _skipTrivia(source, call.openParenthesis + 1);
    final _DartString? literal = _readAdjacentStrings(source, start);
    if (literal != null) {
      if (literal.interpolated) {
        throw FormatException(
          '$callName must use a placeholder template, not interpolation, '
          'in $path.',
        );
      }
      _addMessage(messages, literal.value);
      continue;
    }
    final int end = _firstArgumentEnd(source, start, call.closeParenthesis);
    final String expression = source.substring(start, end).trim();
    if (expression.startsWith('_errorMessage(')) continue;
    if (expression.startsWith('workspace.lastError ??') ||
        expression.startsWith('images.lastError ??')) {
      _collectLiteralStringsInRange(source, messages, start, end);
      continue;
    }
    throw FormatException(
      '$callName must use literal English text in $path: $expression',
    );
  }
}

void _collectStringCollectionInitializer(
  String source,
  Set<String> messages,
  String name,
) {
  final RegExpMatch? declaration = RegExp('\\b$name\\s*=').firstMatch(source);
  if (declaration == null) return;
  final int brace = source.indexOf('{', declaration.end);
  final int bracket = source.indexOf('[', declaration.end);
  final int open = brace < 0
      ? bracket
      : bracket < 0
      ? brace
      : brace < bracket
      ? brace
      : bracket;
  if (open < 0) return;
  final String openCharacter = source[open];
  final String closeCharacter = openCharacter == '{' ? '}' : ']';
  final int close = _matchingDelimiter(
    source,
    open,
    openCharacter,
    closeCharacter,
  );
  if (close < 0) return;
  _collectLiteralStringsInRange(source, messages, open + 1, close);
}

void _collectLiteralStringsInRange(
  String source,
  Set<String> messages,
  int start,
  int end,
) {
  int cursor = start;
  while (cursor < end) {
    final _DartString? literal = _readString(source, cursor);
    if (literal != null) {
      if (!literal.interpolated) _addMessage(messages, literal.value);
      cursor = literal.end;
      continue;
    }
    cursor++;
  }
}

void _collectCalls(
  String source,
  Set<String> messages,
  Map<String, String> contexts,
  Map<String, Map<String, String>> plurals,
  String path,
) {
  for (final _Call call in <_Call>[
    ..._callsNamed(source, 'huiText'),
    ..._callsNamed(source, 'Words'),
  ]) {
    final _DartString? literal = _readAdjacentStrings(
      source,
      _skipTrivia(source, call.openParenthesis + 1),
    );
    if (literal == null) continue;
    if (literal.interpolated) {
      throw FormatException(
        'A sentence takes placeholders, not interpolation, in $path.',
      );
    }
    _addMessage(messages, literal.value);
  }
  for (final _Call call in <_Call>[
    ..._callsNamed(source, 'huiTextKey'),
    ..._callsNamed(source, 'Words.of'),
  ]) {
    final _DartString? id = _readAdjacentStrings(
      source,
      _skipTrivia(source, call.openParenthesis + 1),
    );
    if (id == null || id.interpolated) {
      throw FormatException('huiTextKey must use a literal id in $path.');
    }
    final int comma = _skipTrivia(source, id.end);
    if (comma >= source.length || source[comma] != ',') {
      throw FormatException('huiTextKey is missing English text in $path.');
    }
    final _DartString? english = _readAdjacentStrings(
      source,
      _skipTrivia(source, comma + 1),
    );
    if (english == null || english.interpolated) {
      throw FormatException(
        'huiTextKey ${id.value} must use literal English text in $path.',
      );
    }
    final String? previous = contexts[id.value];
    if (previous != null && previous != english.value) {
      throw FormatException('Conflicting huiTextKey English for ${id.value}.');
    }
    contexts[id.value] = english.value;
  }
  for (final _Call call in _callsNamed(source, 'huiPlural')) {
    final int keyOffset = _skipTrivia(source, call.openParenthesis + 1);
    final _DartString? key = _readAdjacentStrings(source, keyOffset);
    if (key == null || key.interpolated) {
      final int argumentEnd = _firstArgumentEnd(
        source,
        keyOffset,
        call.closeParenthesis,
      );
      final String expression = source.substring(keyOffset, argumentEnd).trim();
      final bool explicitIssueRelay =
          (path.endsWith('${Platform.pathSeparator}validation.dart') &&
              expression == 'pluralKey') ||
          (path.endsWith('${Platform.pathSeparator}real_drop_script.dart') &&
              expression == 'key') ||
          (path.endsWith('${Platform.pathSeparator}workspace.dart') &&
              expression == 'key');
      if (explicitIssueRelay) continue;
      throw FormatException('huiPlural must use a literal key in $path.');
    }
    final Map<String, String> forms = <String, String>{};
    for (final String form in <String>[
      'zero',
      'one',
      'two',
      'few',
      'many',
      'other',
    ]) {
      final RegExpMatch? named = RegExp('\\b${form}English\\s*:').firstMatch(
        source.substring(call.openParenthesis + 1, call.closeParenthesis),
      );
      if (named == null) continue;
      final int valueOffset = call.openParenthesis + 1 + named.end;
      final _DartString? value = _readAdjacentStrings(
        source,
        _skipTrivia(source, valueOffset),
      );
      if (value == null || value.interpolated) {
        throw FormatException(
          '${form}English for ${key.value} must be a literal in $path.',
        );
      }
      forms[form] = value.value;
    }
    if (!forms.containsKey('one') || !forms.containsKey('other')) {
      throw FormatException(
        'huiPlural ${key.value} needs oneEnglish and otherEnglish in $path.',
      );
    }
    final Map<String, String>? previous = plurals[key.value];
    if (previous != null && !_mapsEqual(previous, forms)) {
      throw FormatException('Conflicting huiPlural defaults for ${key.value}.');
    }
    plurals[key.value] = forms;
  }
  _collectWorkspacePluralCalls(source, plurals, path);
  for (final String callName in <String>[
    'HuiIssue.plural',
    'RealDropScriptIssue.plural',
  ]) {
    _collectNamedPluralCalls(source, plurals, path, callName);
  }
}

void _collectWorkspacePluralCalls(
  String source,
  Map<String, Map<String, String>> plurals,
  String path,
) {
  if (!path.endsWith('${Platform.pathSeparator}workspace.dart')) return;
  for (final _Call call in _callsNamed(source, '_workspacePlural')) {
    final int keyOffset = _skipTrivia(source, call.openParenthesis + 1);
    final _DartString? key = _readAdjacentStrings(source, keyOffset);
    if (key == null || key.interpolated) {
      final int keyEnd = _firstArgumentEnd(
        source,
        keyOffset,
        call.closeParenthesis,
      );
      final String expression = source.substring(keyOffset, keyEnd).trim();
      if (expression == 'String key') continue;
      throw FormatException(
        '_workspacePlural must use a literal key in $path.',
      );
    }
    final Map<String, String> forms = <String, String>{};
    for (final String form in <String>[
      'zero',
      'one',
      'two',
      'few',
      'many',
      'other',
    ]) {
      final RegExpMatch? named = RegExp('\\b${form}English\\s*:').firstMatch(
        source.substring(call.openParenthesis + 1, call.closeParenthesis),
      );
      if (named == null) continue;
      final int valueOffset = call.openParenthesis + 1 + named.end;
      final _DartString? value = _readAdjacentStrings(
        source,
        _skipTrivia(source, valueOffset),
      );
      if (value == null || value.interpolated) {
        throw FormatException(
          '${form}English for ${key.value} must be a literal in $path.',
        );
      }
      forms[form] = value.value;
    }
    if (!forms.containsKey('one') || !forms.containsKey('other')) {
      throw FormatException(
        '_workspacePlural ${key.value} needs oneEnglish and otherEnglish '
        'in $path.',
      );
    }
    final Map<String, String>? previous = plurals[key.value];
    if (previous != null && !_mapsEqual(previous, forms)) {
      throw FormatException(
        'Conflicting _workspacePlural defaults for ${key.value}.',
      );
    }
    plurals[key.value] = forms;
  }
}

void _collectNamedPluralCalls(
  String source,
  Map<String, Map<String, String>> plurals,
  String path,
  String callName,
) {
  for (final _Call call in _callsNamed(source, callName)) {
    final String arguments = source.substring(
      call.openParenthesis + 1,
      call.closeParenthesis,
    );
    final RegExpMatch? keyArgument = RegExp(r'\bpluralKey\s*:')
        .firstMatch(arguments);
    if (keyArgument == null) continue;
    final int keyOffset = _skipTrivia(
      source,
      call.openParenthesis + 1 + keyArgument.end,
    );
    final _DartString? key = _readAdjacentStrings(source, keyOffset);
    if (key == null || key.interpolated) {
      final int keyEnd = _firstArgumentEnd(
        source,
        keyOffset,
        call.closeParenthesis,
      );
      final String expression = source.substring(keyOffset, keyEnd).trim();
      if (callName == 'HuiIssue.plural' &&
          path.endsWith('${Platform.pathSeparator}real_drop_validation.dart') &&
          expression == 'pluralKey') {
        continue;
      }
      throw FormatException('$callName must use a literal pluralKey in $path.');
    }
    final Map<String, String> forms = <String, String>{};
    for (final String form in <String>[
      'zero',
      'one',
      'two',
      'few',
      'many',
      'other',
    ]) {
      final RegExpMatch? named = RegExp('\\b${form}English\\s*:')
          .firstMatch(arguments);
      if (named == null) continue;
      final _DartString? value = _readAdjacentStrings(
        source,
        _skipTrivia(source, call.openParenthesis + 1 + named.end),
      );
      if (value == null || value.interpolated) {
        throw FormatException(
          '${form}English for ${key.value} must be a literal in $path.',
        );
      }
      forms[form] = value.value;
    }
    if (!forms.containsKey('one') || !forms.containsKey('other')) {
      throw FormatException(
        '$callName ${key.value} needs oneEnglish and otherEnglish '
        'in $path.',
      );
    }
    final Map<String, String>? previous = plurals[key.value];
    if (previous != null && !_mapsEqual(previous, forms)) {
      throw FormatException('Conflicting $callName defaults for ${key.value}.');
    }
    plurals[key.value] = forms;
  }
}

void _addMessage(Set<String> messages, String? value) {
  if (value == null) return;
  if (value.trim().isNotEmpty) messages.add(value);
}

Map<String, String> _stringMap(Object? value) {
  if (value is! Map<String, Object?>) {
    throw const FormatException('Expected an object of strings.');
  }
  return <String, String>{
    for (final MapEntry<String, Object?> entry in value.entries)
      entry.key: entry.value as String,
  };
}

Map<String, Map<String, String>> _pluralMap(Object? value) {
  if (value is! Map<String, Object?>) {
    throw const FormatException('Expected a plural object.');
  }
  return <String, Map<String, String>>{
    for (final MapEntry<String, Object?> entry in value.entries)
      entry.key: _stringMap(entry.value),
  };
}

Map<String, String> _sortedStringMap(Map<String, String> values) =>
    <String, String>{
      for (final String key in values.keys.toList()..sort()) key: values[key]!,
    };

bool _mapsEqual(Map<String, String> left, Map<String, String> right) {
  if (left.length != right.length) return false;
  for (final MapEntry<String, String> entry in left.entries) {
    if (right[entry.key] != entry.value) return false;
  }
  return true;
}
