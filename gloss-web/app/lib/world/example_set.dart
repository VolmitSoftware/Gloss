import '../doctype/doctype.dart';
import '../state/workspace.dart';

part 'example_set.g.dart';

/// Kind, name and text.
typedef ExampleDocument = (String, String, String);

/// Documents that show together what Gloss can do, for an empty workspace.
abstract final class ExampleSet {
  static List<ExampleDocument> get documents => _documents;

  /// Those of them whose name is still free in [workspace].
  static List<ExampleDocument> missingIn(Workspace workspace) {
    final Set<(WorkspaceDocKind, String?)> there =
        <(WorkspaceDocKind, String?)>{
          for (final WorkspaceDoc doc in workspace.docs)
            (doc.kind, doc.runtimeId),
        };
    return <ExampleDocument>[
      for (final ExampleDocument it in _documents)
        if (!there.contains((_kindOf(it), it.$2))) it,
    ];
  }

  static WorkspaceDocKind _kindOf(ExampleDocument document) =>
      DocumentTypeRegistry.byKindName(document.$1)!.kind;

  /// Puts [documents] into [workspace] in one step. The ids of what is new
  /// there, or nothing when it cannot write.
  static Set<String> addTo(
    Workspace workspace,
    Iterable<ExampleDocument> documents,
  ) {
    final int now = DateTime.now().millisecondsSinceEpoch;
    final List<WorkspaceDoc> added = <WorkspaceDoc>[
      for (final ExampleDocument it in documents)
        WorkspaceDoc(
          id: newWorkspaceUuid(),
          title: it.$2,
          runtimeId: it.$2,
          json: it.$3,
          updatedAt: now,
          folderId: null,
          kind: _kindOf(it),
        ),
    ];
    return workspace.applyBatch(documents: added)
        ? <String>{for (final WorkspaceDoc doc in added) doc.id}
        : const <String>{};
  }
}
