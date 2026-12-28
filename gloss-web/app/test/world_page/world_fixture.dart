import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/world/example_set.dart';
import 'package:gloss_editor/world/world_documents.dart';

/// A store with [documents] and nothing else.
EditorStore storeOf(Iterable<ExampleDocument> documents) {
  final Map<String, String> kept = <String, String>{};
  final Workspace workspace = Workspace(
    read: (String key) => kept[key],
    write: (String key, String value) {
      kept[key] = value;
      return true;
    },
  );
  ExampleSet.addTo(workspace, documents);
  return EditorStore(workspace: workspace, autosaveDelay: Duration.zero);
}

EditorStore exampleStore() => storeOf(ExampleSet.documents);

String idOf(WorldDocuments documents, String kind, String name) => documents.all
    .firstWhere((it) => it.type.kind.name == kind && it.runtimeId == name)
    .id;
