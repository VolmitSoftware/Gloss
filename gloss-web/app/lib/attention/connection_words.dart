/// A server connection's state in two or three words, and its tone.
library;

import 'package:arcane_ui/workbench.dart' show WorkTone;

import '../l10n/hui_localizations.dart';
import '../services/editor_sync.dart'
    show EditorSyncStatus, canPublishEditorSyncStatus;
import '../services/server/server_connection.dart';
import '../services/server/transport.dart';

/// The state of a saved server on the start page: Online, Checking or Not
/// reachable (from a reachability check or the live connection), Pairing
/// ended, or Not paired in this tab.
(String, WorkTone) serverState(
  ConnectionStatus status, {
  required bool paired,
}) {
  if (status.phase == ConnectionPhase.needsPairing) {
    return (huiText('Pairing ended'), WorkTone.problem);
  }
  if (!paired) return (huiText('Not paired here'), WorkTone.neutral);
  return switch (status.phase) {
    ConnectionPhase.online => (huiText('Online'), WorkTone.success),
    // A retry after a failed attempt is still not reachable; only a first
    // attempt is checking, so the word never alternates.
    ConnectionPhase.connecting when status.attempt > 0 => (
      huiText('Not reachable'),
      WorkTone.warning,
    ),
    ConnectionPhase.connecting => (huiText('Checking'), WorkTone.neutral),
    // Waiting out a retry: the server did not answer the last check.
    ConnectionPhase.reconnecting => (
      huiText('Not reachable'),
      WorkTone.warning,
    ),
    ConnectionPhase.refused => (huiText('Refused'), WorkTone.problem),
    ConnectionPhase.needsPairing => (
      huiText('Pairing ended'),
      WorkTone.problem,
    ),
    ConnectionPhase.offline =>
      status.probed
          ? (huiText('Not reachable'), WorkTone.warning)
          : (huiText('Checking'), WorkTone.neutral),
  };
}

/// The way to the server that is in use, for Advanced.
String pathLabel(ConnectionPath path) => switch (path) {
  ConnectionPath.direct => huiText('Direct'),
  ConnectionPath.relay => huiText('Relay'),
};

/// Documents and images in words, such as "1,575 documents, 200 images";
/// "Not opened yet" before the first read.
String countsLine({int? documents, int? images}) {
  if (documents == null) return huiText('Not opened yet');
  final String docs = huiPlural(
    'start.documents',
    documents,
    oneEnglish: '{count} document',
    otherEnglish: '{count} documents',
  );
  if (images == null || images == 0) return docs;
  final String pictures = huiPlural(
    'start.images',
    images,
    oneEnglish: '{count} image',
    otherEnglish: '{count} images',
  );
  return '$docs, $pictures';
}

/// How the server of the open workspace stands, for the footer.
(String, WorkTone) connectionWord(
  EditorSyncStatus status, {
  ({int loaded, int total})? progress,
}) => switch (status) {
  EditorSyncStatus.connecting => (huiText('Connecting'), WorkTone.neutral),
  EditorSyncStatus.loading when progress != null => (
    huiText('Loading {done} of {total}', <String, Object?>{
      'done': progress.loaded,
      'total': progress.total,
    }),
    WorkTone.neutral,
  ),
  EditorSyncStatus.loading => (huiText('Loading'), WorkTone.neutral),
  EditorSyncStatus.publishing ||
  EditorSyncStatus.asking => (huiText('Publishing'), WorkTone.neutral),
  // What a publish left behind is a notice and a count. The connection itself
  // is fine.
  EditorSyncStatus.connected ||
  EditorSyncStatus.applied ||
  EditorSyncStatus.conflict ||
  EditorSyncStatus.rejected => (huiText('Online'), WorkTone.success),
  EditorSyncStatus.reconnecting => (huiText('Not reachable'), WorkTone.warning),
  EditorSyncStatus.offline ||
  EditorSyncStatus.elsewhere => (huiText('Not connected'), WorkTone.warning),
  EditorSyncStatus.ended => (huiText('Pairing ended'), WorkTone.problem),
  EditorSyncStatus.refused => (huiText('Refused'), WorkTone.problem),
};

/// What the Publish button shows, and why it is off.
final class PublishOffer {
  const PublishOffer._(this.label, this.reason, {this.count = 0, this.share});

  factory PublishOffer.of({
    required EditorSyncStatus status,
    required int changes,
    required int choices,
    ({int done, int total})? progress,
  }) {
    if (progress != null) {
      return PublishOffer._(
        huiText('Publishing {done} of {total}', <String, Object?>{
          'done': progress.done,
          'total': progress.total,
        }),
        null,
        share: progress.total == 0 ? 0 : progress.done / progress.total,
      );
    }
    final String publish = huiText('Publish');
    if (status == EditorSyncStatus.publishing ||
        status == EditorSyncStatus.asking) {
      return PublishOffer._(publish, huiText('Publishing'), share: 0);
    }
    if (!canPublishEditorSyncStatus(status)) {
      return PublishOffer._(publish, huiText('Not connected'), count: changes);
    }
    if (changes > 0) return PublishOffer._(publish, null, count: changes);
    return PublishOffer._(
      publish,
      choices > 0
          ? huiText('Make a choice in Changes first')
          : huiText('No changes to publish'),
    );
  }

  final String label;

  /// Null while it can be pressed or is running.
  final String? reason;
  final int count;

  /// From 0 to 1 while a publish runs.
  final double? share;

  bool get running => share != null;
  bool get ready => reason == null && share == null;

  @override
  bool operator ==(Object other) =>
      other is PublishOffer &&
      other.label == label &&
      other.reason == reason &&
      other.count == count &&
      other.share == share;

  @override
  int get hashCode => Object.hash(label, reason, count, share);
}
