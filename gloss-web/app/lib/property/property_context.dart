import '../config/gloss_json_schema.dart';
import '../logic/json_schema.dart';
import '../session/editor_mode.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../state/workspace.dart' show WorkspaceDocKind;
import 'document_editor.dart';
import 'json_path.dart';
import 'specs.dart';

/// What a row, a part or a stage is drawn for: the open document, the place
/// of the open part in it, and what may be changed.
abstract interface class PropertyContext {
  /// The kind whose JSON model describes the open part. A page of the presets
  /// has the kind of its collection here, so its rows know their defaults.
  WorkspaceDocKind get kind;

  /// The path of the part inside that model, without the place it has in the
  /// file.
  JsonPath get modelPath;
  EditorSession get session;
  OpenWorkspace get workspace;
  DocumentEditor get document;

  /// Where the open part stands. Paths of rows are below it.
  JsonPath get root;

  /// Where the open part stands when this is for something inside it.
  JsonPath get partRoot;

  /// The part itself, for what is remembered per part.
  PartRef get part;
  PropertyContext below(JsonPath path);
  bool get advanced;
  bool get locked;
}

/// A document with values whose default is not the one of the JSON model.
abstract interface class OwnDefaults {
  /// Null where the JSON model is right.
  Object? ownDefault(JsonPath path);
}

extension PropertyValues on PropertyContext {
  /// The value at [path], seen from the open part.
  Object? value(JsonPath path) => document.read(root.join(path));

  String text(JsonPath path, [String fallback = '']) => switch (value(path)) {
    final String text => text,
    _ => fallback,
  };

  double number(JsonPath path, [double fallback = 0]) => switch (value(path)) {
    final num number => number.toDouble(),
    _ => fallback,
  };

  bool flag(JsonPath path, {bool fallback = false}) => switch (value(path)) {
    final bool flag => flag,
    _ => fallback,
  };

  bool isWritten(JsonPath path) => document.isWritten(root.join(path));

  /// Where this stands on the page of the open part. It says nothing about the
  /// name of the part, which changes while its page is used.
  String get placeOnPage => (root.from(partRoot) ?? root).text;

  /// What the JSON model says about [path].
  GlossJsonField? field(JsonPath path) {
    final GlossJsonObject? model = glossJsonSchemaFor(kind.name);
    if (model == null) return null;
    return modelPath.join(path).field(model, _modelJson);
  }

  Object? defaultAt(JsonPath path) =>
      switch (document) {
        final OwnDefaults own => own.ownDefault(root.join(path)),
        _ => null,
      } ??
      StoreDocument.defaultOf(field(path));

  /// The shape that the JSON model gives the open part.
  GlossJsonNode? get shape {
    final GlossJsonObject? model = glossJsonSchemaFor(kind.name);
    return model == null ? null : modelPath.shape(model, _modelJson);
  }

  /// What the model describes: the document, or the part of it that has the
  /// shape of another kind.
  Object? get _modelJson {
    if (modelPath == root) return document.read(JsonPath.document);
    final List<Object> steps = root.steps;
    final int above = steps.length - modelPath.steps.length;
    return document.read(JsonPath.of(steps.take(above < 0 ? 0 : above)));
  }
}

/// The context of a page.
final class PartContext implements PropertyContext {
  const PartContext({
    required this.session,
    required this.workspace,
    required this.kind,
    required this.advanced,
    required this.locked,
    this.part = PartRef.document,
    this.root = JsonPath.document,
    this.partRoot = JsonPath.document,
    JsonPath? modelPath,
  }) : modelPath = modelPath ?? root;

  /// The open document itself, as it is now.
  factory PartContext.document(
    EditorSession session,
    OpenWorkspace workspace,
  ) => PartContext(
    session: session,
    workspace: workspace,
    kind: workspace.store.docType.kind,
    advanced: session.mode == EditorMode.advanced,
    locked: workspace.locked,
  );

  @override
  final EditorSession session;
  @override
  final OpenWorkspace workspace;
  @override
  final WorkspaceDocKind kind;
  @override
  final PartRef part;
  @override
  final JsonPath root;
  @override
  final JsonPath partRoot;
  @override
  final JsonPath modelPath;
  @override
  final bool advanced;
  @override
  final bool locked;

  @override
  DocumentEditor get document => workspace.document;

  @override
  PropertyContext below(JsonPath path) =>
      at(root.join(path), modelPath: modelPath.join(path));

  /// The same document at another place.
  PartContext at(
    JsonPath root, {
    PartRef? part,
    WorkspaceDocKind? kind,
    JsonPath? modelPath,
  }) => PartContext(
    session: session,
    workspace: workspace,
    kind: kind ?? this.kind,
    advanced: advanced,
    locked: locked,
    part: part ?? this.part,
    partRoot: part == null ? partRoot : root,
    root: root,
    modelPath: modelPath ?? root,
  );
}
