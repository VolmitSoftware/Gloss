import '../l10n/hui_localizations.dart';
import '../logic/validation.dart';
import '../property/document_editor.dart';
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/specs.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../state/workspace.dart' show WorkspaceDocKind;

/// How rows see a value as an object that the file writes in another way.
abstract interface class ValueShape {
  /// The object for what the file has, or null when it cannot be one.
  Map<String, Object?>? open(Object? stored);

  /// What the file gets for the object.
  Object? close(Map<String, Object?> value);

  /// What counts for [key] where it is not what the JSON model says.
  Object? standard(String key);
}

/// A line of a list that is a plain text as long as it has nothing else.
final class LineShape implements ValueShape {
  const LineShape(this.textKey);

  final String textKey;

  @override
  Map<String, Object?>? open(Object? stored) => switch (stored) {
    final Map<String, Object?> map => map,
    null => <String, Object?>{textKey: ''},
    final String text => <String, Object?>{textKey: text},
    _ => null,
  };

  @override
  Object? close(Map<String, Object?> value) =>
      value.length == 1 && value[textKey] is String ? value[textKey] : value;

  @override
  Object? standard(String key) => null;
}

/// An object with other defaults while it is missing than while it is there.
/// The first change writes them, so that nothing else changes with it.
final class MissingShape implements ValueShape {
  const MissingShape(this.missing);

  /// What counts while the file has no object.
  final Map<String, Object?> missing;

  @override
  Map<String, Object?>? open(Object? stored) => switch (stored) {
    final Map<String, Object?> map => map,
    null => missing,
    _ => null,
  };

  @override
  Object? close(Map<String, Object?> value) => value;

  @override
  Object? standard(String key) => missing[key];
}

/// The context of a value whose rows see it in another [ValueShape].
final class ShapedContext implements PropertyContext {
  ShapedContext(this.inner, ValueShape shape)
    : document = _ShapedDocument(inner.document, inner.root, shape);

  ShapedContext._(this.inner, this.document);

  final PropertyContext inner;

  @override
  final DocumentEditor document;
  @override
  WorkspaceDocKind get kind => inner.kind;
  @override
  JsonPath get modelPath => inner.modelPath;
  @override
  EditorSession get session => inner.session;
  @override
  OpenWorkspace get workspace => inner.workspace;
  @override
  JsonPath get root => inner.root;
  @override
  JsonPath get partRoot => inner.partRoot;
  @override
  PartRef get part => inner.part;
  @override
  bool get advanced => inner.advanced;
  @override
  bool get locked => inner.locked;
  @override
  PropertyContext below(JsonPath path) =>
      ShapedContext._(inner.below(path), document);
}

final class _ShapedDocument implements DocumentEditor, OwnDefaults {
  const _ShapedDocument(this.whole, this.place, this.shape);

  final DocumentEditor whole;
  final JsonPath place;
  final ValueShape shape;

  Map<String, Object?>? get _object => shape.open(whole.read(place));

  bool _isInside(JsonPath path) => path != place && place.contains(path);

  String? _store(Object? next, String step) => next is Map<String, Object?>
      ? whole.write(place, shape.close(next), step: step)
      : huiText('Cannot be read');

  @override
  Object? ownDefault(JsonPath path) => switch (path.from(place)?.steps) {
    <Object>[final String key] => shape.standard(key),
    _ => switch (whole) {
      final OwnDefaults around => around.ownDefault(path),
      _ => null,
    },
  };

  @override
  Object? read(JsonPath path) =>
      _isInside(path) ? path.from(place)!.read(_object) : whole.read(path);

  @override
  Object? defaultAt(JsonPath path) => ownDefault(path) ?? whole.defaultAt(path);

  @override
  bool isWritten(JsonPath path) => _isInside(path) && whole.isWritten(place)
      ? path.from(place)!.exists(shape.open(whole.read(place)))
      : whole.isWritten(path);

  @override
  String? write(JsonPath path, Object? value, {required String step}) =>
      _isInside(path)
      ? _store(jsonWith(_object, path.from(place)!, value), step)
      : whole.write(path, value, step: step);

  @override
  String? clear(JsonPath path, {required String step}) {
    if (!_isInside(path)) return whole.clear(path, step: step);
    if (!isWritten(path)) return null;
    final Object? standard = ownDefault(path);
    final JsonPath key = path.from(place)!;
    return _store(
      standard == null
          ? jsonWithout(_object, key)
          : jsonWith(_object, key, standard),
      step,
    );
  }

  @override
  String? insert(
    JsonPath list,
    int at,
    Object? value, {
    required String step,
  }) => whole.insert(list, at, value, step: step);

  @override
  String? remove(JsonPath path, {required String step}) =>
      _isInside(path) && path.last is String
      ? clear(path, step: step)
      : whole.remove(path, step: step);

  @override
  String? move(JsonPath list, int from, int to, {required String step}) =>
      whole.move(list, from, to, step: step);

  @override
  String? rename(
    JsonPath map,
    String from,
    String to, {
    required String step,
  }) => whole.rename(map, from, to, step: step);

  @override
  String? writeAll(Map<JsonPath, Object?> values, {required String step}) {
    if (!values.keys.every(_isInside)) {
      return whole.writeAll(values, step: step);
    }
    Object? next = _object;
    for (final MapEntry<JsonPath, Object?> entry in values.entries) {
      next = jsonWith(next, entry.key.from(place)!, entry.value);
    }
    return _store(next, step);
  }

  @override
  String? change(
    Object? Function(Map<String, Object?> document) edit, {
    required String step,
  }) => whole.change(edit, step: step);

  @override
  List<HuiIssue> problemsAt(JsonPath path) => whole.problemsAt(path);

  @override
  List<HuiIssue> problemsBelow(JsonPath path) => whole.problemsBelow(path);

  @override
  List<PlacedIssue> get problems => whole.problems;

  @override
  void addListener(void Function() listener) => whole.addListener(listener);

  @override
  void removeListener(void Function() listener) =>
      whole.removeListener(listener);
}
