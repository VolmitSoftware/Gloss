import '../config/gloss_json_schema.dart';
import '../l10n/hui_localizations.dart';
import '../logic/json_schema.dart';
import '../logic/validation.dart';
import '../property/document_editor.dart';
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/specs.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../state/document_reading.dart';
import '../state/workspace.dart' show WorkspaceDocKind;

/// What the things of a kind are made for when their document is not the open
/// one: it can only be read.
final class ReadingContext implements PropertyContext {
  ReadingContext(
    this.session,
    this.workspace,
    this.reading, {
    this.root = JsonPath.document,
  });

  @override
  final EditorSession session;
  @override
  final OpenWorkspace workspace;
  final DocumentReading reading;
  @override
  final JsonPath root;

  @override
  WorkspaceDocKind get kind => reading.type.kind;
  @override
  JsonPath get modelPath => root;
  @override
  JsonPath get partRoot => JsonPath.document;
  @override
  PartRef get part => PartRef.document;
  @override
  bool get advanced => false;
  @override
  bool get locked => true;
  @override
  late final DocumentEditor document = _ReadDocument(reading);

  @override
  ReadingContext below(JsonPath path) =>
      ReadingContext(session, workspace, reading, root: root.join(path));
}

final class _ReadDocument implements DocumentEditor {
  const _ReadDocument(this._reading);

  final DocumentReading _reading;

  @override
  void addListener(void Function() listener) {}
  @override
  void removeListener(void Function() listener) {}

  @override
  Object? read(JsonPath path) => path.read(_reading.json);

  @override
  Object? defaultAt(JsonPath path) {
    final GlossJsonObject? model = glossJsonSchemaFor(_reading.type.kind.name);
    return model == null
        ? null
        : StoreDocument.defaultOf(path.field(model, _reading.json));
  }

  @override
  bool isWritten(JsonPath path) => path.exists(_reading.json);

  static String get _refused => huiText('Read only');

  @override
  String? write(JsonPath path, Object? value, {required String step}) =>
      _refused;
  @override
  String? clear(JsonPath path, {required String step}) => _refused;
  @override
  String? insert(
    JsonPath list,
    int at,
    Object? value, {
    required String step,
  }) => _refused;
  @override
  String? remove(JsonPath path, {required String step}) => _refused;
  @override
  String? move(JsonPath list, int from, int to, {required String step}) =>
      _refused;
  @override
  String? rename(
    JsonPath map,
    String from,
    String to, {
    required String step,
  }) => _refused;
  @override
  String? writeAll(Map<JsonPath, Object?> values, {required String step}) =>
      _refused;
  @override
  String? change(
    Object? Function(Map<String, Object?> document) edit, {
    required String step,
  }) => _refused;

  @override
  List<HuiIssue> problemsAt(JsonPath path) => const <HuiIssue>[];
  @override
  List<HuiIssue> problemsBelow(JsonPath path) => const <HuiIssue>[];
  @override
  List<PlacedIssue> get problems => const <PlacedIssue>[];
}
