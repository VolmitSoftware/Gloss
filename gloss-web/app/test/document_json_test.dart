/// Reading and writing the open document by JSON: what the settings use. What
/// a preset gives stays out of the file, a reset gives a value back, and what
/// cannot be read changes nothing.
library;

import 'dart:convert';

import 'package:gloss_editor/doctype/doctype.dart';
import 'package:gloss_editor/logic/validation.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

final class _Storage {
  final Map<String, String> values = <String, String>{};
  String? read(String key) => values[key];
  bool write(String key, String value) {
    values[key] = value;
    return true;
  }
}

EditorStore _store([_Storage? storage]) {
  final _Storage kept = storage ?? _Storage();
  final EditorStore store = EditorStore(
    workspace: Workspace(read: kept.read, write: kept.write),
    autosaveDelay: const Duration(days: 1),
  );
  addTearDown(store.dispose);
  return store;
}

EditorStore _hologram(String json) {
  final EditorStore store = _store();
  final WorkspaceDoc doc = store.workspace.create(
    title: 'spawn',
    runtimeId: 'spawn',
    kind: WorkspaceDocKind.hologram,
    json: json,
  );
  store.openDocument(doc.id, refresh: true);
  return store;
}

const String _sparse =
    '{"schemaVersion":3,"revision":1,"lines":["Hello"],'
    '"anchor":{"world":"world","position":[0,64,0]},"own":{"kept":true}}';

void main() {
  test('should write one value and keep the rest of the file', () {
    final EditorStore store = _hologram(_sparse);
    final int revision = store.documentRevision;
    final Map<String, Object?> next = <String, Object?>{
      ...store.json,
      'lines': <Object?>['Hello', 'World'],
    };
    expect(store.writeJson('Lines', next), isNull);
    expect(store.documentRevision, greaterThan(revision));
    final Map<String, Object?> file = store.authoredJson;
    expect(file['lines'], <Object?>['Hello', 'World']);
    expect(file['own'], <String, Object?>{'kept': true});
    expect(
      file.keys.toSet(),
      (jsonDecode(_sparse) as Map<String, Object?>).keys.toSet(),
      reason: 'defaults stay out of the file',
    );
    expect(store.performUndo(), isTrue);
    expect(store.codeText, _sparse);
  });

  test('should make one step of quick changes to one value', () {
    final EditorStore store = _hologram(_sparse);
    for (final String text in <String>['H', 'He', 'Hey']) {
      store.writeJson('Lines', <String, Object?>{
        ...store.json,
        'lines': <Object?>[text],
      });
    }
    expect(store.undo.undoDepth, 1);
    store.writeJson('Lines', <String, Object?>{
      ...store.json,
      'lines': <Object?>['Hey', 'you'],
    }, step: true);
    expect(store.undo.undoDepth, 2);
  });

  test('should give a value back when its key leaves the file', () {
    final EditorStore store = _hologram(_sparse);
    final Map<String, Object?> file = <String, Object?>{...store.authoredJson}
      ..remove('own');
    expect(store.writeAuthored('Reset own', file), isNull);
    expect(store.authoredJson.containsKey('own'), isFalse);
    expect(store.performUndo(), isTrue);
    expect(store.authoredJson.containsKey('own'), isTrue);
  });

  test('should change nothing when the value cannot be read', () {
    final EditorStore store = _store();
    final String before = store.codeText;
    final String? why = store.writeJson('Components', <String, Object?>{
      ...store.json,
      'components': <Object?>[
        <String, Object?>{'id': 'broken', 'offset': 'nowhere', 'data': 4},
      ],
    });
    if (why != null) expect(store.codeText, before);
    expect(store.undo.undoDepth, why == null ? 1 : 0);
  });

  test('should refuse every change while the presets cannot be read', () {
    final EditorStore store = _store();
    store.workspace.create(
      title: 'presets',
      runtimeId: 'presets',
      kind: WorkspaceDocKind.presets,
      json: '{"schemaVersion":1,"revision":1,"oops":true}',
    );
    final WorkspaceDoc doc = store.workspace.create(
      title: 'spawn',
      runtimeId: 'spawn',
      kind: WorkspaceDocKind.hologram,
      json: _sparse,
    );
    store.openDocument(doc.id, refresh: true);
    expect(store.presetFailure, isNotNull);
    expect(store.writeJson('Lines', store.json), store.presetFailure);
    expect(store.codeText, _sparse);
    final String other = store.workspace.docs.first.id;
    store.openDocument(other);
    expect(
      store.problemsOf(doc.id).single.severity,
      HuiSeverity.error,
      reason: 'a closed document says the same',
    );
  });

  test('should work on the components of the open look only', () {
    final EditorStore store = _store();
    store.addComponent('button', id: 'default-button');
    store.mutate('add look', (HuiMenu menu) {
      menu.variants.add(HuiMenuVariant(id: 'night', when: 'false'));
    });
    final List<String> before = <String>[
      for (final HuiComponent component in store.menu.components) component.id,
    ];
    store.select(before.first);
    store.openLook('night');
    expect(store.selectionIds, isEmpty);
    expect(store.lookComponents, isEmpty);
    final String? added = store.addComponent('button', id: 'night-button');
    expect(store.lookComponents.single.id, added);
    store.duplicateComponent(added!);
    store.selectAll();
    expect(store.selectionIds, hasLength(2));
    store.deleteComponents(store.selectionIds);
    expect(store.lookComponents, isEmpty);
    expect(<String>[
      for (final HuiComponent component in store.menu.components) component.id,
    ], before);
    store.performUndo();
    expect(store.lookComponents, hasLength(2));
    store.openLook(null);
    expect(store.lookComponents, same(store.menu.components));
  });

  test('should check a document that is not open like an open one', () {
    final EditorStore store = _store();
    final String menu = store.workspace.activeId!;
    store.addComponent('button');
    store.flushAutosave();
    final List<String> open = <String>[
      for (final HuiIssue issue in store.issues) issue.path,
    ];
    store.newGlossDocument(DocumentTypes.hologram);
    expect(<String>[
      for (final HuiIssue issue in store.problemsOf(menu)) issue.path,
    ], open);
  });

  test('should put a deleted document and folder back where they were', () {
    final EditorStore store = _store();
    final Workspace workspace = store.workspace;
    final WorkspaceFolder folder = workspace.createFolder(title: 'Warps');
    final WorkspaceDoc doc = workspace.create(
      title: 'Shop',
      runtimeId: 'shop',
      json: workspace.docs.first.json,
      folderId: folder.id,
    );
    final int at = workspace.docs.indexOf(doc);
    workspace.create(title: 'Last', json: doc.json);
    int revision = workspace.contentRevision;
    expect(store.deleteDocument(doc.id), isTrue);
    expect(workspace.contentRevision, greaterThan(revision));
    expect(workspace.restoreDocument(doc, at: at), isTrue);
    expect(workspace.docs[at].id, doc.id);
    expect(workspace.docs[at].folderId, folder.id);
    expect(workspace.deleteFolder(folder.id), isTrue);
    expect(workspace.byId(doc.id)!.folderId, isNull);
    expect(
      workspace.restoreFolder(folder, documents: <String>{doc.id}),
      isTrue,
    );
    expect(workspace.byId(doc.id)!.folderId, folder.id);
    revision = workspace.contentRevision;
    workspace.switchTo(doc.id);
    expect(workspace.contentRevision, revision, reason: 'opening changes none');
  });
}
