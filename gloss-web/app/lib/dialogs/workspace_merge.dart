import '../config/defaults.dart' show huiMaxMenuIdSegmentLength;
import '../doctype/doctype.dart';
import '../state/workspace.dart';

/// What the documents of a workspace file become in a workspace that has its
/// own.
final class WorkspaceAdditions {
  const WorkspaceAdditions._(
    this.folders,
    this.documents, {
    required this.taken,
    required this.known,
  });

  /// Puts what is new in [folders] and [documents] beside what [here] has.
  ///
  /// Everything gets a new id. A folder of the same name in the same place is
  /// used again. A runtime id that is taken gets a number, and the links
  /// between the added menus follow it.
  factory WorkspaceAdditions.of(
    Workspace here, {
    required List<WorkspaceFolder> folders,
    required List<WorkspaceDoc> documents,
  }) {
    final Set<(WorkspaceDocKind, String?, String)> known =
        <(WorkspaceDocKind, String?, String)>{
          for (final WorkspaceDoc doc in here.docs)
            (doc.kind, doc.runtimeId, doc.json),
        };
    final Set<WorkspaceDocKind> kinds = <WorkspaceDocKind>{
      for (final WorkspaceDoc doc in here.docs) doc.kind,
    };
    final Set<(WorkspaceDocKind, String)> used = <(WorkspaceDocKind, String)>{
      for (final WorkspaceDoc doc in here.docs) ?_idOf(doc),
    };
    final Set<(WorkspaceDocKind, String)> asked = <(WorkspaceDocKind, String)>{
      for (final WorkspaceDoc doc in documents) ?_idOf(doc),
    };

    final List<WorkspaceDoc> added = <WorkspaceDoc>[];
    final List<WorkspaceDoc> taken = <WorkspaceDoc>[];
    final Map<String, String> renamedMenus = <String, String>{};
    int same = 0;
    for (final WorkspaceDoc doc in documents) {
      if (known.contains((doc.kind, doc.runtimeId, doc.json))) {
        same++;
        continue;
      }
      if (DocumentTypeRegistry.of(doc.kind).fixedRuntimeId != null &&
          kinds.contains(doc.kind)) {
        taken.add(doc);
        continue;
      }
      String? id = doc.runtimeId;
      if (_idOf(doc) case final (WorkspaceDocKind, String) wanted
          when used.contains(wanted)) {
        id = _freeId(
          doc.runtimeId!,
          (String other) =>
              used.contains((doc.kind, other)) ||
              asked.contains((doc.kind, other)),
        );
        if (doc.kind == DocumentTypes.menu.kind) {
          renamedMenus[doc.runtimeId!] = id;
        }
      }
      if (id != null) used.add((doc.kind, id.toLowerCase()));
      added.add(
        WorkspaceDoc(
          id: newWorkspaceUuid(),
          title: doc.title,
          runtimeId: id,
          json: doc.json,
          updatedAt: doc.updatedAt,
          folderId: doc.folderId,
          kind: doc.kind,
          presetContext: doc.presetContext,
        ),
      );
    }
    for (final MapEntry<String, String> renamed in renamedMenus.entries) {
      for (final WorkspaceDoc doc in added) {
        doc.json =
            DocumentTypeRegistry.of(doc.kind)
                .rewriteForMenuRename(doc, renamed.key, renamed.value)
                .json ??
            doc.json;
      }
    }
    return WorkspaceAdditions._(
      _place(here, folders, added),
      added,
      taken: taken,
      known: same,
    );
  }

  /// The new folders, each after the one it lies in.
  final List<WorkspaceFolder> folders;
  final List<WorkspaceDoc> documents;

  /// Documents of a kind that exists once and that the workspace has already.
  final List<WorkspaceDoc> taken;

  /// How many are there already, word for word.
  final int known;

  static (WorkspaceDocKind, String)? _idOf(WorkspaceDoc doc) =>
      doc.runtimeId == null ? null : (doc.kind, doc.runtimeId!.toLowerCase());

  static String _freeId(String wanted, bool Function(String id) isTaken) {
    final int slash = wanted.lastIndexOf('/') + 1;
    final String place = wanted.substring(0, slash);
    final String name = wanted.substring(slash);
    for (int number = 2; ; number++) {
      final String end = '-${number.toString().padLeft(2, '0')}';
      final int room = huiMaxMenuIdSegmentLength - end.length;
      final String id =
          '$place${name.length > room ? name.substring(0, room) : name}$end';
      if (!isTaken(id.toLowerCase())) return id;
    }
  }

  /// Gives [added] the ids of folders here, and returns the folders to make.
  static List<WorkspaceFolder> _place(
    Workspace here,
    List<WorkspaceFolder> folders,
    List<WorkspaceDoc> added,
  ) {
    final Map<String, WorkspaceFolder> theirs = <String, WorkspaceFolder>{
      for (final WorkspaceFolder folder in folders) folder.id: folder,
    };
    final Map<String, String> ours = <String, String>{};
    final List<WorkspaceFolder> made = <WorkspaceFolder>[];
    String? placeOf(String? id) {
      final WorkspaceFolder? folder = theirs[id];
      if (folder == null) return null;
      if (ours[folder.id] case final String known) return known;
      final String? parent = placeOf(folder.parentId);
      for (final WorkspaceFolder other in <WorkspaceFolder>[
        ...here.folders,
        ...made,
      ]) {
        if (other.parentId == parent && other.title == folder.title) {
          return ours[folder.id] = other.id;
        }
      }
      made.add(
        WorkspaceFolder(
          id: newWorkspaceUuid(),
          title: folder.title,
          parentId: parent,
          updatedAt: folder.updatedAt,
        ),
      );
      return ours[folder.id] = made.last.id;
    }

    for (final WorkspaceDoc doc in added) {
      doc.folderId = placeOf(doc.folderId);
    }
    return made;
  }
}
