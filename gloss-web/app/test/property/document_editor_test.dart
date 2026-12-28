/// What the rows of Properties do to a document.
library;

import 'package:gloss_editor/property/document_editor.dart';
import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/screen_driver.dart';

void main() {
  late EditorStore store;
  late DocumentEditor document;
  late String before;

  Future<void> show(WorkspaceDocKind kind) async {
    final ScreenDriver screen = await ScreenDriver.open(
      host: await fixtureHost(kinds: <WorkspaceDocKind>[kind]),
    );
    store = screen.session.open!.store;
    document = screen.session.open!.document;
    before = store.codeText;
  }

  const JsonPath components = JsonPath('components');

  test('a write is one step with a name', () async {
    await show(WorkspaceDocKind.menu);
    expect(
      document.write(const JsonPath('lockPosition'), true, step: 'lock'),
      isNull,
    );
    expect(document.read(const JsonPath('lockPosition')), true);
    expect(document.isWritten(const JsonPath('lockPosition')), isTrue);
    expect(store.canUndo, isTrue);
    store.performUndo();
    expect(store.codeText, before);
    expect(store.canUndo, isFalse);
  });

  test('a write that the document cannot take changes nothing', () async {
    await show(WorkspaceDocKind.menu);
    expect(
      document.write(const JsonPath('components[0]'), 'text', step: 'bad'),
      isNotNull,
    );
    expect(store.codeText, before);
    expect(store.canUndo, isFalse);
  });

  test('Reset takes the value out of the file', () async {
    await show(WorkspaceDocKind.hologram);
    const JsonPath range = JsonPath('viewRange');
    document.write(range, 12, step: 'range');
    expect(document.isWritten(range), isTrue);
    expect(document.clear(range, step: 'reset'), isNull);
    expect(document.isWritten(range), isFalse);
    expect(document.read(range), document.defaultAt(range));
  });

  test('Reset of what is not written is no step', () async {
    await show(WorkspaceDocKind.hologram);
    expect(document.clear(const JsonPath('yaw'), step: 'reset'), isNull);
    expect(store.codeText, before);
  });

  test('an entry goes in, moves and goes out', () async {
    await show(WorkspaceDocKind.menu);
    List<Object?> ids() => <Object?>[
      for (final Object? entry in document.read(components)! as List<Object?>)
        (entry! as Map<String, Object?>)['id'],
    ];
    final List<Object?> first = ids();
    expect(first.length, greaterThan(1));

    expect(document.move(components, 0, 1, step: 'move'), isNull);
    expect(ids().take(2), <Object?>[first[1], first[0]]);

    expect(document.remove(components.at(1), step: 'remove'), isNull);
    expect(ids(), <Object?>[...first]..removeAt(0));

    store
      ..performUndo()
      ..performUndo();
    expect(store.codeText, before);
  });

  test('several values that belong together are one step', () async {
    await show(WorkspaceDocKind.menu);
    expect(
      document.writeAll(<JsonPath, Object?>{
        const JsonPath('closeOnDeath'): true,
        const JsonPath('closeOnTeleport'): true,
      }, step: 'both'),
      isNull,
    );
    store.performUndo();
    expect(store.codeText, before);
  });

  test('a new name keeps its place and never takes another one', () async {
    await show(WorkspaceDocKind.strings);
    final Map<String, Object?> document_ = store.json;
    final MapEntry<String, Object?> map = document_.entries.firstWhere(
      (MapEntry<String, Object?> entry) =>
          entry.value is Map<String, Object?> &&
          (entry.value! as Map<String, Object?>).length > 1,
    );
    final JsonPath path = JsonPath(map.key);
    final List<String> names = (map.value! as Map<String, Object?>).keys
        .toList();
    expect(
      document.rename(path, names.first, names.last, step: 'rename'),
      isNotNull,
    );
    expect(store.codeText, before);
    expect(
      document.rename(path, names.first, '${names.first}_2', step: 'rename'),
      isNull,
    );
    expect(
      (document.read(path)! as Map<String, Object?>).keys.first,
      '${names.first}_2',
    );
  });

  test('a problem stands at the place that it names', () async {
    await show(WorkspaceDocKind.menu);
    document.write(const JsonPath('components[1].id'), '', step: 'id');
    expect(document.problemsBelow(components.at(1)), isNotEmpty);
    expect(document.problemsBelow(components.at(0)), isEmpty);
    expect(document.problems, hasLength(store.issues.length));
  });
}
