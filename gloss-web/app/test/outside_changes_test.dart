import 'dart:convert';
import 'dart:io';

import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

/// Several documents changed at once from outside of their own page, and the
/// undo steps that this leaves.
void main() {
  late Map<String, String> values;
  late Workspace workspace;
  late EditorStore store;

  setUp(() {
    values = <String, String>{};
    workspace = Workspace(
      read: (String key) => values[key],
      write: (String key, String value) {
        values[key] = value;
        return true;
      },
      autoLoad: false,
    );
    store = EditorStore(workspace: workspace, seedDocument: false);
    addTearDown(store.dispose);
  });

  WorkspaceDoc add(String id, WorkspaceDocKind kind, Object json) => workspace
      .create(title: id, runtimeId: id, json: jsonEncode(json), kind: kind);

  WorkspaceDoc hologram(String id, String line) => add(
    id,
    WorkspaceDocKind.hologram,
    <String, Object?>{
      ...jsonDecode(File('test/demo/fixtures/hologram.json').readAsStringSync())
          as Map<String, Object?>,
      'lines': <Object?>[line],
    },
  );

  WorkspaceDoc withText(
    WorkspaceDoc document,
    String from,
    String to, {
    String? runtimeId,
  }) => copyOfDocument(document)
    ..json = document.json.replaceAll(from, to)
    ..runtimeId = runtimeId ?? document.runtimeId;

  String textOf(WorkspaceDoc document) => workspace.byId(document.id)!.json;

  test('should be one step of the open document', () {
    final WorkspaceDoc sign = hologram('sign', 'Hello');
    store.openDocument(sign.id, refresh: true);
    expect(
      store.putDocuments(<String, WorkspaceDoc?>{
        sign.id: withText(sign, 'Hello', 'Welcome'),
      }),
      isNull,
    );
    expect(store.exportJson(), contains('Welcome'));
    expect(store.undoLabel, 'change by a program');
    store.performUndo();
    expect(store.exportJson(), contains('Hello'));
    expect(store.canUndo, isFalse);
  });

  test('should keep the step of another document until it is opened', () {
    final WorkspaceDoc sign = hologram('sign', 'Hello');
    final WorkspaceDoc open = hologram('open', 'Open');
    store.openDocument(open.id, refresh: true);
    store.putDocuments(<String, WorkspaceDoc?>{
      sign.id: withText(sign, 'Hello', 'Welcome'),
    });
    expect(workspace.activeId, open.id);
    expect(store.canUndo, isFalse);
    expect(textOf(sign), contains('Welcome'));

    store.openDocument(sign.id);
    expect(store.canUndo, isTrue);
    store.performUndo();
    expect(store.exportJson(), contains('Hello'));
    store.performRedo();
    expect(store.exportJson(), contains('Welcome'));
  });

  test('should drop the step when the document has another text by then', () {
    final WorkspaceDoc sign = hologram('sign', 'Hello');
    final WorkspaceDoc open = hologram('open', 'Open');
    store.openDocument(open.id, refresh: true);
    store.putDocuments(<String, WorkspaceDoc?>{
      sign.id: withText(sign, 'Hello', 'Welcome'),
    });
    workspace.updateDocuments(<WorkspaceDocumentUpdate>[
      WorkspaceDocumentUpdate(
        documentId: sign.id,
        json: textOf(sign).replaceAll('Welcome', 'From the server'),
      ),
    ]);
    store.openDocument(sign.id);
    expect(store.canUndo, isFalse);
  });

  test('should go back over its own step', () {
    final WorkspaceDoc sign = hologram('sign', 'Hello');
    final WorkspaceDoc open = hologram('open', 'Open');
    store.openDocument(open.id, refresh: true);
    final Map<String, WorkspaceDoc?> before = <String, WorkspaceDoc?>{
      sign.id: copyOfDocument(sign),
      open.id: copyOfDocument(open),
    };
    store.putDocuments(<String, WorkspaceDoc?>{
      sign.id: withText(sign, 'Hello', 'Welcome'),
      open.id: withText(open, 'Open', 'Closed'),
    });
    expect(store.exportJson(), contains('Closed'));
    store.putDocuments(before, returns: true);
    expect(store.exportJson(), contains('Open'));
    expect(store.canUndo, isFalse);
    expect(store.canRedo, isTrue);
    store.openDocument(sign.id);
    expect(store.exportJson(), contains('Hello'));
    expect(store.canUndo, isFalse);
    expect(store.canRedo, isTrue);
  });

  test('should add and remove documents without opening them', () {
    final WorkspaceDoc sign = hologram('sign', 'Hello');
    final WorkspaceDoc open = hologram('open', 'Open');
    store.openDocument(open.id, refresh: true);
    store.putDocuments(<String, WorkspaceDoc?>{sign.id: null});
    expect(workspace.byId(sign.id), isNull);
    store.putDocuments(
      <String, WorkspaceDoc?>{sign.id: copyOfDocument(sign)},
      places: <String, int>{sign.id: 0},
    );
    expect(workspace.docs.first.id, sign.id);
    expect(workspace.activeId, open.id);
  });

  test('should show another document when the open one goes', () {
    final WorkspaceDoc sign = hologram('sign', 'Hello');
    final WorkspaceDoc open = hologram('open', 'Open');
    store.openDocument(open.id, refresh: true);
    store.putDocuments(<String, WorkspaceDoc?>{open.id: null});
    expect(workspace.activeId, sign.id);
    expect(store.exportJson(), contains('Hello'));
    store.putDocuments(<String, WorkspaceDoc?>{sign.id: null});
    expect(store.hasActiveDocument, isFalse);
  });

  test('should give the open document its new id', () {
    final WorkspaceDoc open = hologram('open', 'Open');
    store.openDocument(open.id, refresh: true);
    store.putDocuments(<String, WorkspaceDoc?>{
      open.id: withText(open, 'Open', 'Open', runtimeId: 'halls/open')
        ..title = 'Hall',
    });
    expect(store.menuId, 'halls/open');
    expect(workspace.active!.runtimeId, 'halls/open');
    expect(workspace.active!.title, 'Hall');
  });

  test('should read the open document again with other presets', () {
    final WorkspaceDoc presets = add(
      'presets',
      WorkspaceDocKind.presets,
      <String, Object?>{
        'schemaVersion': 1,
        'revision': 1,
        'presets': <String, Object?>{
          'boards': <String, Object?>{
            'event': <String, Object?>{
              'values': <String, Object?>{
                'presentation': <String, Object?>{'title': 'Summer'},
              },
            },
          },
        },
      },
    );
    final WorkspaceDoc board = add(
      'board',
      WorkspaceDocKind.scoreboard,
      <String, Object?>{
        'schemaVersion': 2,
        'revision': 7,
        'preset': 'event',
        'select': <String, Object?>{'priority': 0, 'when': 'true'},
        'variants': <Object?>[],
        'presentation': <String, Object?>{
          'lines': <Object?>['Hello'],
          'hideNumbers': true,
        },
      },
    );
    Object? title() =>
        (store.json['presentation']! as Map<String, Object?>)['title'];
    store.openDocument(board.id, refresh: true);
    store.putDocuments(<String, WorkspaceDoc?>{
      board.id: withText(board, 'Hello', 'Welcome'),
    });
    expect(title(), 'Summer');
    store.putDocuments(<String, WorkspaceDoc?>{
      presets.id: withText(presets, 'Summer', 'Winter'),
    });
    expect(title(), 'Winter');
    expect(store.canUndo, isTrue);
  });

  test('should change nothing when the open document cannot be changed', () {
    final WorkspaceDoc sign = hologram('sign', 'Hello');
    final WorkspaceDoc open = hologram('open', 'Open');
    store.openDocument(open.id, refresh: true);
    final String? reason = store.putDocuments(<String, WorkspaceDoc?>{
      sign.id: withText(sign, 'Hello', 'Welcome'),
      open.id: copyOfDocument(open)..json = '[]',
    });
    expect(reason, isNotNull);
    expect(textOf(sign), contains('Hello'));
  });

  test('should say why a text is no document of its kind', () {
    final WorkspaceDoc sign = hologram('sign', 'Hello');
    final WorkspaceDoc open = hologram('open', 'Open');
    store.openDocument(open.id, refresh: true);
    expect(store.refusalIn(sign, sign.json), isNull);
    expect(store.refusalIn(sign, '{"components": []}'), isNotNull);
    expect(store.refusalIn(sign, '{'), isNotNull);
  });
}
