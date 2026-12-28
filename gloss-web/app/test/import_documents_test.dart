/// Every import keeps its data and says what it added: Import JSON with no
/// document open adds one instead of replacing nothing.
library;

import 'dart:io';

import 'package:gloss_editor/doctype/doctype.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

String _fixture(String name) =>
    File('test/demo/fixtures/$name.json').readAsStringSync();

void main() {
  late EditorStore store;
  late List<String> messages;

  EditorStore open({bool seed = false}) {
    final EditorStore made = EditorStore(
      workspace: Workspace(autoLoad: false),
      seedDocument: seed,
    );
    messages = <String>[];
    made.onInfo = messages.add;
    addTearDown(made.dispose);
    return made;
  }

  test('Import JSON with no document open adds a new document', () {
    store = open();
    store.newGlossDocument(DocumentTypes.names);
    final String names = store.workspace.activeId!;
    store.flushAutosave();
    store.closeDocument();
    expect(store.hasActiveDocument, isFalse);

    store.importJsonAsNewDocument('strings.json', _fixture('strings'));
    store.flushAutosave();

    expect(store.workspace.docs, hasLength(2));
    expect(store.workspace.byId(names)!.kind, DocumentTypes.names.kind);
    final WorkspaceDoc strings = store.workspace.docs.firstWhere(
      (WorkspaceDoc doc) => doc.id != names,
    );
    expect(strings.kind, DocumentTypes.strings.kind);
    expect(strings.json, contains('"entries"'));
    expect(messages, hasLength(1));
  });

  test('a refused import says nothing', () {
    store = open(seed: true);
    store.importJsonAsNewDocument('broken.json', '{"schemaVersion": ');
    expect(messages, isEmpty);
  });

  test('a dropped file is a new document and says so', () {
    store = open(seed: true);
    final int before = store.workspace.docs.length;

    expect(
      store.importJsonAsNewDocument('names.json', _fixture('names')),
      isTrue,
    );
    expect(store.workspace.active!.kind, DocumentTypes.names.kind);
    expect(
      store.importJsonAsNewDocument('menu.json', _fixture('menu')),
      isTrue,
    );
    expect(store.workspace.active!.kind, DocumentTypes.menu.kind);

    expect(store.workspace.docs, hasLength(before + 2));
    expect(messages, <Matcher>[
      equals('Imported names as a new Names'),
      startsWith('Imported '),
    ]);
  });
}
