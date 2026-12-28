part of '../workspace.dart';

class _WorkspaceState {
  const _WorkspaceState({
    required this.workspaceId,
    required this.folders,
    required this.docs,
    required this.activeId,
    this.revision = 0,
  });

  final String workspaceId;
  final List<WorkspaceFolder> folders;
  final List<WorkspaceDoc> docs;
  final String? activeId;

  /// The revision storage held it at; 0 for state that never was stored.
  final int revision;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'schemaVersion': Workspace.schemaVersion,
    'workspaceId': workspaceId,
    'folders': folders
        .map((WorkspaceFolder folder) => folder.toJson())
        .toList(),
    'documents': docs.map((WorkspaceDoc doc) => doc.toJson()).toList(),
    'activeDocumentId': activeId,
  };
}

class _DecodedWorkspace {
  const _DecodedWorkspace(this.state, this.warning);

  final _WorkspaceState state;
  final _WorkspaceMessage? warning;
}

class _FutureWorkspaceVersion implements Exception {
  const _FutureWorkspaceVersion(this.message);

  final String message;
}

final RegExp _workspaceUuidPattern = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  caseSensitive: false,
);

bool isWorkspaceUuid(String value) => _workspaceUuidPattern.hasMatch(value);

String newWorkspaceUuid() {
  final Random random = Random.secure();
  final List<int> bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final String hex = bytes
      .map((int byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
      '${hex.substring(20)}';
}

String normalizeWorkspaceTitle(Object? raw, {required String fallback}) {
  if (raw is! String) return fallback;
  final StringBuffer out = StringBuffer();
  for (final int rune in raw.trim().runes) {
    if (rune >= 32 && rune != 127) out.writeCharCode(rune);
    if (out.length >= 120) break;
  }
  final String title = out.toString().trim();
  return title.isEmpty ? fallback : title;
}

bool _isJson(String raw) {
  try {
    jsonDecode(raw);
    return true;
  } catch (_) {
    return false;
  }
}

/// One document's fields as a layered store last took them.
final class _StoredDoc {
  _StoredDoc(WorkspaceDoc doc)
    : title = doc.title,
      runtimeId = doc.runtimeId,
      json = doc.json,
      kind = doc.kind,
      folderId = doc.folderId,
      updatedAt = doc.updatedAt,
      presetContext = doc.presetContext;

  final String title;
  final String? runtimeId;
  final String json;
  final WorkspaceDocKind kind;
  final String? folderId;
  final int updatedAt;
  final String? presetContext;

  bool matches(WorkspaceDoc doc) =>
      (identical(json, doc.json) || json == doc.json) &&
      updatedAt == doc.updatedAt &&
      title == doc.title &&
      runtimeId == doc.runtimeId &&
      kind == doc.kind &&
      folderId == doc.folderId &&
      presetContext == doc.presetContext;
}

typedef _StoredFolder = (String, String, String?, int);

/// The workspace as a layered store holds it.
final class _StoredLayout {
  _StoredLayout({
    required this.workspaceId,
    required this.activeId,
    required this.order,
    required this.folders,
    required this.documents,
  });

  factory _StoredLayout.ofState(_WorkspaceState state) => _StoredLayout(
    workspaceId: state.workspaceId,
    activeId: state.activeId,
    order: <String>[for (final WorkspaceDoc doc in state.docs) doc.id],
    folders: _foldersOf(state.folders),
    documents: <String, _StoredDoc>{
      for (final WorkspaceDoc doc in state.docs) doc.id: _StoredDoc(doc),
    },
  );

  factory _StoredLayout.of(Workspace workspace) =>
      _StoredLayout.ofState(workspace._snapshot());

  final String workspaceId;
  final String? activeId;
  final List<String> order;
  final List<_StoredFolder> folders;
  final Map<String, _StoredDoc> documents;

  static List<_StoredFolder> _foldersOf(List<WorkspaceFolder> folders) =>
      <_StoredFolder>[
        for (final WorkspaceFolder folder in folders)
          (folder.id, folder.title, folder.parentId, folder.updatedAt),
      ];

  /// What [workspace] writes over [before] at [revision], and the layout it
  /// leaves; a null delta when nothing changed.
  static (WorkspaceDelta?, _StoredLayout) changes(
    _StoredLayout before,
    Workspace workspace,
    int revision,
  ) {
    final Map<String, String> written = <String, String>{};
    final Map<String, _StoredDoc> documents = <String, _StoredDoc>{};
    final List<String> order = <String>[];
    for (final WorkspaceDoc doc in workspace._docs) {
      order.add(doc.id);
      final _StoredDoc? stored = before.documents[doc.id];
      if (stored != null && stored.matches(doc)) {
        documents[doc.id] = stored;
        continue;
      }
      documents[doc.id] = _StoredDoc(doc);
      written[doc.id] = jsonEncode(doc.toJson());
    }
    final Set<String> removed = <String>{
      for (final String id in before.documents.keys)
        if (!documents.containsKey(id)) id,
    };
    final List<_StoredFolder> folders = _foldersOf(workspace._folders);
    final bool moved =
        !_sameList(order, before.order) || !_sameList(folders, before.folders);
    final _StoredLayout after = _StoredLayout(
      workspaceId: workspace._workspaceId,
      activeId: workspace._activeId,
      order: moved ? order : before.order,
      folders: moved ? folders : before.folders,
      documents: documents,
    );
    if (written.isEmpty &&
        removed.isEmpty &&
        !moved &&
        after.activeId == before.activeId &&
        after.workspaceId == before.workspaceId) {
      return (null, after);
    }
    return (
      WorkspaceDelta(
        header: jsonEncode(<String, Object?>{
          'schemaVersion': layeredWorkspaceSchema,
          'workspaceId': after.workspaceId,
          'revision': revision,
          'activeDocumentId': after.activeId,
        }),
        layout: moved
            ? jsonEncode(<String, Object?>{
                'folders': <Map<String, dynamic>>[
                  for (final WorkspaceFolder folder in workspace._folders)
                    folder.toJson(),
                ],
                'documents': order,
              })
            : null,
        documents: written,
        removed: removed,
      ),
      after,
    );
  }

  static bool _sameList<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (int index = 0; index < a.length; index++) {
      if (a[index] != b[index]) return false;
    }
    return true;
  }
}
