part of '../editor_sync_controller.dart';

/// What the dialog and the footer say about the connection.
extension EditorSyncStatusWords on EditorSyncController {
  /// "Pairing ends in n days unless used." within [expiryWarning] of the
  /// end; else null.
  String? get expiryLine {
    final int? days = daysLeft;
    if (days == null) return null;
    return huiPlural(
      'sync.pairing_ends',
      days,
      oneEnglish: 'Pairing ends in {count} day unless used.',
      otherEnglish: 'Pairing ends in {count} days unless used.',
    );
  }

  EditorSyncStatus get status {
    if (!_owned) return EditorSyncStatus.elsewhere;
    final ConnectionStatus connection = connectionStatus;
    switch (connection.phase) {
      case ConnectionPhase.needsPairing:
        return EditorSyncStatus.ended;
      case ConnectionPhase.refused:
        return EditorSyncStatus.refused;
      case ConnectionPhase.offline:
        return _started && _everOnline
            ? EditorSyncStatus.offline
            : EditorSyncStatus.connecting;
      case ConnectionPhase.connecting:
        // The first try after a loss comes within a second; the bar keeps
        // its word meanwhile, so a short break goes unnoticed.
        if (_failingOver) break;
        return _everOnline
            ? EditorSyncStatus.reconnecting
            : EditorSyncStatus.connecting;
      case ConnectionPhase.reconnecting:
        if (_failingOver) break;
        return EditorSyncStatus.reconnecting;
      case ConnectionPhase.online:
        break;
    }
    if (_question != null) return EditorSyncStatus.asking;
    if (_publishing) return EditorSyncStatus.publishing;
    // Reading the list again after a reconnect happens behind the documents
    // already listed; only the first read and the fill say Loading.
    if (!_catalogLoaded ||
        (_readingCatalog && !_listedOnce) ||
        _progress != null) {
      return EditorSyncStatus.loading;
    }
    if (_outcome == 'rejected') return EditorSyncStatus.rejected;
    if (choiceCount > 0 || _outcome == 'conflict') {
      return EditorSyncStatus.conflict;
    }
    if (_outcome == 'applied') return EditorSyncStatus.applied;
    return EditorSyncStatus.connected;
  }

  /// One plain sentence on [status].
  String get statusDetail {
    final EditorSyncStatus current = status;
    switch (current) {
      case EditorSyncStatus.connecting:
        return huiText('Connecting to {server}', <String, Object?>{
          'server': serverName,
        });
      case EditorSyncStatus.loading:
        final ({int loaded, int total})? progress = _progress;
        if (progress == null) return huiText('Reading the server\'s list');
        return huiPlural(
          'sync.loading_documents',
          progress.total,
          oneEnglish: 'Loading {loaded} of {count} document',
          otherEnglish: 'Loading {loaded} of {count} documents',
          arguments: <String, Object?>{'loaded': progress.loaded},
        );
      case EditorSyncStatus.reconnecting:
        return connectionStatus.problem?.text ??
            huiText('Changes are kept. Reconnecting.');
      case EditorSyncStatus.offline:
        return huiText('Changes are kept. Reconnect to publish them.');
      case EditorSyncStatus.ended:
        return connectionStatus.problem?.text ?? huiText('Pairing ended.');
      case EditorSyncStatus.refused:
        return connectionStatus.problem?.text ??
            transportCopy('wrong-server').text;
      case EditorSyncStatus.elsewhere:
        return huiText('Take over to edit here.');
      case EditorSyncStatus.asking:
        return _question?.call() ?? '';
      case EditorSyncStatus.publishing:
        return huiPlural(
          'sync.publishing_changes',
          pendingChangeCount,
          oneEnglish: 'Sending {count} change',
          otherEnglish: 'Sending {count} changes',
        );
      case EditorSyncStatus.rejected:
      case EditorSyncStatus.applied:
        final String? said = _outcomeMessage;
        if (said != null && said.trim().isNotEmpty) return said.trim();
        return current == EditorSyncStatus.applied
            ? huiText('Published to the server.')
            : huiText('The server refused the publish.');
      case EditorSyncStatus.conflict:
        final String? refused = _outcomeMessage;
        if (choiceCount == 0 && refused != null && refused.trim().isNotEmpty) {
          return refused.trim();
        }
        // The status already says "Needs a choice"; the detail counts.
        return huiPlural(
          'start.documents',
          choiceCount,
          oneEnglish: '{count} document',
          otherEnglish: '{count} documents',
        );
      case EditorSyncStatus.connected:
        final String? problem = _problem?.call();
        if (problem != null) return problem;
        final int changes = pendingChangeCount;
        final String line = changes == 0
            ? huiText('No changes to publish')
            : huiPlural(
                'sync.changes_to_publish',
                changes,
                oneEnglish: '{count} change to publish',
                otherEnglish: '{count} changes to publish',
              );
        final String? expiry = expiryLine;
        return expiry == null ? line : '$line. $expiry';
    }
  }
}
