/// The words of the footer and of Publish: what is kept in this browser, how
/// the server stands, and what a publish would send.
library;

import 'package:arcane_ui/workbench.dart' show WorkTone;
import 'package:gloss_editor/attention/connection_words.dart';
import 'package:gloss_editor/attention/saved_state.dart';
import 'package:gloss_editor/services/editor_sync.dart';
import 'package:test/test.dart';

SavedState saved({
  bool failed = false,
  bool readOnly = false,
  bool saving = false,
  bool notApplied = false,
  DateTime? at,
}) => SavedState.of(
  failed: failed,
  readOnly: readOnly,
  saving: saving,
  notApplied: notApplied,
  savedAt: at,
);

PublishOffer offer(
  EditorSyncStatus status, {
  int changes = 0,
  int choices = 0,
  ({int done, int total})? progress,
}) => PublishOffer.of(
  status: status,
  changes: changes,
  choices: choices,
  progress: progress,
);

void main() {
  test('should say saving, then saved with the time', () {
    expect(saved(saving: true).text, 'Saving');
    expect(saved().text, 'Saved');
    expect(saved(at: DateTime(2026, 11, 12, 9, 5)).text, 'Saved 09:05');
  });

  test('should say what is not kept before anything else', () {
    final SavedState failed = saved(failed: true, saving: true, readOnly: true);
    expect(failed.text, 'Not saved');
    expect(failed.tone, WorkTone.problem);
    expect(saved(readOnly: true, saving: true).text, 'Read only');
    expect(saved(notApplied: true).text, 'Text not applied');
  });

  test('should have a word for every state of the connection', () {
    for (final EditorSyncStatus status in EditorSyncStatus.values) {
      expect(connectionWord(status).$1, isNotEmpty, reason: status.name);
    }
    expect(connectionWord(EditorSyncStatus.reconnecting).$1, 'Not reachable');
    expect(connectionWord(EditorSyncStatus.ended).$1, 'Pairing ended');
    expect(connectionWord(EditorSyncStatus.ended).$2, WorkTone.problem);
    expect(
      connectionWord(
        EditorSyncStatus.loading,
        progress: (loaded: 40, total: 212),
      ).$1,
      'Loading 40 of 212',
    );
  });

  test('should keep the connection apart from what a publish left', () {
    expect(connectionWord(EditorSyncStatus.conflict).$1, 'Online');
    expect(connectionWord(EditorSyncStatus.rejected).$1, 'Online');
  });

  test('should offer Publish only with changes and a server', () {
    for (final EditorSyncStatus status in <EditorSyncStatus>[
      EditorSyncStatus.connected,
      EditorSyncStatus.loading,
      EditorSyncStatus.applied,
      EditorSyncStatus.rejected,
    ]) {
      expect(offer(status, changes: 2).ready, isTrue, reason: status.name);
      expect(offer(status, changes: 2).count, 2);
    }
    expect(offer(EditorSyncStatus.connected).reason, 'No changes to publish');
    expect(
      offer(EditorSyncStatus.connected, choices: 1).reason,
      'Make a choice in Changes first',
    );
    for (final EditorSyncStatus status in <EditorSyncStatus>[
      EditorSyncStatus.connecting,
      EditorSyncStatus.reconnecting,
      EditorSyncStatus.refused,
      EditorSyncStatus.ended,
      EditorSyncStatus.elsewhere,
    ]) {
      final PublishOffer off = offer(status, changes: 2);
      expect(off.ready, isFalse, reason: status.name);
      expect(off.reason, 'Not connected', reason: status.name);
    }
  });

  test('should count what the server has answered while it publishes', () {
    final PublishOffer running = offer(
      EditorSyncStatus.publishing,
      changes: 9,
      progress: (done: 3, total: 9),
    );
    expect(running.running, isTrue);
    expect(running.ready, isFalse);
    expect(running.label, 'Publishing 3 of 9');
    expect(running.share, closeTo(1 / 3, 0.001));
  });
}
