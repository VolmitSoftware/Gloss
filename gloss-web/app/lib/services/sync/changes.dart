part of '../editor_sync_controller.dart';

/// A document's place relative to the server, shown as a library badge.
enum SyncDocState {
  /// Edited here since the server copy.
  changedHere,

  /// The server copy moved while this tab edited it too.
  changedOnServer,

  /// Exists here only; Publish creates it.
  added,

  /// Deleted here; Publish deletes it on the server.
  deleted,

  /// The last publish could not apply it; pick a copy.
  conflict;

  String get label => switch (this) {
    SyncDocState.changedHere => huiText('Changed here'),
    SyncDocState.changedOnServer => huiText('Changed on server'),
    SyncDocState.added => huiText('New'),
    SyncDocState.deleted => huiText('Deleted'),
    SyncDocState.conflict => huiText('Conflict'),
  };

  /// Whether the owner must choose a copy before it can publish.
  bool get needsChoice =>
      this == SyncDocState.changedOnServer || this == SyncDocState.conflict;
}

/// One row of "Review changes".
final class SyncChange {
  const SyncChange({
    required this.key,
    required this.kind,
    required this.id,
    required this.name,
    required this.state,
    this.docId,
    this.image = false,
  });

  /// [editorSyncKey], or [editorSyncImageKey] for an image.
  final String key;
  final String kind;
  final String id;
  final String name;
  final SyncDocState state;

  /// The workspace document, when there is one to open.
  final String? docId;
  final bool image;
}

/// Review changes in two groups: what Publish writes or asks a choice for,
/// then what it deletes, so a deletion never hides among edits.
({List<SyncChange> writes, List<SyncChange> deletes}) reviewGroups(
  List<SyncChange> changes,
) => (
  writes: <SyncChange>[
    for (final SyncChange change in changes)
      if (change.state != SyncDocState.deleted) change,
  ],
  deletes: <SyncChange>[
    for (final SyncChange change in changes)
      if (change.state == SyncDocState.deleted) change,
  ],
);

/// The copy of this browser before the server's took its place.
final class _ReplacedCopy {
  _ReplacedCopy({
    this.document,
    this.image,
    this.base,
    this.imageBase,
    this.conflict,
  });

  final WorkspaceDoc? document;
  final StoredImage? image;
  final SyncBaseDocument? base;
  final SyncBaseImage? imageBase;
  final String? conflict;

  /// The server's copy as it came into the workspace, null when there is none.
  String? landed;
}
