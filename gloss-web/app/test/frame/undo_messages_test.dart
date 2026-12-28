/// Undo in a message takes back what the message says, or it is gone.
library;

import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart' show ToastData;
import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/part_tree.dart';
import 'package:gloss_editor/property/specs.dart' show PartRef;
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/screen_driver.dart';

void main() {
  late ScreenDriver screen;
  late EditorSession session;

  const JsonPath components = JsonPath('components');
  List<Object?> parts() =>
      session.open!.document.read(components)! as List<Object?>;
  List<ToastData> messages() => session.toasts.toasts;

  setUp(() async {
    screen = await ScreenDriver.open(
      host: await fixtureHost(
        kinds: const <WorkspaceDocKind>[
          WorkspaceDocKind.menu,
          WorkspaceDocKind.scoreboard,
        ],
      ),
    );
    session = screen.session;
  });

  Future<void> deleteFirst() async {
    final PartTree tree = session.parts!;
    final String group = tree.groups.first.id;
    screen.page.run(
      () => tree.delete(
        tree.resolve(
          PartRef(group, (parts().first! as Map<String, Object?>)['id']! as String),
        ),
      ),
    );
    await screen.settle();
  }

  test('should bring the part back when nothing else was done', () async {
    final int before = parts().length;
    await deleteFirst();
    expect(parts(), hasLength(before - 1));
    await screen.press('Undo');
    expect(parts(), hasLength(before));
    expect(messages(), isEmpty);
  });

  test('should do the rest once the message has gone', () async {
    final List<String> heard = <String>[];
    void forget(String name) => session.messages.undo(
      'Forgot $name',
      () => heard.add('$name is back'),
      whenGone: () => heard.add('$name has gone'),
    );
    screen.page.run(() => forget('A'));
    await screen.press('Undo');
    await screen.wait(const Duration(seconds: 10));
    expect(heard, <String>['A is back']);

    screen.page.run(() {
      forget('B');
      session.messages.dropUndo();
    });
    await screen.settle();
    expect(heard, hasLength(1), reason: 'It is not about the workspace.');
    await screen.wait(const Duration(seconds: 10));
    expect(heard.last, 'B has gone');

    screen.page.run(() {
      forget('C');
      session.messages.leave();
    });
    expect(heard, <String>['A is back', 'B has gone', 'C has gone']);
    await screen.settle();
    expect(messages(), isEmpty);
  });

  test('should be gone when another step follows', () async {
    await deleteFirst();
    expect(messages(), hasLength(1));
    screen.page.run(
      () => session.open!.document.write(
        const JsonPath('maxDistance'),
        77,
        step: 'change max distance',
      ),
    );
    await screen.settle();
    expect(messages(), isEmpty);
  });

  test('should be gone in another document', () async {
    await deleteFirst();
    session.documents.open(
      fixtureId(session.open!.workspace, WorkspaceDocKind.scoreboard),
    );
    await screen.settle();
    expect(messages(), isEmpty);
  });

  test('should show the message of the last of two steps', () async {
    await deleteFirst();
    final String first = messages().single.message;
    await deleteFirst();
    expect(messages().single.message, isNot(first));
    await screen.press('Undo');
    expect(session.open!.store.canUndo, isTrue);
  });

  test('should be gone when the workspace closes', () async {
    final String id = session.open!.workspace.activeId!;
    session.documents.delete(id);
    await screen.settle();
    expect(messages(), hasLength(1));
    unawaited(session.reload());
    await screen.until(() => session.place == Place.editor);
    expect(messages(), isEmpty);
  });
}
