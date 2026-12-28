import '../../config/defaults.dart' show validateMenuId;
import '../../l10n/hui_localizations.dart';
import '../../logic/validation.dart';
import '../../logic/world/panel_place.dart';
import '../../model/runtime_panel_definition.dart';
import '../../property/document_editor.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../services/editor_sync.dart' show editorSyncPanelDefinitionProblem;
import '../../session/editor_session.dart';
import '../../session/open_workspace.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart';
import '../../state/workspace_panel.dart';
import '../../world/world_documents.dart';

final RegExp _uuid = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
);
final RegExp _worldUuid = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);
final RegExp _worldKey = RegExp(r'^[a-z0-9._-]+:[a-z0-9/._-]+$');
final RegExp _permission = RegExp(r'^[a-z0-9][a-z0-9._-]*$');

const JsonPath panelRoot = JsonPath('runtimeBoard');

/// The world panel of the open flow map. Null without one, and for one that
/// cannot be read.
RuntimePanelDefinition? panelOf(EditorStore store) =>
    switch (store.workspace.active) {
      final WorkspaceDoc doc => WorldDocuments.boardOf(store.readingOf(doc)),
      null => null,
    };

/// The menus that a world panel can start with, by their runtime ids.
List<String> panelMenus(EditorStore store) => <String>[
  for (final WorkspaceDoc doc in store.workspace.docs)
    if (doc.kind == WorkspaceDocKind.menu) ?doc.runtimeId,
];

String? playerProblem(String? uuid) => uuid == null || uuid.isEmpty
    ? huiText('Enter the player UUID.')
    : _uuid.hasMatch(uuid)
    ? null
    : huiText('Enter a valid player UUID.');

String? permissionProblem(String? permission, {bool needed = false}) =>
    permission == null || permission.isEmpty
    ? (needed ? huiText('Enter a view permission.') : null)
    : _permission.hasMatch(permission)
    ? null
    : huiText('Use lowercase letters, digits, dots, underscores, and hyphens.');

String? worldKeyProblem(String key) =>
    _worldKey.hasMatch(key) && key.length <= 255
    ? null
    : huiText('Enter a world key such as minecraft:overworld.');

String? worldUuidProblem(String uuid) => uuid.isEmpty
    ? huiText('Enter the UUID of the world.')
    : _worldUuid.hasMatch(uuid)
    ? null
    : huiText('That is not a UUID.');

String? panelIdProblem(String id) =>
    validateMenuId(id) ??
    (id == id.toLowerCase() ? null : huiText('Use lowercase letters.'));

/// Why the server would not take [board], or null. What somebody typed is
/// named; the rest is said as the server says it.
String? panelProblem(EditorStore store, Map<String, Object?> board) {
  Object? at(String path) => JsonPath(path).read(board);
  String? text(String path) => switch (at(path)) {
    final String text => text,
    _ => null,
  };
  double number(String path) => switch (at(path)) {
    final num number => number.toDouble(),
    _ => double.nan,
  };

  final double view = number('visibility.viewRange');
  final double reach = number('visibility.interactionRange');
  final double scale = number('transform.scale');
  return worldKeyProblem(text('transform.worldKey') ?? '') ??
      worldUuidProblem(text('transform.worldUuid') ?? '') ??
      (scale >= 0.05 && scale <= 16
          ? null
          : huiText('Scale must be between 0.05 and 16.')) ??
      (at('follow.mode') == 'player'
          ? playerProblem(text('follow.targetPlayerUuid'))
          : null) ??
      permissionProblem(
        text('visibility.viewPermission'),
        needed: at('visibility.mode') == 'permission',
      ) ??
      permissionProblem(text('visibility.interactPermission')) ??
      (view > 0 && view <= 256
          ? null
          : huiText(
              'View range must be greater than 0 and no more than 256 blocks.',
            )) ??
      (reach > 0 && reach <= 32 && reach <= view
          ? null
          : huiText(
              'Interaction range must fit inside the view range and be no more than 32 blocks.',
            )) ??
      (panelMenus(store).contains(at('rootMenuId'))
          ? null
          : huiText('Choose a menu of this workspace.')) ??
      editorSyncPanelDefinitionProblem(
        Map<String, dynamic>.of(board),
        panelMenus(store),
      );
}

/// Whether another flow map of the workspace has this panel already.
String? panelTaken(EditorStore store, Map<String, Object?> board) {
  for (final WorkspaceDoc doc in store.workspace.docs) {
    if (doc.kind != WorkspaceDocKind.panel ||
        doc.id == store.workspace.activeId) {
      continue;
    }
    final WorkspacePanelData other = decodeWorkspacePanel(doc.json).data;
    if (other.runtimeBoardId == board['id'] ||
        other.runtimeBoard?['uuid'] == board['uuid'] && board['uuid'] != null) {
      return huiText('A world panel with this id or UUID already exists.');
    }
  }
  return null;
}

/// The document of a flow map, for the settings of its world panel: nothing
/// that the server would refuse reaches the file, and a value goes back to
/// its default instead of out of the file, because none may be missing.
final class PanelDocument implements DocumentEditor, OwnDefaults {
  const PanelDocument(this._document, this._store);

  final DocumentEditor _document;
  final EditorStore _store;

  static const Map<String, Object?> _defaults = <String, Object?>{
    'transform.yaw': 0,
    'transform.pitch': 0,
    'transform.roll': 0,
    'transform.scale': 1,
    'follow.mode': 'none',
    'visibility.mode': 'public',
    'visibility.interactPermission': null,
    'visibility.viewRange': panelViewRange,
    'visibility.interactionRange': panelPressRange,
    'show': true,
  };

  /// What has no default counts as set for good.
  @override
  Object? ownDefault(JsonPath path) {
    final String? name = path.from(panelRoot)?.text;
    return name != null && _defaults[name] != null
        ? _defaults[name]
        : read(path);
  }

  @override
  String? write(JsonPath path, Object? value, {required String step}) =>
      writeAll(<JsonPath, Object?>{path: value}, step: step);

  @override
  String? clear(JsonPath path, {required String step}) =>
      write(path, _defaults[path.from(panelRoot)?.text], step: step);

  @override
  String? writeAll(Map<JsonPath, Object?> values, {required String step}) {
    // The store takes a step for a flow map even when nothing is another.
    if (values.entries.every(
      (MapEntry<JsonPath, Object?> each) => read(each.key) == each.value,
    )) {
      return null;
    }
    Object? next = _document.read(JsonPath.document);
    for (final MapEntry<JsonPath, Object?> entry in values.entries) {
      next = jsonWith(next, entry.key, entry.value);
    }
    final Object? board = next is Map<String, Object?>
        ? panelRoot.read(next)
        : null;
    if (board is! Map<String, Object?>) return huiText('Cannot be read');
    return panelProblem(_store, board) ??
        _document.writeAll(values, step: step);
  }

  @override
  void addListener(void Function() listener) => _document.addListener(listener);
  @override
  void removeListener(void Function() listener) =>
      _document.removeListener(listener);
  @override
  Object? read(JsonPath path) => _document.read(path);
  @override
  Object? defaultAt(JsonPath path) => ownDefault(path);

  /// The file spells out what it does not have, such as a permission.
  @override
  bool isWritten(JsonPath path) => read(path) != null;
  @override
  String? insert(
    JsonPath list,
    int at,
    Object? value, {
    required String step,
  }) => _document.insert(list, at, value, step: step);
  @override
  String? remove(JsonPath path, {required String step}) =>
      clear(path, step: step);
  @override
  String? move(JsonPath list, int from, int to, {required String step}) =>
      _document.move(list, from, to, step: step);
  @override
  String? rename(
    JsonPath map,
    String from,
    String to, {
    required String step,
  }) => _document.rename(map, from, to, step: step);
  @override
  String? change(
    Object? Function(Map<String, Object?> document) edit, {
    required String step,
  }) => _document.change(edit, step: step);
  @override
  List<HuiIssue> problemsAt(JsonPath path) => _document.problemsAt(path);
  @override
  List<HuiIssue> problemsBelow(JsonPath path) => _document.problemsBelow(path);
  @override
  List<PlacedIssue> get problems => _document.problems;
}

/// The part of the world panel, with its guarded document.
final class PanelContext implements PropertyContext {
  PanelContext(this._part)
    : document = PanelDocument(_part.document, _part.workspace.store);

  final PropertyContext _part;

  @override
  final PanelDocument document;
  @override
  WorkspaceDocKind get kind => _part.kind;
  @override
  JsonPath get modelPath => _part.modelPath;
  @override
  EditorSession get session => _part.session;
  @override
  OpenWorkspace get workspace => _part.workspace;
  @override
  JsonPath get root => _part.root;
  @override
  JsonPath get partRoot => _part.partRoot;
  @override
  PartRef get part => _part.part;
  @override
  bool get advanced => _part.advanced;
  @override
  bool get locked => _part.locked;
  @override
  PropertyContext below(JsonPath path) => PanelContext(_part.below(path));
}
