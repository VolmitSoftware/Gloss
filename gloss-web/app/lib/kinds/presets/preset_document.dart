import '../../config/gloss_json_schema.dart';
import '../../doctype/document_type_registry.dart';
import '../../l10n/hui_localizations.dart';
import '../../logic/document_presets.dart';
import '../../logic/json_schema.dart';
import '../../logic/validation.dart';
import '../../property/document_editor.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/property_row.dart' show sameJson;
import '../../property/specs.dart';
import '../../session/editor_session.dart';
import '../../session/open_workspace.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;

/// The default values of a collection, or one of its presets.
typedef PresetPlace = ({String collection, String? name});

/// The kind of document that each collection of the file is for.
final Map<String, WorkspaceDocKind> presetKinds = <String, WorkspaceDocKind>{
  for (final WorkspaceDocKind kind in WorkspaceDocKind.values)
    ?DocumentPresets.collection(DocumentTypeRegistry.of(kind).syncWireKind):
        kind,
};

/// What [part] of the presets holds: a preset lies in its collection.
PresetPlace presetPlaceOf(PartRef part) => switch (part.within) {
  final PartRef collection => (collection: collection.key, name: part.key),
  null => (collection: part.key, name: null),
};

/// Where the values of [place] stand in the file.
JsonPath presetValues(PresetPlace place) => switch (place.name) {
  final String name => const JsonPath(
    'presets',
  ).key(place.collection).key(name).key('values'),
  null => const JsonPath('defaults').key(place.collection),
};

final class _Values {
  const _Values(this.own, this.inherited, this.all);

  factory _Values.of(Map<String, Object?> file, PresetPlace place) {
    final Map<String, Object?> own = switch (presetValues(place).read(file)) {
      final Map<String, Object?> values => values,
      _ => const <String, Object?>{},
    };
    final Map<String, Object?> inherited = DocumentPresets.inheritedBy(
      file,
      place.collection,
      place.name,
    );
    return _Values(own, inherited, DocumentPresets.overlaid(inherited, own));
  }

  final Map<String, Object?> own, inherited, all;
}

/// The values of [place] as a document of the kind that they are for. It has
/// what the preset inherits filled in, and only what differs from that is
/// written to the file.
final class PresetDocument implements DocumentEditor, OwnDefaults {
  PresetDocument(this._file, this.place) : _root = presetValues(place);

  final DocumentEditor _file;
  final PresetPlace place;
  final JsonPath _root;

  /// Every row of a page asks for the same values, so they are kept for as
  /// long as the file is the same.
  static final Expando<Map<PresetPlace, _Values>> _kept =
      Expando<Map<PresetPlace, _Values>>();

  _Values get _values {
    final Object? json = _file.read(JsonPath.document);
    if (json is! Map<String, Object?>) {
      return const _Values(
        <String, Object?>{},
        <String, Object?>{},
        <String, Object?>{},
      );
    }
    return (_kept[json] ??= <PresetPlace, _Values>{}).putIfAbsent(
      place,
      () => _Values.of(json, place),
    );
  }

  @override
  Object? read(JsonPath path) => path.read(_values.all);

  @override
  bool isWritten(JsonPath path) => path.exists(_values.own);

  @override
  Object? ownDefault(JsonPath path) => path.read(_values.inherited);

  @override
  Object? defaultAt(JsonPath path) {
    final GlossJsonObject? model = glossJsonSchemaFor(
      presetKinds[place.collection]!.name,
    );
    return ownDefault(path) ??
        (model == null
            ? null
            : StoreDocument.defaultOf(path.field(model, _values.all)));
  }

  String? _store(Map<String, Object?> own, String step) =>
      own.isEmpty && place.name == null
      ? _file.clear(_root, step: step)
      : _file.write(_root, own, step: step);

  /// Writes what differs between the values and [next].
  String? _take(Object? next, String step) {
    if (next is! Map<String, Object?>) return huiText('Cannot be read');
    final _Values values = _values;
    final Map<String, Object?> own = _changed(values.all, next, values.own);
    return sameJson(own, values.own) ? null : _store(own, step);
  }

  /// [own] with the changes that lead from [before] to [after]. A list is
  /// taken whole, because a list replaces the inherited one.
  static Map<String, Object?> _changed(
    Map<String, Object?> before,
    Map<String, Object?> after,
    Map<String, Object?> own,
  ) {
    final Map<String, Object?> next = Map<String, Object?>.of(own);
    for (final MapEntry<String, Object?> entry in after.entries) {
      final Object? old = before[entry.key];
      if (before.containsKey(entry.key) && sameJson(old, entry.value)) continue;
      next[entry.key] = switch ((old, entry.value)) {
        (final Map<String, Object?> old, final Map<String, Object?> value) =>
          _changed(old, value, switch (own[entry.key]) {
            final Map<String, Object?> written => written,
            _ => const <String, Object?>{},
          }),
        _ => entry.value,
      };
    }
    for (final String key in before.keys) {
      if (!after.containsKey(key)) next.remove(key);
    }
    return next;
  }

  @override
  String? write(JsonPath path, Object? value, {required String step}) =>
      _take(jsonWith(_values.all, path, value), step);

  @override
  String? clear(JsonPath path, {required String step}) {
    if (!isWritten(path)) return null;
    Object? own = jsonWithout(_values.own, path);
    // An object without values changes nothing in a preset, so it goes as well.
    for (JsonPath? above = path.parent; above != null; above = above.parent) {
      if (above.isDocument) break;
      if (above.read(own) case final Map<Object?, Object?> left
          when left.isEmpty) {
        own = jsonWithout(own, above);
      } else {
        break;
      }
    }
    return own is Map<String, Object?>
        ? _store(own, step)
        : huiText('Cannot be read');
  }

  @override
  String? insert(
    JsonPath list,
    int at,
    Object? value, {
    required String step,
  }) => _take(
    jsonChanged(_values.all, list, (Object? holder) {
      if (holder != null && holder is! List<Object?>) return null;
      final List<Object?> next = <Object?>[...?holder as List<Object?>?];
      return next..insert(at.clamp(0, next.length), value);
    }),
    step,
  );

  /// Why a name that comes from another preset stays: only its values can be
  /// replaced.
  static String get _isInherited => huiText('This value is inherited.');

  @override
  String? remove(JsonPath path, {required String step}) {
    if (path.last is int) return _take(jsonWithout(_values.all, path), step);
    return ownDefault(path) == null
        ? clear(path, step: step)
        : clear(path, step: step) ?? _isInherited;
  }

  @override
  String? move(JsonPath list, int from, int to, {required String step}) {
    if (from == to) return null;
    final Object? next = jsonChanged(
      _values.all,
      list,
      (Object? holder) => jsonMoved(holder, from, to),
    );
    final Object? moved = next == null ? null : list.read(next);
    if (moved is! Map<String, Object?>) return _take(next, step);
    // The inherited names keep their places before the ones of the preset.
    final Object? own = jsonChanged(
      _values.own,
      list,
      (Object? holder) => holder is! Map<String, Object?>
          ? null
          : <String, Object?>{
              for (final String name in moved.keys)
                if (holder.containsKey(name)) name: holder[name],
            },
    );
    return own is Map<String, Object?> ? _store(own, step) : _isInherited;
  }

  @override
  String? rename(JsonPath map, String from, String to, {required String step}) {
    if (from == to) return null;
    if (ownDefault(map.key(from)) != null) return _isInherited;
    final Object? own = jsonChanged(_values.own, map, (Object? holder) {
      if (holder is! Map<String, Object?> || holder.containsKey(to)) {
        return null;
      }
      return <String, Object?>{
        for (final MapEntry<String, Object?> entry in holder.entries)
          entry.key == from ? to : entry.key: entry.value,
      };
    });
    return own is Map<String, Object?>
        ? _store(own, step)
        : huiText('Cannot be read');
  }

  @override
  String? writeAll(Map<JsonPath, Object?> values, {required String step}) {
    Object? next = _values.all;
    for (final MapEntry<JsonPath, Object?> entry in values.entries) {
      next = jsonWith(next, entry.key, entry.value);
      if (next == null) break;
    }
    return _take(next, step);
  }

  @override
  String? change(
    Object? Function(Map<String, Object?> document) edit, {
    required String step,
  }) => _take(edit(_values.all), step);

  @override
  List<PlacedIssue> get problems => <PlacedIssue>[
    for (final PlacedIssue placed in _file.problems)
      if (placed.path.from(_root) case final JsonPath path)
        (path: path, issue: placed.issue),
  ];

  @override
  List<HuiIssue> problemsAt(JsonPath path) =>
      _file.problemsAt(_root.join(path));

  @override
  List<HuiIssue> problemsBelow(JsonPath path) =>
      _file.problemsBelow(_root.join(path));

  @override
  void addListener(void Function() listener) => _file.addListener(listener);

  @override
  void removeListener(void Function() listener) =>
      _file.removeListener(listener);
}

/// What a row of the kind is drawn for on a page of the presets: the
/// [PresetDocument] at [root].
final class PresetContext implements PropertyContext {
  PresetContext(
    PropertyContext page, {
    JsonPath root = JsonPath.document,
    PartRef? part,
  }) : this._(
         page,
         PresetDocument(page.document, presetPlaceOf(page.part)),
         root,
         part ?? page.part,
       );

  const PresetContext._(this._page, this.document, this.root, this.part);

  final PropertyContext _page;

  @override
  final PresetDocument document;
  @override
  final JsonPath root;

  /// Seen from the values of the preset, so its name is not in there.
  @override
  JsonPath get partRoot => JsonPath.document;
  @override
  final PartRef part;
  @override
  JsonPath get modelPath => root;
  @override
  WorkspaceDocKind get kind => presetKinds[document.place.collection]!;
  @override
  EditorSession get session => _page.session;
  @override
  OpenWorkspace get workspace => _page.workspace;
  @override
  bool get advanced => _page.advanced;
  @override
  bool get locked => _page.locked;

  @override
  PropertyContext below(JsonPath path) =>
      PresetContext._(_page, document, root.join(path), part);
}
