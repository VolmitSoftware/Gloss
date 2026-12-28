import 'dart:async';

import 'package:gloss_editor/services/storage_service.dart';
import 'package:gloss_editor/state/workspace_repository.dart';

final class CallbackWorkspaceRepository implements WorkspaceRepository {
  const CallbackWorkspaceRepository({
    required this.reader,
    required this.writer,
  });

  final WorkspaceStorageReader reader;
  final WorkspaceStorageWriter writer;

  @override
  String? read(String key) => reader(key);

  @override
  bool write(String key, String value) => writer(key, value);
}

/// A store whose writes end when [wait] does, as those of a browser with many
/// documents end later.
final class SlowWorkspaceRepository implements WorkspaceRepository {
  Completer<void>? wait;

  @override
  String? read(String key) => StorageService.read(key);

  @override
  Future<bool> write(String key, String value) async {
    await wait?.future;
    return StorageService.write(key, value);
  }
}

/// Keeps workspaces in the page storage, each as one text.
final class LocalStorageWorkspaceRepository
    implements
        WorkspaceRepository,
        RecoverableWorkspaceRepository,
        WorkspaceMaintenanceRepository {
  const LocalStorageWorkspaceRepository();

  @override
  String? get lastFailure => null;

  @override
  String? read(String key) => StorageService.read(key);

  @override
  String? readBackup(String key) => null;

  @override
  String? readRetainedCopy(String key) => StorageService.read(key);

  @override
  bool restore(String key, String value) => StorageService.write(key, value);

  @override
  bool write(String key, String value) => StorageService.write(key, value);

  @override
  bool clear() {
    final bool current = StorageService.remove('gloss.workspace.v2');
    final bool legacy = StorageService.remove('gloss.workspace.v1');
    // Pre-rebrand copies must go too, or the one-time key migration could
    // resurrect them after a reset.
    StorageService.remove('holoui.workspace.v2');
    StorageService.remove('holoui.workspace.v1');
    return current && legacy;
  }
}
