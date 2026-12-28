/// [EditorStore] doc-kind plumbing: holding either a [HuiMenu] or a
/// [HuiPreviewDoc] for the active document, mode-aware import/export, and the
/// guarantee that every existing menu-editing path keeps working untouched
/// once a container-preview document has been in play during the same
/// session.
library;

import 'package:gloss_editor/config/defaults.dart';
import 'package:gloss_editor/doctype/doctype.dart';
import 'package:gloss_editor/logic/preview_sim_controls.dart'
    show PreviewSimController;
import 'package:gloss_editor/logic/validation.dart' show HuiIssue, HuiSeverity;
import 'package:gloss_editor/model/model.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

class _FakeStorage {
  final Map<String, String> values = <String, String>{};

  String? read(String key) => values[key];

  bool write(String key, String value) {
    values[key] = value;
    return true;
  }
}

EditorStore _store(_FakeStorage storage) => EditorStore(
  workspace: Workspace(read: storage.read, write: storage.write),
  autosaveDelay: Duration.zero,
);

const String _previewJson = '''
{
  "elements": [
    { "type": "cell", "x": 0, "y": 0, "size": 8, "color": "#FF00FF00" }
  ]
}
''';

void main() {
  group('a fresh store', () {
    test('boots in menu mode', () {
      final EditorStore store = _store(_FakeStorage());
      expect(store.docKind, WorkspaceDocKind.menu);
      expect(store.isPreviewDoc, isFalse);
      expect(store.previewDoc, isNull);
    });

    test(
      'duplicateDocument preserves source and creates a unique root copy',
      () {
        final EditorStore store = _store(_FakeStorage());
        final WorkspaceDoc source = store.workspace.active!;
        final String sourceJson = source.json;
        final WorkspaceDoc? copy = store.duplicateDocument(source.id);
        expect(copy, isNotNull);
        expect(copy!.id, isNot(source.id));
        expect(copy.runtimeId, '${source.runtimeId}-02');
        expect(copy.json, sourceJson);
        expect(copy.folderId, isNull);
        expect(store.workspace.activeId, copy.id);
        expect(store.docKind, source.kind);
      },
    );
  });

  group('the kind of an import', () {
    test('a menu document keeps the store in menu mode', () {
      final EditorStore store = _store(_FakeStorage());
      store.importJsonAsNewDocument(
        'shop.json',
        encodeHuiMenu(createDefaultMenu()),
      );
      expect(store.docKind, WorkspaceDocKind.menu);
      expect(store.previewDoc, isNull);
    });

    test(
      'a document with elements and no components switches to preview mode',
      () {
        final EditorStore store = _store(_FakeStorage());
        store.importJsonAsNewDocument('furnace.json', _previewJson);
        expect(store.docKind, WorkspaceDocKind.containerPreview);
        expect(store.previewDoc, isNotNull);
        expect(store.previewDoc!.elements, hasLength(1));
      },
    );

    test('malformed JSON is refused and the active document is untouched', () {
      final EditorStore store = _store(_FakeStorage());
      final String before = store.exportJson();
      String? reported;
      store.onError = (String message) => reported = message;
      store.importJsonAsNewDocument('broken.json', '{not json');
      expect(store.exportJson(), before);
      expect(store.docKind, WorkspaceDocKind.menu);
      expect(reported, isNotNull);
    });

    test(
      're-importing a menu after a preview import switches back cleanly',
      () {
        final EditorStore store = _store(_FakeStorage());
        store.importJsonAsNewDocument('furnace.json', _previewJson);
        expect(store.docKind, WorkspaceDocKind.containerPreview);

        store.importJsonAsNewDocument(
          'shop.json',
          encodeHuiMenu(createDefaultMenu()),
        );
        expect(store.docKind, WorkspaceDocKind.menu);
        expect(store.previewDoc, isNull);
        expect(store.components, isNotEmpty);
      },
    );

    test('switching kind via import clears undo/redo', () {
      final EditorStore store = _store(_FakeStorage());
      store.addComponent('decoration');
      expect(store.canUndo, isTrue);

      store.importJsonAsNewDocument('furnace.json', _previewJson);
      expect(store.canUndo, isFalse);
      expect(store.canRedo, isFalse);
    });
  });

  group('importJsonAsNewDocument', () {
    test('keeps the active menu and opens a separate imported menu', () {
      final EditorStore store = _store(_FakeStorage());
      final WorkspaceDoc original = store.workspace.active!;
      final int before = store.workspace.docs.length;

      expect(
        store.importJsonAsNewDocument(
          'shop.json',
          encodeHuiMenu(createDefaultMenu()),
        ),
        isTrue,
      );

      expect(store.workspace.docs, hasLength(before + 1));
      expect(store.workspace.byId(original.id), same(original));
      expect(store.workspace.active!.id, isNot(original.id));
      expect(store.workspace.active!.runtimeId, 'shop');
      expect(store.workspace.active!.kind, WorkspaceDocKind.menu);
    });

    test('deduplicates repeated imported runtime ids', () {
      final EditorStore store = _store(_FakeStorage());
      final String source = encodeHuiMenu(createDefaultMenu());

      expect(store.importJsonAsNewDocument('shop.json', source), isTrue);
      expect(store.importJsonAsNewDocument('shop.json', source), isTrue);

      expect(store.workspace.active!.runtimeId, 'shop-02');
      expect(store.workspace.runtimeIdConflicts, isEmpty);
    });

    test('deduplication is case-insensitive and continues padded suffixes', () {
      final EditorStore store = _store(_FakeStorage());
      final String source = encodeHuiMenu(createDefaultMenu());

      expect(store.importJsonAsNewDocument('Shop.json', source), isTrue);
      expect(store.importJsonAsNewDocument('shop.json', source), isTrue);
      expect(store.importJsonAsNewDocument('shop-02.json', source), isTrue);

      expect(store.workspace.active!.runtimeId, 'shop-03');
      expect(store.workspace.runtimeIdConflicts, isEmpty);
    });

    test('opens a preview import without replacing the menu document', () {
      final EditorStore store = _store(_FakeStorage());
      final WorkspaceDoc original = store.workspace.active!;

      expect(
        store.importJsonAsNewDocument('furnace.json', _previewJson),
        isTrue,
      );

      expect(store.workspace.byId(original.id), same(original));
      expect(store.workspace.active!.runtimeId, 'furnace');
      expect(store.workspace.active!.kind, WorkspaceDocKind.containerPreview);
      expect(store.previewDoc!.elements, hasLength(1));
    });

    test('rejects malformed JSON without creating a document', () {
      final EditorStore store = _store(_FakeStorage());
      final int before = store.workspace.docs.length;

      expect(
        store.importJsonAsNewDocument('broken.json', '{not json'),
        isFalse,
      );

      expect(store.workspace.docs, hasLength(before));
    });
  });

  group('exportJson mode-awareness', () {
    test('exports HuiMenu JSON while in menu mode', () {
      final EditorStore store = _store(_FakeStorage());
      final HuiMenu roundTripped = decodeHuiMenu(store.exportJson());
      expect(roundTripped.components.length, store.components.length);
    });

    test('exports HuiPreviewDoc JSON once in preview mode', () {
      final EditorStore store = _store(_FakeStorage());
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      final HuiPreviewDoc roundTripped = decodeHuiPreviewDoc(
        store.exportJson(),
      );
      expect(roundTripped.elements.length, 1);
    });
  });

  group('menu-editing API while a preview document is active', () {
    test(
      'mutate is a documented no-op instead of corrupting the stale menu',
      () {
        final EditorStore store = _store(_FakeStorage());
        store.importJsonAsNewDocument('furnace.json', _previewJson);
        final int before = store.components.length;
        store.mutate('add', (HuiMenu menu) {
          menu.components.add(
            HuiComponent('x', Vec3.zero(), HuiDecorationData(HuiTextIcon('x'))),
          );
        });
        expect(store.components.length, before);
        expect(store.docKind, WorkspaceDocKind.containerPreview);
      },
    );

    test(
      'applyCode refuses menu JSON rather than emptying the preview doc',
      () {
        final EditorStore store = _store(_FakeStorage());
        store.importJsonAsNewDocument('furnace.json', _previewJson);
        final bool applied = store.applyCode(
          encodeHuiMenu(createDefaultMenu()),
        );
        expect(applied, isFalse);
        expect(store.codeError, isNotNull);
        expect(store.docKind, WorkspaceDocKind.containerPreview);
        expect(store.previewDoc!.elements, hasLength(1));
      },
    );

    test(
      'validation reflects the preview document, not stale menu results',
      () {
        final EditorStore store = _store(_FakeStorage());
        store.importJsonAsNewDocument('furnace.json', _previewJson);
        // `_previewJson` has no `match`, which earns the "will never be
        // selected" info nudge (E7's document validator) but no error/warning.
        expect(store.hasErrors, isFalse);
        expect(
          store.issues.every(
            (HuiIssue issue) => issue.severity == HuiSeverity.info,
          ),
          isTrue,
        );
      },
    );
  });

  group('newPreviewDocument / createDocumentFromPreview', () {
    test(
      'newPreviewDocument starts a fresh workspace entry in preview mode',
      () {
        final EditorStore store = _store(_FakeStorage());
        final int docsBefore = store.workspace.docs.length;
        store.newPreviewDocument(name: 'my-card');
        expect(store.docKind, WorkspaceDocKind.containerPreview);
        expect(store.workspace.docs.length, docsBefore + 1);
        expect(store.workspace.active?.kind, WorkspaceDocKind.containerPreview);
      },
    );

    test('createDocumentFromPreview applies a template as a new document', () {
      final EditorStore store = _store(_FakeStorage());
      final HuiPreviewDoc template = HuiPreviewDoc(
        elements: <HuiPreviewElement>[HuiPreviewElement('label', text: "'hi'")],
      );
      store.createDocumentFromPreview('greeting', template);
      expect(store.previewDoc?.elements.length, 1);
      expect(store.menuId, 'greeting');
    });

    test('repeated menu and preview creation increments their runtime ids', () {
      final EditorStore store = _store(_FakeStorage());
      expect(store.newDocument(name: 'new-id'), isTrue);
      expect(store.newDocument(name: 'new-id'), isTrue);
      expect(store.workspace.active?.runtimeId, 'new-id-02');

      store.newPreviewDocument(name: 'new-id');
      store.newPreviewDocument(name: 'new-id');
      expect(store.workspace.active?.runtimeId, 'new-id-02');
      expect(store.workspace.runtimeIdConflicts, isEmpty);
    });
  });

  group('mutatePreview', () {
    test('writes the document and can be undone', () {
      final EditorStore store = _store(_FakeStorage());
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      store.mutatePreview('move cell', (HuiPreviewDoc doc) {
        doc.elements.first.x = 12;
      });
      expect(store.previewDoc!.elements.first.x, 12);
      expect(store.canUndo, isTrue);
      expect(store.undoLabel, 'move cell');

      expect(store.performUndo(), isTrue);
      expect(store.previewDoc!.elements.first.x, 0);
      expect(store.performRedo(), isTrue);
      expect(store.previewDoc!.elements.first.x, 12);
    });

    test('a write that changes nothing records no step', () {
      final EditorStore store = _store(_FakeStorage());
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      store.mutatePreview('touch', (HuiPreviewDoc doc) {});
      expect(store.canUndo, isFalse);
    });

    test('is a no-op while a menu is the active document', () {
      final EditorStore store = _store(_FakeStorage());
      store.mutatePreview('add', (HuiPreviewDoc doc) {
        doc.elements.add(HuiPreviewElement('cell'));
      });
      expect(store.previewDoc, isNull);
      expect(store.canUndo, isFalse);
    });

    test('a whole drag collapses into one undo step', () {
      final EditorStore store = _store(_FakeStorage());
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      store.beginDrag();
      for (int x = 1; x <= 5; x++) {
        store.editPreviewElement(0, 'move element', (HuiPreviewElement e) {
          e.x = x;
        });
      }
      store.endDrag();
      expect(store.previewDoc!.elements.first.x, 5);
      expect(store.performUndo(), isTrue);
      expect(store.previewDoc!.elements.first.x, 0);
    });

    test('editPreviewElement ignores an index the document does not have', () {
      final EditorStore store = _store(_FakeStorage());
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      store.editPreviewElement(7, 'move', (HuiPreviewElement e) => e.x = 3);
      expect(store.canUndo, isFalse);
    });

    test('the workspace autosaves the mutated document', () {
      final _FakeStorage storage = _FakeStorage();
      final EditorStore first = _store(storage);
      first.importJsonAsNewDocument('furnace.json', _previewJson);
      first.mutatePreview('move cell', (HuiPreviewDoc doc) {
        doc.elements.first.y = -8;
      });
      first.flushAutosave();

      final EditorStore second = _store(storage);
      expect(second.previewDoc!.elements.first.y, -8);
    });
  });

  group('previewRevision', () {
    test('moves for an in-place edit, an undo and a code commit', () {
      final EditorStore store = _store(_FakeStorage());
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      final int imported = store.previewRevision;

      store.mutatePreview(
        'move',
        (HuiPreviewDoc doc) => doc.elements.first.x = 5,
      );
      final int edited = store.previewRevision;
      expect(edited, greaterThan(imported));

      store.performUndo();
      expect(store.previewRevision, greaterThan(edited));
    });

    test('does not move for a write that changed nothing', () {
      final EditorStore store = _store(_FakeStorage());
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      final int before = store.previewRevision;
      store.mutatePreview('touch', (HuiPreviewDoc doc) {});
      expect(store.previewRevision, before);
    });

    test('moves when the active document is swapped', () {
      final EditorStore store = _store(_FakeStorage());
      final int before = store.previewRevision;
      store.newPreviewDocument(name: 'card-a');
      expect(store.previewRevision, greaterThan(before));
    });

    test('never repeats a value across a document switch', () {
      final EditorStore store = _store(_FakeStorage());
      final Set<int> seen = <int>{store.previewRevision};
      store.newPreviewDocument(name: 'card-a');
      seen.add(store.previewRevision);
      store.newDocument(name: 'menu-a');
      seen.add(store.previewRevision);
      store.newPreviewDocument(name: 'card-b');
      seen.add(store.previewRevision);
      expect(seen, hasLength(4));
    });
  });

  group('preview element selection', () {
    test('selects by index and reports the element', () {
      final EditorStore store = _store(_FakeStorage());
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      store.selectPreviewElement(0);
      expect(store.previewSelectedElement?.type, 'cell');
    });

    test('an index the document does not have is ignored', () {
      final EditorStore store = _store(_FakeStorage());
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      store.selectPreviewElement(4);
      expect(store.previewSelectedElement, isNull);
    });

    test('a selection past the end is dropped when a step removes it', () {
      final EditorStore store = _store(_FakeStorage());
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      store.selectPreviewElement(0);
      store.mutatePreview(
        'delete',
        (HuiPreviewDoc doc) => doc.elements.clear(),
      );
      expect(store.previewSelectedElement, isNull);
    });

    test('opening another document clears it', () {
      final EditorStore store = _store(_FakeStorage());
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      store.selectPreviewElement(0);
      store.newDocument(name: 'menu-a');
      expect(store.previewSelectedElement, isNull);
    });
  });

  group('applyCode in preview mode', () {
    const String edited = '''
{
  "elements": [
    { "type": "cell", "x": 4, "y": 0, "size": 8, "color": "#FF00FF00" },
    { "type": "label", "x": 0, "y": -20, "text": "'hi'" }
  ]
}
''';

    test('a preview document commits as one undoable step', () {
      final EditorStore store = _store(_FakeStorage());
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      expect(store.applyCode(edited), isTrue);
      expect(store.previewDoc!.elements, hasLength(2));
      expect(store.performUndo(), isTrue);
      expect(store.previewDoc!.elements, hasLength(1));
    });

    test('malformed JSON keeps the document and reports the error', () {
      final EditorStore store = _store(_FakeStorage());
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      expect(store.applyCode('{not json'), isFalse);
      expect(store.codeError, isNotNull);
      expect(store.previewDoc!.elements, hasLength(1));
    });
  });

  group('the tabs of a kind', () {
    test('should offer all four for a menu and a container preview', () {
      final EditorStore store = _store(_FakeStorage());
      expect(store.availableViews, EditorView.values);
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      expect(store.availableViews, EditorView.values);
    });

    test('should offer Code for a flow map only with a world panel', () {
      final EditorStore store = _store(_FakeStorage());
      store.newPanelDocument(name: 'Flow');
      expect(store.availableViews, <EditorView>[
        EditorView.visual,
        EditorView.properties,
      ]);
      expect(store.supportsView(EditorView.preview), isFalse);
      store.view = EditorView.code;
      expect(store.view, EditorView.visual);
    });

    test('the code view survives the switch in both directions', () {
      final EditorStore store = _store(_FakeStorage());
      store.view = EditorView.code;
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      expect(store.view, EditorView.code);
      store.importJsonAsNewDocument(
        'shop.json',
        encodeHuiMenu(createDefaultMenu()),
      );
      expect(store.view, EditorView.code);
    });

    test('each kind keeps the mode it was left in', () {
      final EditorStore store = _store(_FakeStorage());
      store.view = EditorView.preview;
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      store.view = EditorView.code;
      expect(store.view, EditorView.code);
      store.importJsonAsNewDocument(
        'shop.json',
        encodeHuiMenu(createDefaultMenu()),
      );
      expect(
        store.view,
        EditorView.preview,
        reason: 'the menu was left in Play',
      );
      store.importJsonAsNewDocument('furnace2.json', _previewJson);
      expect(store.view, EditorView.code, reason: 'the card was left in code');
    });

    test('per-kind modes survive a reload', () {
      final _FakeStorage storage = _FakeStorage();
      final EditorStore first = _store(storage);
      first.view = EditorView.preview;
      first.importJsonAsNewDocument('furnace.json', _previewJson);
      first.view = EditorView.code;
      first.flushAutosave();
      first.dispose();

      final EditorStore second = _store(storage);
      expect(second.view, EditorView.code, reason: 'the card reopens in code');
      second.importJsonAsNewDocument(
        'shop.json',
        encodeHuiMenu(createDefaultMenu()),
      );
      expect(second.view, EditorView.preview);
      second.dispose();
    });
  });

  group('library order', () {
    test('should list kinds first and remember folders', () {
      final _FakeStorage storage = _FakeStorage();
      final EditorStore first = _store(storage);
      expect(first.library, LibraryOrder.kinds);
      first.library = LibraryOrder.folders;
      first.flushAutosave();
      first.dispose();
      final EditorStore second = _store(storage);
      expect(second.library, LibraryOrder.folders);
      second.dispose();
    });
  });

  group('a kind that is not a menu never surfaces menu contents', () {
    test('components are empty', () {
      final EditorStore store = _store(_FakeStorage());
      store.addComponent('button');
      expect(store.components, isNotEmpty);

      store.newGlossDocument(DocumentTypes.hologram);
      expect(store.components, isEmpty);
      expect(store.menu.components, isEmpty);
    });

    test('a container preview has none either', () {
      final EditorStore store = _store(_FakeStorage());
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      expect(store.components, isEmpty);
    });
  });

  group('workspace round-trip across a reload', () {
    test('a preview document persists and reloads as one on the next boot', () {
      final _FakeStorage storage = _FakeStorage();
      final EditorStore first = _store(storage);
      first.importJsonAsNewDocument('furnace.json', _previewJson);
      first.flushAutosave();

      final EditorStore second = _store(storage);
      expect(second.docKind, WorkspaceDocKind.containerPreview);
      expect(second.previewDoc?.elements.length, 1);
    });

    test('opening a menu document after a preview one adopts it correctly', () {
      final _FakeStorage storage = _FakeStorage();
      final EditorStore store = _store(storage);
      store.newDocument(name: 'menu-a');
      final String menuDocId = store.workspace.activeId!;
      store.newPreviewDocument(name: 'preview-b');

      expect(store.openDocument(menuDocId), isTrue);
      expect(store.docKind, WorkspaceDocKind.menu);
      expect(store.previewDoc, isNull);
    });
  });

  group('previewSim ownership', () {
    test('a sim edit notifies without touching previewRevision or dirtying the document', () {
      final EditorStore store = _store(_FakeStorage());
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      final int revisionBefore = store.previewRevision;
      final bool dirtyBefore = store.hasUnsavedChanges;
      int notifications = 0;
      store.addListener(() => notifications++);

      store.previewSim.tick(20);

      expect(notifications, greaterThan(0));
      expect(store.previewRevision, revisionBefore);
      expect(store.hasUnsavedChanges, dirtyBefore);
    });

    test('the same controller instance persists across a document edit', () {
      final EditorStore store = _store(_FakeStorage());
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      final PreviewSimController controller = store.previewSim;
      store.mutatePreview('touch', (HuiPreviewDoc doc) {});
      expect(identical(store.previewSim, controller), isTrue);
    });

    test('dispose tears down the controller listener without throwing', () {
      final EditorStore store = _store(_FakeStorage());
      store.importJsonAsNewDocument('furnace.json', _previewJson);
      store.previewSim.setSurge(true);
      expect(store.dispose, returnsNormally);
    });
  });
}
