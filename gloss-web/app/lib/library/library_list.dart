/// The lines of the Library: what the search finds, the order of the rows, and
/// how documents lie under their kinds or in their folders.
library;

import '../config/kind_groups.dart';
import '../doctype/doctype.dart';
import '../state/workspace.dart';

/// The documents of one kind group, sorted.
final class LibraryGroup {
  const LibraryGroup(this.group, this.documents);

  final KindGroup group;
  final List<WorkspaceDoc> documents;
}

/// Whether [doc] matches [query] by title, runtime id, kind label or the
/// [folder] it lies in, ignoring case and outer spaces. A blank query matches
/// every document.
bool libraryDocumentMatches(
  WorkspaceDoc doc,
  String query, {
  String folder = '',
}) {
  final String needle = query.trim().toLowerCase();
  if (needle.isEmpty) return true;
  final KindInfo info = kindInfo(doc.kind);
  return <String?>[
    doc.title,
    doc.runtimeId,
    info.label,
    info.singular,
    folder,
  ].any((String? text) => text != null && text.toLowerCase().contains(needle));
}

/// Kind group first, then the kind's place in [kindInfos], then the title.
int compareLibraryDocuments(WorkspaceDoc a, WorkspaceDoc b) {
  final int group = groupOf(a.kind).index.compareTo(groupOf(b.kind).index);
  if (group != 0) return group;
  final int kind = _kindOrder(a.kind).compareTo(_kindOrder(b.kind));
  if (kind != 0) return kind;
  final int title = a.title.toLowerCase().compareTo(b.title.toLowerCase());
  return title != 0 ? title : a.id.compareTo(b.id);
}

int _kindOrder(WorkspaceDocKind kind) =>
    kindInfos.indexWhere((KindInfo info) => info.kind == kind);

/// [documents] under their kind groups, in group order; groups with none
/// are left out.
List<LibraryGroup> groupLibraryDocuments(Iterable<WorkspaceDoc> documents) {
  final List<WorkspaceDoc> sorted = List<WorkspaceDoc>.of(documents)
    ..sort(compareLibraryDocuments);
  return <LibraryGroup>[
    for (final KindGroup group in KindGroup.values)
      if (sorted.any((WorkspaceDoc doc) => groupOf(doc.kind) == group))
        LibraryGroup(group, <WorkspaceDoc>[
          for (final WorkspaceDoc doc in sorted)
            if (groupOf(doc.kind) == group) doc,
        ]),
  ];
}

enum LibraryLineKind { group, kind, folder, document }

/// One line of the Library.
final class LibraryLine {
  const LibraryLine._(
    this.type,
    this.depth, {
    this.group,
    this.kind,
    this.folder,
    this.doc,
    this.open,
    this.documents = const <WorkspaceDoc>[],
    this.count = 0,
    this.standsForKind = false,
  });

  final LibraryLineKind type;
  final int depth;

  /// The group of kinds of a heading.
  final KindGroup? group;

  /// The kind of a line that holds its documents.
  final WorkspaceDocKind? kind;
  final WorkspaceFolder? folder;
  final WorkspaceDoc? doc;

  /// Whether the lines under it show. Null for a document.
  final bool? open;

  /// The listed documents right under it.
  final List<WorkspaceDoc> documents;

  /// How many entries it has.
  final int count;

  /// A document whose kind has one file on a server, so it stands where the
  /// line of its kind would.
  final bool standsForKind;

  /// The id of the row. It says what the line is, because a folder and a
  /// document could have the same one.
  String get id => switch (type) {
    LibraryLineKind.group => groupLine(group!),
    LibraryLineKind.kind => kindLine(kind!),
    LibraryLineKind.folder => folderLine(folder!.id),
    LibraryLineKind.document => documentLine(doc!.id),
  };

  static const String groupPrefix = 'library-group-';
  static String groupLine(KindGroup group) => '$groupPrefix${group.name}';
  static String kindLine(WorkspaceDocKind kind) => 'library-kind-${kind.name}';
  static String folderLine(String id) => 'library-folder-$id';
  static String documentLine(String id) => 'library-doc-$id';
}

/// The documents under their kinds, the kinds under their groups. Only kinds
/// that have a document are listed.
///
/// [isOpen] answers for the id of a group or a kind.
List<LibraryLine> kindLines(
  Iterable<WorkspaceDoc> docs, {
  required bool Function(String id, int count) isOpen,
}) {
  final List<LibraryLine> lines = <LibraryLine>[];
  for (final LibraryGroup group in groupLibraryDocuments(docs)) {
    final bool open = isOpen(
      LibraryLine.groupLine(group.group),
      group.documents.length,
    );
    lines.add(
      LibraryLine._(
        LibraryLineKind.group,
        0,
        group: group.group,
        open: open,
        documents: group.documents,
        count: group.documents.length,
      ),
    );
    if (!open) continue;
    int at = 0;
    while (at < group.documents.length) {
      final WorkspaceDocKind kind = group.documents[at].kind;
      int end = at + 1;
      while (end < group.documents.length &&
          group.documents[end].kind == kind) {
        end++;
      }
      final List<WorkspaceDoc> own = group.documents.sublist(at, end);
      at = end;
      if (own.length == 1 &&
          DocumentTypeRegistry.of(kind).fixedRuntimeId != null) {
        lines.add(
          LibraryLine._(
            LibraryLineKind.document,
            1,
            doc: own.single,
            standsForKind: true,
          ),
        );
        continue;
      }
      final bool shown = isOpen(LibraryLine.kindLine(kind), own.length);
      lines.add(
        LibraryLine._(
          LibraryLineKind.kind,
          1,
          kind: kind,
          open: shown,
          documents: own,
          count: own.length,
        ),
      );
      if (!shown) continue;
      for (final WorkspaceDoc doc in own) {
        lines.add(LibraryLine._(LibraryLineKind.document, 2, doc: doc));
      }
    }
  }
  return lines;
}

/// The folders as they are stored, each followed by its folders and then its
/// documents, and after them the documents that lie in no folder.
///
/// [listed] says which documents show. While [filtering], a folder without
/// one at any depth is left out; otherwise it stays, because an empty folder
/// can take documents. [elsewhere] are documents that the mode leaves out: a
/// folder that holds nothing but those is left out as well.
List<LibraryLine> folderLines({
  required Iterable<WorkspaceFolder> folders,
  required Iterable<WorkspaceDoc> docs,
  required bool Function(WorkspaceDoc doc) listed,
  required bool Function(WorkspaceDoc doc) elsewhere,
  required bool filtering,
  required bool Function(String id, int count) isOpen,
}) {
  final Map<String?, List<WorkspaceFolder>> childFolders =
      <String?, List<WorkspaceFolder>>{};
  for (final WorkspaceFolder folder in folders) {
    childFolders
        .putIfAbsent(folder.parentId, () => <WorkspaceFolder>[])
        .add(folder);
  }
  for (final List<WorkspaceFolder> list in childFolders.values) {
    list.sort(
      (WorkspaceFolder a, WorkspaceFolder b) =>
          a.title.toLowerCase().compareTo(b.title.toLowerCase()),
    );
  }
  final Map<String?, List<WorkspaceDoc>> listedIn =
      <String?, List<WorkspaceDoc>>{};
  final Set<String?> hiddenIn = <String?>{};
  for (final WorkspaceDoc doc in docs) {
    if (elsewhere(doc)) {
      hiddenIn.add(doc.folderId);
    } else if (listed(doc)) {
      listedIn.putIfAbsent(doc.folderId, () => <WorkspaceDoc>[]).add(doc);
    }
  }
  for (final List<WorkspaceDoc> list in listedIn.values) {
    list.sort(compareLibraryDocuments);
  }

  // Whether something under a folder is so. A damaged workspace can have a
  // folder inside of itself.
  bool Function(String id) under(bool Function(String id) own) {
    final Map<String, bool> known = <String, bool>{};
    bool look(String id) {
      if (known[id] case final bool answer) return answer;
      known[id] = false;
      return known[id] =
          own(id) ||
          (childFolders[id] ?? const <WorkspaceFolder>[]).any(
            (WorkspaceFolder child) => look(child.id),
          );
    }

    return look;
  }

  final bool Function(String id) holdsListed = under(listedIn.containsKey);
  final bool Function(String id) holdsHidden = under(hiddenIn.contains);
  bool shown(WorkspaceFolder folder) =>
      holdsListed(folder.id) || (!filtering && !holdsHidden(folder.id));

  final List<LibraryLine> lines = <LibraryLine>[];
  final Set<String> drawn = <String>{};
  void addFolder(WorkspaceFolder folder, int depth) {
    if (!drawn.add(folder.id)) return;
    final List<WorkspaceFolder> inner = <WorkspaceFolder>[
      for (final WorkspaceFolder child
          in childFolders[folder.id] ?? const <WorkspaceFolder>[])
        if (shown(child)) child,
    ];
    final List<WorkspaceDoc> own =
        listedIn[folder.id] ?? const <WorkspaceDoc>[];
    final int count = inner.length + own.length;
    final bool open = isOpen(LibraryLine.folderLine(folder.id), count);
    lines.add(
      LibraryLine._(
        LibraryLineKind.folder,
        depth,
        folder: folder,
        open: open,
        documents: own,
        count: count,
      ),
    );
    if (!open) return;
    for (final WorkspaceFolder child in inner) {
      addFolder(child, depth + 1);
    }
    for (final WorkspaceDoc doc in own) {
      lines.add(LibraryLine._(LibraryLineKind.document, depth + 1, doc: doc));
    }
  }

  for (final WorkspaceFolder folder
      in childFolders[null] ?? const <WorkspaceFolder>[]) {
    if (shown(folder)) addFolder(folder, 0);
  }
  for (final WorkspaceDoc doc in listedIn[null] ?? const <WorkspaceDoc>[]) {
    lines.add(LibraryLine._(LibraryLineKind.document, 0, doc: doc));
  }
  return lines;
}

/// The titles of the folders around [folderId], the outermost first.
String folderPath(Workspace workspace, String? folderId) {
  final List<String> titles = <String>[];
  final Set<String> seen = <String>{};
  String? id = folderId;
  while (id != null && seen.add(id)) {
    final WorkspaceFolder? folder = workspace.folderById(id);
    if (folder == null) break;
    titles.insert(0, folder.title);
    id = folder.parentId;
  }
  return titles.join(' / ');
}
