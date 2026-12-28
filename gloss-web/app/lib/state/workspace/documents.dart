part of '../workspace.dart';

enum WorkspaceDocKind {
  menu,
  containerPreview,
  panel,
  hologram,
  animation,
  scoreboard,
  surface,
  motd,
  connections,
  channel,
  emoji,
  bubbleStyle,
  damageIndicators,
  entityOverlays,
  tablist,
  realDrops,
  inventory,
  nameplate,
  nametag,
  marker,
  names,
  strings,
  waypoint,
  glyph,
  behavior,
  presets,
  leaderboard;

  bool get hasRuntimeId => this != WorkspaceDocKind.panel;

  /// World panels were stored as `board` before the Gloss rename. Stored
  /// documents carrying the old slug must keep loading forever, so the legacy
  /// name maps here rather than being migrated in place.
  static const String _legacyPanelName = 'board';

  static WorkspaceDocKind? fromName(Object? raw) {
    if (raw == _legacyPanelName) return WorkspaceDocKind.panel;
    for (final WorkspaceDocKind value in values) {
      if (value.name == raw) return value;
    }
    return null;
  }
}

class WorkspaceFolder {
  WorkspaceFolder({
    required this.id,
    required this.title,
    required this.updatedAt,
    this.parentId,
  });

  final String id;
  String title;
  String? parentId;
  int updatedAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'title': title,
    'parentId': parentId,
    'updatedAt': updatedAt,
  };

  static WorkspaceFolder? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? id = raw['id'];
    if (id is! String || !isWorkspaceUuid(id)) return null;
    final Object? title = raw['title'];
    final Object? parentId = raw['parentId'];
    final Object? updatedAt = raw['updatedAt'];
    if (parentId != null &&
        (parentId is! String || !isWorkspaceUuid(parentId))) {
      return null;
    }
    return WorkspaceFolder(
      id: id,
      title: normalizeWorkspaceTitle(title, fallback: huiText('Folder')),
      parentId: parentId as String?,
      updatedAt: updatedAt is num ? updatedAt.toInt() : 0,
    );
  }
}

class WorkspaceDoc {
  WorkspaceDoc({
    required this.id,
    required this.title,
    required this.runtimeId,
    required this.json,
    required this.updatedAt,
    required this.folderId,
    this.kind = WorkspaceDocKind.menu,
    this.presetContext,
  });

  final String id;
  String title;
  String? runtimeId;
  String json;
  WorkspaceDocKind kind;
  String? folderId;
  int updatedAt;

  String? presetContext;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'title': title,
    'runtimeId': runtimeId,
    'json': json,
    'updatedAt': updatedAt,
    'kind': kind.name,
    'folderId': folderId,
    if (presetContext != null) 'presetContext': presetContext,
  };

  static WorkspaceDoc? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? id = raw['id'];
    final Object? json = raw['json'];
    final WorkspaceDocKind? kind = WorkspaceDocKind.fromName(raw['kind']);
    final Object? folderId = raw['folderId'];
    if (id is! String || !isWorkspaceUuid(id)) return null;
    if (json is! String || json.isEmpty || !_isJson(json)) return null;
    if (kind == null) return null;
    if (folderId != null &&
        (folderId is! String || !isWorkspaceUuid(folderId))) {
      return null;
    }

    String? runtimeId;
    if (kind.hasRuntimeId) {
      final Object? rawRuntimeId = raw['runtimeId'];
      if (rawRuntimeId is! String || validateMenuId(rawRuntimeId) != null) {
        return null;
      }
      runtimeId = rawRuntimeId;
    }
    final Object? updatedAt = raw['updatedAt'];
    return WorkspaceDoc(
      id: id,
      title: normalizeWorkspaceTitle(
        raw['title'],
        fallback: runtimeId ?? huiText('Untitled panel'),
      ),
      runtimeId: runtimeId,
      json: json,
      updatedAt: updatedAt is num ? updatedAt.toInt() : 0,
      kind: kind,
      folderId: folderId as String?,
      presetContext: raw['presetContext'] is String
          ? raw['presetContext'] as String
          : null,
    );
  }
}

class WorkspaceDocumentUpdate {
  const WorkspaceDocumentUpdate({
    required this.documentId,
    this.runtimeId,
    this.json,
  });

  final String documentId;
  final String? runtimeId;
  final String? json;
}

class WorkspaceRuntimeIdConflict {
  const WorkspaceRuntimeIdConflict({
    required this.kind,
    required this.runtimeId,
    required this.documents,
  });

  final WorkspaceDocKind kind;
  final String runtimeId;
  final List<WorkspaceDoc> documents;
}

typedef _WorkspaceMessage = String Function();

_WorkspaceMessage _workspaceText(
  String english, [
  Map<String, Object?> arguments = const <String, Object?>{},
]) {
  final Map<String, Object?> captured = Map<String, Object?>.of(arguments);
  return () => huiText(english, captured);
}

_WorkspaceMessage _workspacePlural(
  String key,
  int count, {
  required String oneEnglish,
  required String otherEnglish,
}) =>
    () => huiPlural(
      key,
      count,
      oneEnglish: oneEnglish,
      otherEnglish: otherEnglish,
    );

class WorkspacePortableStateCheck {
  WorkspacePortableStateCheck({
    required this.isValid,
    required this.documentCount,
    required this.folderCount,
    String? warning,
    String? error,
  }) : _warning = warning == null ? null : _workspaceText(warning),
       _error = error == null ? null : _workspaceText(error);

  const WorkspacePortableStateCheck._messages({
    required this.isValid,
    required this.documentCount,
    required this.folderCount,
    this._warning,
  }) : _error = null;

  final bool isValid;
  final int documentCount;
  final int folderCount;
  final _WorkspaceMessage? _warning;
  final _WorkspaceMessage? _error;

  String? get warning => _warning?.call();

  String? get error => _error?.call();
}
