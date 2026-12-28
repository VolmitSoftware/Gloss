import 'dart:convert';
import 'dart:io';

import 'package:mcp_link/mcp_link.dart' show Json;

import '../support/gloss_repository.dart' show glossRepositoryFilePath;

/// A field of a file as the schema of the plugin names it, such as
/// `components[].data<button>.icon<text>.text`.
final class PluginField {
  PluginField._(this.path, this._file, this._node, this.leaf);

  final String path;
  final String _file;
  final Json _node;

  /// What the schema says of its values. Null for a definition that the same
  /// kind has shown field by field at another place.
  final Json? leaf;

  /// Every value it can have, or null when there are too many.
  List<Object?>? get values => switch (leaf) {
    {'enum': final List<Object?> all} => all,
    {'type': 'boolean'} => const <Object?>[false, true],
    _ => null,
  };

  /// The fields inside it for the [value] it has at [way].
  List<FieldPlace> placesIn(Object? value, List<Object> way) {
    if (leaf != null) return <FieldPlace>[(field: this, way: way)];
    final _Walk walk = _Walk(const <String>{}, isReal: true)
      ..visit(_file, _node, path, way, value, isOpen: true);
    return <FieldPlace>[
      for (final FieldPlace each in walk.found)
        if (each.field.leaf != null) each,
    ];
  }
}

/// Where a field stands in a document.
typedef FieldPlace = ({PluginField field, List<Object> way});

/// The fields of one kind, read from `schema/` of the plugin.
final class PluginFields {
  /// With a [root] only that definition of the [file].
  PluginFields(this.file, {this.root}) {
    final _Walk walk = _walk(isReal: false);
    byPath = <String, PluginField>{
      for (final FieldPlace each in walk.found) each.field.path: each.field,
    };
  }

  final String file;
  final String? root;
  late final Map<String, PluginField> byPath;

  static final Map<String, Json> _files = <String, Json>{
    for (final FileSystemEntity each in Directory(
      glossRepositoryFilePath('schema'),
    ).listSync())
      if (each.path.endsWith('.schema.json'))
        each.uri.pathSegments.last:
            jsonDecode(File(each.path).readAsStringSync()) as Json,
  };

  /// The files of all kinds, the one with the menus first.
  static final List<String> files = _files.keys.toList()
    ..sort((String a, String b) => _rank(a).compareTo(_rank(b)));
  static String _rank(String file) => file == 'gloss.schema.json' ? '' : file;

  /// The version a file of this kind has now. Menus and previews have none.
  static int? versionOf(String file) => switch (_files[file]!['properties']) {
    {'schemaVersion': {'const': final int version}} => version,
    _ => null,
  };

  _Walk _walk({required bool isReal, Json? document}) {
    // Actions have a table of their own.
    final _Walk walk = _Walk(
      root == null
          ? _shownBefore(file)
          : (_shownBefore(files[1])..remove(_action)),
      isReal: isReal,
      wholes: isReal
          ? <String>{
              for (final PluginField field in byPath.values)
                if (field.leaf == null) field.path,
            }
          : null,
    );
    walk.visit(
      file,
      root == null ? _files[file]! : <String, Object?>{r'$ref': root},
      '',
      const <Object>[],
      document,
    );
    return walk;
  }

  static const String _action = r'gloss.schema.json#/$defs/action';

  /// What the kinds before [file] show field by field, such as the style of a
  /// text, only has to be seen as a whole.
  static Set<String> _shownBefore(String file) {
    final Set<String> shown = <String>{_action};
    for (final String each in files) {
      if (each == file) break;
      shown.addAll(
        (_Walk(
          shown,
          isReal: false,
        )..visit(each, _files[each]!, '', const <Object>[], null))._shown,
      );
    }
    return shown;
  }

  /// Where the fields stand in [document]. An object that is not there still
  /// has its fields; a list has only what is in it.
  List<FieldPlace> placesIn(Json document) => <FieldPlace>[
    for (final FieldPlace each in _walk(isReal: true, document: document).found)
      (field: byPath[each.field.path] ?? each.field, way: each.way),
  ];

  static ({String key, String file, Json node}) _definition(
    String file,
    String reference,
  ) {
    final List<String> parts = reference.split('#');
    final String name = parts.first.split('/').last;
    final String target = switch (name) {
      '' => file,
      'schema.json' => 'gloss.schema.json',
      _ when _files.containsKey(name) => name,
      _ => 'gloss-$name',
    };
    Object? node = _files[target];
    for (final String step in parts.last.split('/')) {
      if (step.isNotEmpty) node = (node! as Json)[step];
    }
    return (key: '$target#${parts.last}', file: target, node: node! as Json);
  }
}

typedef _Part = ({String file, Json node, String? choice});

final class _Walk {
  _Walk(Set<String> shown, {required this.isReal, this.wholes})
    : _shown = <String>{...shown};

  /// The paths that only count as a whole, where the schema has been read.
  final Set<String>? wholes;

  final bool isReal;
  final Set<String> _shown;
  final List<FieldPlace> found = <FieldPlace>[];

  static const List<String> _choices = <String>['type', 'mode', 'trigger'];

  /// The definition that [node] names, by what it says: some files have a copy
  /// of one from another file.
  static String? _keyOf(String file, Json node) {
    String? key;
    String at = file;
    Json now = node;
    while (now[r'$ref'] is String) {
      final ({String key, String file, Json node}) to =
          PluginFields._definition(at, now[r'$ref']! as String);
      key = to.key;
      at = to.file;
      now = to.node;
    }
    if (key == null || !now.containsKey('properties')) return null;
    return key == PluginFields._action
        ? key
        : jsonEncode(_plain(now['properties']));
  }

  /// Without the words that only explain it.
  static Object? _plain(Object? node) => switch (node) {
    final Json map => <String, Object?>{
      for (final MapEntry<String, Object?> each in map.entries)
        if (each.key != 'description' || each.value is! String)
          each.key: _plain(each.value),
    },
    final List<Object?> list => <Object?>[
      for (final Object? it in list) _plain(it),
    ],
    _ => node,
  };

  /// [node] with all it names, and the branches of its conditions with the
  /// word that chooses them.
  static Iterable<_Part> _parts(
    String file,
    Json node, [
    String? choice,
  ]) sync* {
    if (node[r'$ref'] case final String reference) {
      final ({String key, String file, Json node}) to =
          PluginFields._definition(file, reference);
      yield* _parts(to.file, to.node, choice);
    }
    yield (file: file, node: node, choice: choice);
    for (final String several in const <String>['allOf', 'anyOf', 'oneOf']) {
      for (final Object? each
          in node[several] as List<Object?>? ?? const <Object?>[]) {
        final Json branch = each! as Json;
        // A step of a sequence is an action with a time, and actions have a
        // table of their own.
        if (branch[r'$ref'] == r'#/$defs/action') continue;
        final Object? then = branch['then'];
        yield* then is Json
            ? _parts(file, then, _choiceOf(branch) ?? choice)
            : _parts(file, branch, choice);
      }
    }
  }

  static String? _choiceOf(Json branch) {
    final Object? properties = switch (branch['if']) {
      {'properties': final Json properties} => properties,
      _ => null,
    };
    if (properties is! Json) return null;
    for (final String each in _choices) {
      if (properties[each] case {'const': final String word}) return word;
    }
    return null;
  }

  static String? _chosen(Object? value) {
    if (value is! Json) return null;
    for (final String each in _choices) {
      if (value[each] case final String word) return word;
    }
    return null;
  }

  void visit(
    String file,
    Json node,
    String path,
    List<Object> way,
    Object? value, {
    bool isOpen = false,
  }) {
    void add(Json? leaf) =>
        found.add((field: PluginField._(path, file, node, leaf), way: way));

    if (!isOpen) {
      if (wholes case final Set<String> all) {
        if (all.contains(path)) return add(null);
      } else {
        // The looks repeat what the document itself has.
        final String? key = _keyOf(file, node);
        final bool isKnown = key != null && !_shown.add(key);
        if (isKnown || path.endsWith('variants[].presentation')) {
          return add(null);
        }
      }
    }

    final List<_Part> parts = _parts(file, node).toList();
    final String? chosen = _chosen(value);
    final Map<String, _Part> fields = <String, _Part>{
      for (final _Part part in parts)
        if (!isReal || part.choice == null || part.choice == chosen)
          for (final MapEntry<String, Object?> each
              in (part.node['properties'] as Json? ?? const <String, Object?>{})
                  .entries)
            if (!(each.value! as Json).containsKey('const') ||
                each.key == 'schemaVersion')
              '${part.choice == null ? '' : '<${part.choice}>'}.${each.key}': (
                file: part.file,
                node: each.value! as Json,
                choice: each.key,
              ),
    };
    final bool holds = !isReal || value == null || value is Json;
    if (holds) {
      for (final bool looks in const <bool>[false, true]) {
        for (final MapEntry<String, _Part> each in fields.entries) {
          final String name = each.value.choice!;
          if ((name == 'variants') != looks) continue;
          visit(each.value.file, each.value.node, '$path${each.key}', <Object>[
            ...way,
            name,
          ], value is Json ? value[name] : null);
        }
      }
    }
    for (final _Part part in parts) {
      if (part.node['items'] case final Json items) {
        final List<Object?> all = isReal
            ? value is List<Object?>
                  ? value
                  : const <Object?>[]
            : const <Object?>[null];
        _each(<void Function()>[
          for (final (int index, Object? each) in all.indexed)
            () => visit(part.file, items, '$path[]', <Object>[
              ...way,
              index,
            ], each),
        ]);
      }
      if (part.node['additionalProperties'] case final Json named) {
        final Json all = isReal
            ? value is Json
                  ? value
                  : const <String, Object?>{}
            : const <String, Object?>{'': null};
        _each(<void Function()>[
          for (final MapEntry<String, Object?> each in all.entries)
            if (!fields.containsKey('.${each.key}'))
              () => visit(part.file, named, '$path{}', <Object>[
                ...way,
                each.key,
              ], each.value),
        ]);
      }
    }
    // An object that the schema says nothing about is one value.
    if (isReal &&
        (value is List<Object?> || value is Json && fields.isNotEmpty)) {
      return;
    }
    final Json? leaf = <Json?>[
      for (final _Part part in parts)
        if (part.node.containsKey('enum') ||
            _types(part.node).any(_simple.contains) ||
            _types(part.node).contains('object') &&
                parts.length == 1 &&
                fields.isEmpty &&
                part.node['additionalProperties'] is! Json)
          part.node,
    ].nonNulls.firstOrNull;
    if (leaf != null) add(leaf);
  }

  /// What one item of a list shows is new in the next one too.
  void _each(List<void Function()> items) {
    final Set<String> before = _shown.toSet(), after = _shown.toSet();
    for (final void Function() visitItem in items) {
      _shown
        ..clear()
        ..addAll(before);
      visitItem();
      after.addAll(_shown);
    }
    _shown.addAll(after);
  }

  static const Set<Object?> _simple = <Object?>{
    'string',
    'number',
    'integer',
    'boolean',
  };

  static Set<Object?> _types(Json node) => switch (node['type']) {
    final List<Object?> several => several.toSet(),
    final Object? one => <Object?>{one},
  };
}
