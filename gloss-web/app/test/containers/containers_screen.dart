import 'dart:convert';

import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/part_tree.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/document_view.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/screen_driver.dart';

/// The editor with one document of [kind], from [json] or from the fixture of
/// its kind. [others] stand beside it by their titles.
Future<ScreenDriver> openKind(
  WorkspaceDocKind kind, {
  Object? json,
  Map<String, (WorkspaceDocKind, Object)> others =
      const <String, (WorkspaceDocKind, Object)>{},
  double width = 1440,
  EditorMode mode = EditorMode.advanced,
}) async {
  final MemoryHost host = MemoryHost();
  final Workspace workspace = await Workspace.open(
    repository: host.openWorkspaces(),
  );
  for (final MapEntry<String, (WorkspaceDocKind, Object)> other
      in others.entries) {
    workspace.create(
      title: other.key,
      kind: other.value.$1,
      json: jsonEncode(other.value.$2),
    );
  }
  workspace.create(
    title: kind.name,
    json: json == null ? fixtureText(kind) : jsonEncode(json),
    kind: kind,
  );
  await workspace.writesSettled;
  workspace.dispose();
  final ScreenDriver screen = await ScreenDriver.open(
    host: host,
    width: width,
    touch: width < 500,
    mode: mode,
  );
  await screen.settle();
  return screen;
}

extension OpenDocument on ScreenDriver {
  EditorStore get store => session.open!.store;
  PartTree get tree => session.parts!;

  /// What the file says at [path].
  Object? file(String path) => path.isEmpty
      ? store.authoredJson
      : JsonPath(path).read(store.authoredJson);

  Future<void> undo() {
    page.run(store.performUndo);
    return settle();
  }

  /// Opens a part the way a press in Contents does.
  Future<void> openPart(PartRef part) {
    page.run(() => session.ui.openPart(part));
    return settle();
  }

  PartGroup group(String id, {PartRef? within}) =>
      (within == null ? tree.spec.groups : tree.find(within)!.group!.below)
          .firstWhere((PartGroup group) => group.id == id);

  /// The rows of a group in Contents.
  List<PartLine> lines(String id, {PartRef? within}) => <PartLine>[
    for (final OpenPart part in tree.entries(
      group(id, within: within),
      within: within == null ? null : tree.find(within),
    ))
      part.line,
  ];

  /// Presses "+" of the group [id] for [what].
  Future<void> add(String id, {String? what, PartRef? within}) {
    final PartGroup into = group(id, within: within);
    page.run(
      () => tree.add(
        into,
        what == null
            ? into.add.first
            : into.add.firstWhere((PartAdd add) => add.label.text == what),
        within: within == null ? null : tree.find(within),
      ),
    );
    return settle();
  }

  /// Types a name into a field with a list and takes it with Enter.
  Future<void> pick(String field, String name) async {
    await focus(field);
    await type(field, name);
    return key('Enter');
  }

  /// Takes an entry of the "..." menu of the open part.
  Future<void> action(String label) {
    final OpenPart part = tree.find(session.ui.part)!;
    page.run(
      () => part.group!.actions
          .firstWhere((PartAction action) => action.label.text == label)
          .run(part.context),
    );
    return settle();
  }
}
