/// Unsaved code text, parked per document.
///
/// The rule the pane depends on: nothing the user typed is ever dropped by
/// anything but the user.
library;

import 'package:gloss_editor/code/code_drafts.dart';
import 'package:gloss_editor/services/server/server_profiles.dart';
import 'package:gloss_editor/services/server/storage_area.dart';
import 'package:gloss_editor/services/storage_service.dart';
import 'package:test/test.dart';

void main() {
  test('parks and returns text under a document id', () {
    final CodeDrafts drafts = CodeDrafts();
    drafts.park('doc-a', '{"a": 1}');
    expect(drafts.peek('doc-a'), '{"a": 1}');
    expect(drafts.has('doc-a'), isTrue);
  });

  test('keeps one draft per document', () {
    final CodeDrafts drafts = CodeDrafts();
    drafts.park('doc-a', 'a');
    drafts.park('doc-b', 'b');
    expect(drafts.peek('doc-a'), 'a');
    expect(drafts.peek('doc-b'), 'b');
    expect(drafts.length, 2);
  });

  test('texts outlive the page for the documents that are still there', () {
    final KeyValueStore store = StorageAreaKeyValueStore(MemoryStorage());
    final DraftPlace place = (store: store, key: 'drafts');
    CodeDrafts(place)
      ..park('doc-a', 'a', base: 'before')
      ..park('doc-b', 'b')
      ..dispose();
    final CodeDrafts later = CodeDrafts(place, (String id) => id == 'doc-a');
    expect(later.length, 1);
    expect(later.peek('doc-a'), 'a');
    expect(later.isStale('doc-a', 'after'), isTrue);
    later
      ..drop('doc-a')
      ..dispose();
    expect(store.read('drafts'), isNull);
  });

  test('what cannot be read there counts as nothing', () {
    for (final String text in <String>['{', '[]', '{"doc-a": 1}']) {
      final KeyValueStore store = StorageAreaKeyValueStore(MemoryStorage())
        ..write('drafts', text);
      expect(CodeDrafts((store: store, key: 'drafts')).length, 0);
    }
  });

  test('the newest park wins', () {
    final CodeDrafts drafts = CodeDrafts();
    drafts.park('doc-a', 'first');
    drafts.park('doc-a', 'second');
    expect(drafts.peek('doc-a'), 'second');
    expect(drafts.length, 1);
  });

  test('a dropped draft is gone', () {
    final CodeDrafts drafts = CodeDrafts();
    drafts.park('doc-a', 'a');
    drafts.drop('doc-a');
    expect(drafts.peek('doc-a'), isNull);
    expect(drafts.has('doc-a'), isFalse);
  });

  test('a document that is not there reads as nothing', () {
    final CodeDrafts drafts = CodeDrafts();
    expect(drafts.peek('nope'), isNull);
    expect(drafts.has('nope'), isFalse);
    drafts.drop('nope');
    expect(drafts.length, 0);
  });

  test('a pane with no active document parks nothing', () {
    final CodeDrafts drafts = CodeDrafts();
    drafts.park('', 'orphan');
    expect(drafts.length, 0);
    expect(drafts.peek(''), isNull);
  });

  test('a draft stays based on the document it was started from', () {
    final CodeDrafts drafts = CodeDrafts();
    drafts.park('doc-a', 'one', base: 'old');
    drafts.park('doc-a', 'two', base: 'new');
    expect(drafts.isStale('doc-a', 'old'), isFalse);
    expect(drafts.isStale('doc-a', 'new'), isTrue);
    drafts.rebase('doc-a', 'new');
    expect(drafts.isStale('doc-a', 'new'), isFalse);
    expect(drafts.peek('doc-a'), 'two');
  });

  test('tells once per change', () {
    final CodeDrafts drafts = CodeDrafts();
    int told = 0;
    drafts.addListener(() => told++);
    drafts.park('doc-a', 'one');
    drafts.park('doc-a', 'one');
    drafts.drop('doc-a');
    drafts.drop('doc-a');
    expect(told, 2);
  });

  test('an empty draft is still a draft', () {
    // Emptying the buffer is an edit like any other, and losing it on a view
    // switch would be exactly the surprise this store exists to prevent.
    final CodeDrafts drafts = CodeDrafts();
    drafts.park('doc-a', '');
    expect(drafts.has('doc-a'), isTrue);
    expect(drafts.peek('doc-a'), isEmpty);
  });
}
