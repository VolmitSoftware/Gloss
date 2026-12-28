/// A file that cannot be read keeps its text until somebody repairs it in Code.
library;

import 'package:gloss_editor/doctype/doctype.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/screen_driver.dart';
import '../values/code_screen.dart';

const String _broken = '[\n  "Hi"\n]';
final String _whole = fixtureText(WorkspaceDocKind.hologram);

UnreadReason? screenless(String text) =>
    DocumentTypeRegistry.of(WorkspaceDocKind.hologram)
        .adopt(
          WorkspaceDoc(
            id: 'a',
            folderId: null,
            title: 'a',
            runtimeId: 'a',
            json: text,
            updatedAt: 0,
            kind: WorkspaceDocKind.hologram,
          ),
        )
        .unread;

void main() {
  for (final (String name, List<WorkspaceDocKind> beside)
      in const <(String, List<WorkspaceDocKind>)>[
        ('without presets', <WorkspaceDocKind>[]),
        ('with presets', <WorkspaceDocKind>[WorkspaceDocKind.presets]),
      ]) {
    test('should keep the text $name', () async {
      final ScreenDriver screen = await openCode(
        WorkspaceDocKind.hologram,
        text: _broken,
        beside: beside,
      );
      final EditorStore store = screen.store;
      if (beside.isNotEmpty) {
        store.openDocument(
          store.workspace.docs
              .firstWhere(
                (WorkspaceDoc doc) => doc.kind == WorkspaceDocKind.hologram,
              )
              .id,
        );
        await screen.settle();
        await screen.press('Code');
      }
      expect(screen.code, _broken);
      expect(store.presetFailure, isNull);
      expect(store.unread, isNotNull);
      expect(store.issues.single.message, store.unread!.message);

      await screen.press('Design');
      expect(screen.shows('This file cannot be read'), isTrue);
      await screen.press('Contents');
      expect(store.writeJson('Lines', <String, Object?>{}), isNotNull);
      store.flushAutosave();
      expect(store.workspace.active!.json, _broken);

      await screen.press('Open Code');
      expect(store.view, EditorView.code);
    });
  }

  test('should say once what is wrong and lead to that line', () async {
    final ScreenDriver screen = await openCode(
      WorkspaceDocKind.hologram,
      text:
          '{\n  "schemaVersion": 3,\n  "lines": ["Hi"],\n  "box": "here"\n}',
    );
    expect(screen.store.unread!.path, 'box');
    await screen.press('Design');
    await screen.press('Contents');
    final String reason = screen.store.unread!.message;
    expect(reason, contains('box'));
    expect(
      screen.page.text(reason).all,
      hasLength(1),
      reason: 'the dock and Contents need not repeat it',
    );
    expect(screen.session.dockContent, isNull);
    await screen.press('Open Code');
    expect(screen.before.trim(), isEmpty);
    expect(screen.code.substring(screen.caret), startsWith('"box"'));
  });

  test('should say that a value is missing, and the line of odd text', () {
    String? words(String text) => screenless(text)?.message;
    expect(
      words('{"schemaVersion": 3, "variants": [null]}'),
      'The value is missing (at variants[0])',
    );
    expect(words('{\n  "lines": [,]\n}'), 'Not valid JSON at line 2');
  });

  test(
    'should be a document again after Apply, and Undo takes that back',
    () async {
      final ScreenDriver screen = await openCode(
        WorkspaceDocKind.hologram,
        text: _broken,
      );
      final EditorStore store = screen.store;
      expect(store.applyCode(_whole), isTrue);
      await screen.settle();
      expect(store.unread, isNull);
      expect(store.json['lines'], isNotEmpty);

      expect(store.performUndo(), isTrue);
      await screen.settle();
      expect(store.unread, isNotNull);
      expect(store.codeText, _broken);
      store.flushAutosave();
      expect(store.workspace.active!.json, _broken);

      expect(store.performRedo(), isTrue);
      expect(store.unread, isNull);
    },
  );
}
