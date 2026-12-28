library;

import 'dart:async';

import '../l10n/hui_localizations.dart';
import 'workspace_records.dart';

export 'workspace_records.dart' show WorkspaceDelta, WorkspaceRecordSet;

typedef WorkspaceStorageReader = String? Function(String key);
typedef WorkspaceStorageWriter = bool Function(String key, String value);
typedef WorkspaceRepositoryNoticeListener = void Function(
  WorkspaceRepositoryNotice notice,
);

enum WorkspaceRepositoryNoticeKind { changed, cleared }

final class WorkspaceRepositoryNotice {
  const WorkspaceRepositoryNotice({
    required this.kind,
    required this.key,
    this.revision,
  });

  final WorkspaceRepositoryNoticeKind kind;
  final String key;
  final int? revision;
}

final class WorkspaceRepositoryCorruption implements Exception {
  const WorkspaceRepositoryCorruption(this._message);

  final String _message;

  String get message => huiText(_message);

  @override
  String toString() => message;
}

abstract interface class WorkspaceRepository {
  FutureOr<String?> read(String key);

  FutureOr<bool> write(String key, String value);
}

abstract interface class RecoverableWorkspaceRepository {
  FutureOr<String?> readBackup(String key);

  FutureOr<String?> readRetainedCopy(String key);

  FutureOr<bool> restore(String key, String value);

  String? get lastFailure;
}

abstract interface class ObservableWorkspaceRepository {
  bool get requiresReload;

  void setNoticeListener(WorkspaceRepositoryNoticeListener listener);

  /// Hears no other tab any more, once its workspace is closed.
  void close();
}

abstract interface class WorkspaceMaintenanceRepository {
  FutureOr<bool> clear();
}

/// A store that keeps a workspace as records ([WorkspaceRecordSet]) and
/// takes a save as the records that changed. [WorkspaceRepository.read]
/// still answers the whole workspace, and [WorkspaceRepository.write] still
/// takes one, replacing every record.
abstract interface class IncrementalWorkspaceRepository {
  /// Writes [delta] in one transaction. False when nothing was written,
  /// including when the store does not hold [key] as records yet.
  FutureOr<bool> writeDelta(String key, WorkspaceDelta delta);
}

final class CallbackWorkspaceMaintenanceRepository
    implements WorkspaceRepository, WorkspaceMaintenanceRepository {
  const CallbackWorkspaceMaintenanceRepository({
    required this.reader,
    required this.writer,
    required this.clearer,
  });

  final WorkspaceStorageReader reader;
  final WorkspaceStorageWriter writer;
  final bool Function() clearer;

  @override
  String? read(String key) => reader(key);

  @override
  bool write(String key, String value) => writer(key, value);

  @override
  bool clear() => clearer();
}
