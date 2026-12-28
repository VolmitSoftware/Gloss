import 'dart:convert';

import '../l10n/words.dart';
import '../logic/gloss_show.dart';
import '../logic/preview_doc_validation.dart'
    show previewExpressionFunctionNames;
import '../logic/preview_expr.dart';
import '../logic/preview_expr_functions.dart' show previewStandardFunctionNames;
import '../model/preview_doc.dart' show previewShowExpression;
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../services/catalogs.dart';
import '../state/workspace.dart';
import 'game_words.dart';

/// Something that an expression may name.
final class ExpressionWord {
  const ExpressionWord(this.name, {this.insert, this.note, this.call = false});

  final String name;

  /// What is written, with `|` where the caret goes. Null writes the name.
  final String? insert;

  /// What it is, or the values that a function takes.
  final String? note;
  final bool call;
}

/// The piece of [text] that somebody is writing at [caret].
typedef TypedWord = ({int start, int end, String text, bool quoted});

final RegExp _part = RegExp('[A-Za-z0-9_.]');

/// The name that ends at [caret], with the rest of it behind the caret. In a
/// text in quotes it is null, except for the name of a placeholder.
TypedWord? wordAt(String text, int caret) {
  final int at = caret.clamp(0, text.length);
  String? quote;
  int opened = 0;
  for (int index = 0; index < at; index++) {
    final String letter = text[index];
    if (quote != null) {
      if (letter == r'\') {
        index++;
      } else if (letter == quote) {
        quote = null;
      }
    } else if (letter == "'" || letter == '"') {
      quote = letter;
      opened = index;
    }
  }
  if (quote != null) {
    if (!_placeholder.hasMatch(text.substring(0, opened))) return null;
    int end = text.indexOf(quote, at);
    if (end < 0) end = text.length;
    return (
      start: opened + 1,
      end: end,
      text: text.substring(opened + 1, at),
      quoted: true,
    );
  }
  int start = at;
  while (start > 0 && _part.hasMatch(text[start - 1])) {
    start--;
  }
  int end = at;
  while (end < text.length && _part.hasMatch(text[end])) {
    end++;
  }
  final String word = text.substring(start, at);
  // A number is not the start of a name.
  if (word.isNotEmpty && RegExp('[0-9]').hasMatch(word[0])) return null;
  return (start: start, end: end, text: word, quoted: false);
}

final RegExp _placeholder = RegExp(
  r'''papi(Number)?\(\s*(['"]\w*['"]\s*,\s*)?$''',
);

/// The words that go with [typed], best first: names that begin with it, then
/// those with a part that does.
List<ExpressionWord> matchingWords(List<ExpressionWord> words, String typed) {
  if (typed.isEmpty) return words;
  final String needle = typed.toLowerCase();
  final List<ExpressionWord> first = <ExpressionWord>[];
  final List<ExpressionWord> parts = <ExpressionWord>[];
  for (final ExpressionWord word in words) {
    final String name = word.name.toLowerCase();
    if (name == needle && !word.call) continue;
    if (name.startsWith(needle)) {
      first.add(word);
    } else if (name.contains('.$needle')) {
      parts.add(word);
    }
  }
  return <ExpressionWord>[...first, ...parts];
}

/// Every name that an expression at the open part may use. [scope] are the
/// ones that only this place knows.
List<ExpressionWord> expressionWords(
  PropertyContext context,
  List<String> scope,
) {
  final Set<String> known = <String>{};
  return <ExpressionWord>[
    for (final ExpressionWord word in <ExpressionWord>[
      for (final String name in <String>[...scope, ..._around(context)])
        ExpressionWord(name),
      ...wordsOfKind(context.session.catalogs, context.kind.name),
    ])
      if (known.add(word.name)) word,
  ];
}

/// The names that every expression in a document of [kind] may use.
List<ExpressionWord> wordsOfKind(HuiCatalogs catalogs, String? kind) {
  final Set<String> known = <String>{};
  final List<ExpressionWord> words = <ExpressionWord>[];
  void add(ExpressionWord word) {
    if (known.add(word.name)) words.add(word);
  }

  final bool preview = kind == 'containerPreview';
  if (preview) {
    final HuiPreviewVariableCatalog book = catalogs.previewVariables;
    for (final String category in book.categoryNames) {
      for (final PreviewVariableEntry entry in book.variables(category)) {
        add(ExpressionWord(entry.name, note: entry.description));
      }
    }
    for (final PreviewVariableEntry entry in book.standardVariables) {
      add(ExpressionWord(entry.name, note: entry.description));
    }
  } else {
    for (final String name in kindVariables[kind] ?? const <String>[]) {
      add(ExpressionWord(name));
    }
    for (final String name in glossShowVariables) {
      add(ExpressionWord(name));
    }
    for (final String role in const <String>['viewer', 'subject', 'source']) {
      for (final String property in personProperties) {
        add(ExpressionWord('$role.$property'));
      }
    }
    for (final String property in worldProperties) {
      add(ExpressionWord('world.$property'));
    }
    for (final String property in timeProperties) {
      add(ExpressionWord('time.$property'));
    }
    conditionFunctions.forEach((String name, String insert) {
      add(
        ExpressionWord(
          name,
          insert: insert,
          note: insert.replaceAll('|', ''),
          call: true,
        ),
      );
    });
  }
  final Map<String, PreviewFunctionEntry> described =
      <String, PreviewFunctionEntry>{
        for (final PreviewFunctionEntry entry
            in catalogs.previewVariables.functions)
          entry.name: entry,
      };
  for (final String name
      in preview
          ? previewExpressionFunctionNames
          : previewStandardFunctionNames) {
    final PreviewFunctionEntry? entry = described[name];
    final String? values = functionValues[name] ?? entry?.args.join(', ');
    add(
      ExpressionWord(
        name,
        insert: '$name(|)',
        note: values == null ? null : '$name($values)',
        call: true,
      ),
    );
  }
  return words;
}

/// The keys of the placeholders, for the text of a `papi(...)`.
List<ExpressionWord> placeholderWords(HuiCatalogs catalogs) => <ExpressionWord>[
  for (final (String key, Words description) in catalogs.placeholders)
    ExpressionWord(key.replaceAll('%', ''), note: description.text),
];

/// The variables that the document itself declares, and those of the loops,
/// lists and dialogs around the open part.
List<String> _around(PropertyContext context) {
  final Object? document = context.document.read(JsonPath.document);
  final Set<String> names = <String>{};
  for (
    JsonPath? path = context.root;
    path != null;
    path = path.isDocument ? null : path.parent
  ) {
    final Object? holder = path.read(document);
    if (holder is! Map<String, Object?>) continue;
    if (holder['repeat'] case final Map<String, Object?> repeat) {
      names.add(repeat['var'] is String ? repeat['var']! as String : 'i');
    }
    if (holder case {
      'template': Map<String, Object?>(),
      'var': final String name,
    }) {
      names.add(name);
    }
    if (holder['data'] case {
      'template': Map<String, Object?>(),
      'var': final String name,
    }) {
      names.add(name);
    }
    if (holder['type'] == 'dialog') {
      if (holder['inputs'] case final List<Object?> inputs) {
        for (final Object? input in inputs) {
          if (input case {'key': final String key}) names.add('input.$key');
        }
      }
    }
  }
  if (document is! Map<String, Object?>) return names.toList();
  if (document['vars'] case final Map<String, Object?> vars) {
    names.addAll(vars.keys.map((String name) => 'session.$name'));
  }
  if (document['match'] case {'vars': final Map<String, Object?> vars}) {
    names.addAll(vars.keys.map((String name) => 'vars.$name'));
  }
  if (document['variants'] case final List<Object?> looks) {
    for (final Object? look in looks) {
      if (look case {'vars': final Map<String, Object?> vars}) {
        names.addAll(vars.keys.map((String name) => 'vars.$name'));
      }
    }
  }
  names.addAll(stateWords(context.workspace.workspace));
  return names.toList();
}

/// The state of every behavior, which all conditions can read.
Iterable<String> stateWords(Workspace workspace) => <String>[
  for (final WorkspaceDoc behavior in workspace.docs)
    if (behavior.kind.name == 'behavior')
      for (final String name in _stateOf(behavior)) 'state.$name',
];

final Expando<(String, List<String>)> _states =
    Expando<(String, List<String>)>();

List<String> _stateOf(WorkspaceDoc behavior) {
  final (String, List<String>)? known = _states[behavior];
  if (known != null && identical(known.$1, behavior.json)) return known.$2;
  List<String> names = const <String>[];
  try {
    if (jsonDecode(behavior.json) case {
      'state': final Map<String, Object?> state,
    }) {
      names = state.keys.toList();
    }
  } on FormatException {
    names = const <String>[];
  }
  _states[behavior] = (behavior.json, names);
  return names;
}

/// What an expression answers for the sample: a value, or null when it needs
/// something that the sample does not have.
Object? sampleValue(PropertyContext context, Object? raw) {
  if (raw is! String) return null;
  final Object? source = previewShowExpression(raw);
  if (source is! String || source.isEmpty) return null;
  try {
    final PExpr expression = parsePreviewExpr(source);
    if (isConstantExpr(expression)) return null;
    return evalPreviewExpr(expression, sampleScope(context));
  } on PExprException {
    return null;
  }
}

/// Where the names of an expression get their values from. A container card
/// has a simulation of its block, everything else the sample.
PExprScope sampleScope(PropertyContext context) {
  if (context.kind.name == 'containerPreview') {
    return _WithNames(context.workspace.store.previewSim.sim, <String, Object?>{
      for (final String name in _around(context)) name: 0.0,
    });
  }
  return GlossShowScope(scope: context.session.sample.condition());
}

/// A scope where the counters of loops stand at their start.
final class _WithNames implements PExprScope {
  const _WithNames(this.scope, this.names);

  final PExprScope scope;
  final Map<String, Object?> names;

  @override
  Object? variable(String name) => scope.variable(name) ?? names[name];

  @override
  Object? call(String name, List<Object?> args) => scope.call(name, args);
}
