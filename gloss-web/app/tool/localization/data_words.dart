/// Sentences that stand in data: schemas, maps, lists and shipped files.
part of '../localization_catalog.dart';

void _collectSchema(
  GlossJsonNode node,
  Set<String> messages,
  Set<GlossJsonNode> visited,
) {
  if (!visited.add(node)) return;
  if (node is GlossJsonArray) {
    _addMessage(messages, node.itemTitle);
    _addMessage(messages, node.itemSummary);
    for (final GlossJsonValue value in node.itemValues) {
      _addMessage(messages, value.summary);
    }
    final GlossJsonNode? item = node.item;
    if (item != null) _collectSchema(item, messages, visited);
    return;
  }
  final GlossJsonObject object = node as GlossJsonObject;
  _addMessage(messages, object.openKeyTitle);
  _addMessage(messages, object.openKeySummary);
  if (object.openKeyNode case final GlossJsonNode value) {
    _collectSchema(value, messages, visited);
  }
  for (final GlossJsonField field in object.fields) {
    _collectSchemaField(field, messages, visited);
  }
  for (final List<GlossJsonField> fields in object.variants.values) {
    for (final GlossJsonField field in fields) {
      _collectSchemaField(field, messages, visited);
    }
  }
}

void _collectSchemaField(
  GlossJsonField field,
  Set<String> messages,
  Set<GlossJsonNode> visited,
) {
  _addMessage(messages, field.title);
  _addMessage(messages, field.summary);
  for (final GlossJsonValue value in field.values) {
    _addMessage(messages, value.summary);
  }
  final GlossJsonNode? child = field.node;
  if (child != null) _collectSchema(child, messages, visited);
}

void _collectFiniteDartMetadata(Directory root, Set<String> messages) {
  final List<String> paths = <String>[
    '${root.path}/lib/config/defaults.dart',
    '${root.path}/lib/config/links.dart',
    '${root.path}/lib/logic/preview_sim_controls.dart',
  ];
  final Directory doctype = Directory('${root.path}/lib/doctype');
  for (final FileSystemEntity entity in doctype.listSync()) {
    if (entity is File && entity.path.endsWith('_document_type.dart')) {
      paths.add(entity.path);
    }
  }
  for (final String path in paths) {
    final String source = File(path).readAsStringSync();
    _collectNamedString(source, messages, <String>{
      'title',
      'body',
      'hint',
      'label',
      'name',
      'description',
      'detail',
      'note',
      'idFormat',
    });
    _collectGetterStrings(source, messages, <String>{
      'noun',
      'pluralLabel',
      'codeShapeError',
    });
    if (path.endsWith('/defaults.dart')) {
      for (final String name in <String>[
        'huiComponentTypeDescriptions',
        'huiIconTypeDescriptions',
        'previewElementTypeDescriptions',
      ]) {
        _collectStringMapValues(source, messages, name);
      }
    }
    if (path.endsWith('/preview_sim_controls.dart')) {
      _collectStringMapValues(source, messages, '_varLabels');
      _collectStringMapValues(source, messages, '_categoryLabels');
    }
  }
}

void _collectStringMapValues(String source, Set<String> messages, String name) {
  final RegExpMatch? declaration = RegExp('\\b$name\\s*=').firstMatch(source);
  if (declaration == null) return;
  final int open = source.indexOf('{', declaration.end);
  if (open < 0) return;
  final int close = _matchingDelimiter(source, open, '{', '}');
  if (close < 0) return;
  int cursor = open + 1;
  while (cursor < close) {
    cursor = _skipTrivia(source, cursor);
    final _DartString? key = _readAdjacentStrings(source, cursor);
    if (key == null) {
      cursor++;
      continue;
    }
    cursor = _skipTrivia(source, key.end);
    if (cursor >= close || source[cursor] != ':') {
      cursor = key.end;
      continue;
    }
    cursor = _skipTrivia(source, cursor + 1);
    final _DartString? value = _readAdjacentStrings(source, cursor);
    if (value == null) continue;
    if (!value.interpolated) _addMessage(messages, value.value);
    cursor = value.end;
  }
}

void _collectNamedString(
  String source,
  Set<String> messages,
  Set<String> names,
) {
  final RegExp pattern = RegExp('\\b(${names.join('|')})\\s*:');
  for (final RegExpMatch match in pattern.allMatches(source)) {
    final _DartString? literal = _readAdjacentStrings(
      source,
      _skipTrivia(source, match.end),
    );
    if (literal != null && !literal.interpolated) {
      _addMessage(messages, literal.value);
    }
  }
}

void _collectGetterStrings(
  String source,
  Set<String> messages,
  Set<String> names,
) {
  final RegExp pattern = RegExp(
    'String\\??\\s+get\\s+(${names.join('|')})\\s*=>',
  );
  for (final RegExpMatch match in pattern.allMatches(source)) {
    final _DartString? literal = _readAdjacentStrings(
      source,
      _skipTrivia(source, match.end),
    );
    if (literal != null && !literal.interpolated) {
      _addMessage(messages, literal.value);
    }
  }
}

void _collectPreviewVariableDescriptions(Directory root, Set<String> messages) {
  final File file = File(
    '${root.path}/../web/web/assets/catalog/preview-variables.json',
  );
  final Object? decoded = jsonDecode(file.readAsStringSync());
  void visit(Object? value) {
    if (value is List<Object?>) {
      for (final Object? item in value) {
        visit(item);
      }
      return;
    }
    if (value is! Map<String, Object?>) return;
    final Object? description = value['description'];
    if (description is String) _addMessage(messages, description);
    for (final Object? child in value.values) {
      visit(child);
    }
  }

  visit(decoded);
}

Map<String, String> _readEnglishPreviewMessages(Directory root) {
  final File file = File(
    '${root.path}/../web/web/assets/catalog/preview-lang-en.json',
  );
  final Object? decoded = jsonDecode(file.readAsStringSync());
  if (decoded is! Map<String, Object?>) {
    throw FormatException('${file.path} must contain an object.');
  }
  return _stringMap(decoded['messages']);
}
