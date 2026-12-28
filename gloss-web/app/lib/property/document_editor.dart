import 'dart:convert';

import '../config/gloss_json_schema.dart';
import '../l10n/hui_localizations.dart';
import '../logic/cards/card_targets.dart';
import '../logic/json_schema.dart';
import '../logic/validation.dart';
import '../model/preview_doc.dart';
import '../state/editor_store.dart';
import '../state/notifier.dart';
import 'json_path.dart';

/// Reads and writes the open document by the place of a value.
///
/// Every write is one undo step with a name, and writes with the same name
/// less than 700 ms apart are one step together. A write that the document
/// cannot take changes nothing and answers why.
abstract interface class DocumentEditor implements Listenable {
  /// The value with presets and defaults filled in.
  Object? read(JsonPath path);

  /// The value that the server takes when nothing is written here.
  Object? defaultAt(JsonPath path);

  /// Whether the file itself says something here.
  bool isWritten(JsonPath path);

  /// Null when it was written, else why not. The document is unchanged then.
  String? write(JsonPath path, Object? value, {required String step});

  /// Takes the value out of the file, so that the preset or the default
  /// counts again.
  String? clear(JsonPath path, {required String step});
  String? insert(JsonPath list, int at, Object? value, {required String step});
  String? remove(JsonPath path, {required String step});
  String? move(JsonPath list, int from, int to, {required String step});

  /// Gives an entry of a map another name in the same place.
  String? rename(JsonPath map, String from, String to, {required String step});

  /// Several values that are only valid together, one undo step.
  String? writeAll(Map<JsonPath, Object?> values, {required String step});

  /// Any other change as one undo step. [edit] answers a changed copy, or null
  /// when it cannot read what it wants to change.
  String? change(
    Object? Function(Map<String, Object?> document) edit, {
    required String step,
  });
  List<HuiIssue> problemsAt(JsonPath path);
  List<HuiIssue> problemsBelow(JsonPath path);

  /// Every problem of the document with the place it belongs to.
  List<PlacedIssue> get problems;
}

typedef PlacedIssue = ({JsonPath path, HuiIssue issue});

/// The document that is open in [store].
final class StoreDocument implements DocumentEditor {
  StoreDocument(this.store);

  final EditorStore store;

  @override
  void addListener(void Function() listener) => store.addListener(listener);

  @override
  void removeListener(void Function() listener) =>
      store.removeListener(listener);

  @override
  Object? read(JsonPath path) => path.read(store.json);

  @override
  Object? defaultAt(JsonPath path) {
    final GlossJsonObject? model = glossJsonSchemaFor(store.docType.kind.name);
    return model == null ? null : defaultOf(path.field(model, store.json));
  }

  @override
  bool isWritten(JsonPath path) => path.exists(store.authoredJson);

  @override
  String? write(JsonPath path, Object? value, {required String step}) =>
      _store(jsonWith(store.json, path, value), step);

  @override
  String? clear(JsonPath path, {required String step}) =>
      _clear(path, step, own: false);

  String? _clear(JsonPath path, String step, {required bool own}) {
    if (!isWritten(path)) return null;
    final Object? next = jsonWithout(store.authoredJson, path);
    if (next is! Map<String, Object?>) return huiText('Cannot be read');
    final Object? whole = jsonWithout(store.json, path);
    return store.writeAuthored(
      step,
      whole is Map<String, Object?> ? _counted(whole, file: next) : next,
      step: own,
    );
  }

  @override
  String? insert(
    JsonPath list,
    int at,
    Object? value, {
    required String step,
  }) => _store(
    jsonChanged(store.json, list, (Object? holder) {
      if (holder != null && holder is! List<Object?>) return null;
      final List<Object?> next = <Object?>[...?holder as List<Object?>?];
      return next..insert(at.clamp(0, next.length), value);
    }),
    step,
    own: true,
    list: list,
    placeOf: (int entry) => entry < at ? entry : entry + 1,
  );

  @override
  String? remove(JsonPath path, {required String step}) {
    // A name of a map is taken out of the file, because the model would write
    // its default back into the full document.
    if (path.last is String && isWritten(path)) {
      return _clear(path, step, own: true);
    }
    final Object? last = path.last;
    return _store(
      jsonWithout(store.json, path),
      step,
      own: true,
      list: last is int ? path.parent : null,
      placeOf: (int entry) => entry == last
          ? null
          : last is int && entry > last
          ? entry - 1
          : entry,
    );
  }

  @override
  String? move(JsonPath list, int from, int to, {required String step}) {
    if (from == to) return null;
    return _store(
      jsonChanged(
        store.json,
        list,
        (Object? holder) => jsonMoved(holder, from, to),
      ),
      step,
      list: list,
      placeOf: (int entry) => entry == from
          ? to
          : from < entry && entry <= to
          ? entry - 1
          : to <= entry && entry < from
          ? entry + 1
          : entry,
    );
  }

  @override
  String? rename(JsonPath map, String from, String to, {required String step}) {
    if (from == to) return null;
    return _store(
      jsonChanged(store.json, map, (Object? holder) {
        if (holder is! Map<String, Object?> || holder.containsKey(to)) {
          return null;
        }
        return <String, Object?>{
          for (final MapEntry<String, Object?> entry in holder.entries)
            entry.key == from ? to : entry.key: entry.value,
        };
      }),
      step,
      own: true,
    );
  }

  @override
  String? writeAll(Map<JsonPath, Object?> values, {required String step}) {
    Object? next = store.json;
    for (final MapEntry<JsonPath, Object?> entry in values.entries) {
      next = jsonWith(next, entry.key, entry.value);
      if (next == null) break;
    }
    return _store(next, step);
  }

  @override
  String? change(
    Object? Function(Map<String, Object?> document) edit, {
    required String step,
  }) => _store(edit(store.json), step);

  /// An entry that comes, goes or gets a name is a step of its [own], however
  /// fast the next one follows. Values that change fast are one step.
  /// [placeOf] says where the entries of [list] stand afterwards.
  String? _store(
    Object? next,
    String step, {
    bool own = false,
    JsonPath? list,
    int? Function(int entry)? placeOf,
  }) => next is Map<String, Object?>
      ? store.writeJson(
          step,
          _counted(
            next,
            placeOf: list == const JsonPath('elements') ? placeOf : null,
          ),
          step: own,
        )
      : huiText('Cannot be read');

  /// The particle layers of a card name what they follow by a number, which
  /// goes along with it.
  Map<String, Object?> _counted(
    Map<String, Object?> next, {
    Map<String, Object?>? file,
    int? Function(int element)? placeOf,
  }) => switch (store.previewDoc) {
    final HuiPreviewDoc card => cardTargetsFollowed(
      card,
      next,
      store.previewSim.sim,
      placeOf: placeOf,
      json: file,
    ),
    null => file ?? next,
  };

  List<HuiIssue>? _issues;
  List<PlacedIssue> _placed = const <PlacedIssue>[];

  @override
  List<PlacedIssue> get problems {
    final List<HuiIssue> issues = store.issues;
    if (identical(issues, _issues)) return _placed;
    _issues = issues;
    final Map<String, Object?> json = store.json;
    return _placed = <PlacedIssue>[
      for (final HuiIssue issue in issues)
        (path: JsonPath.ofIssue(issue.path, json), issue: issue),
    ];
  }

  @override
  List<HuiIssue> problemsAt(JsonPath path) => <HuiIssue>[
    for (final PlacedIssue placed in problems)
      if (placed.path == path) placed.issue,
  ];

  @override
  List<HuiIssue> problemsBelow(JsonPath path) => <HuiIssue>[
    for (final PlacedIssue placed in problems)
      if (path.contains(placed.path)) placed.issue,
  ];

  static final Map<GlossJsonField, Object?> _defaults =
      Map<GlossJsonField, Object?>.identity();

  /// The default that the JSON model gives [field].
  static Object? defaultOf(GlossJsonField? field) {
    final String? literal = field?.defaultLiteral;
    if (field == null || literal == null) return null;
    return _defaults.putIfAbsent(field, () {
      try {
        return jsonDecode(literal);
      } on FormatException {
        return literal;
      }
    });
  }
}
