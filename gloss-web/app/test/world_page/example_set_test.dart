import 'dart:convert';
import 'dart:io';

import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/world/example_set.dart';
import 'package:gloss_editor/world/world_documents.dart';
import 'package:test/test.dart';

import '../../tool/build_example_set.dart';
import 'world_fixture.dart';

void main() {
  test('the example set is what its files say', () {
    // The panel has no file of its own.
    expect(ExampleSet.documents.length, exampleSources.length + 1);
    expect(ExampleSet.documents.last.$1, 'panel');
    for (final (int at, ExampleSource source) in exampleSources.indexed) {
      final (String kind, String name, String text) = ExampleSet.documents[at];
      expect((kind, name), (source.kind, nameOf(source)));
      expect(text, textOf(source), reason: source.file);
    }
  });

  test('only what keeps a document away differs from its file', () {
    for (final ExampleSource source in exampleSources) {
      final Object? written = jsonDecode(File(source.file).readAsStringSync());
      final Object? used = jsonDecode(textOf(source));
      final List<String> differ = _differences(written, used, '');
      expect(differ, source.changed.keys.toList(), reason: source.file);
    }
  });

  test('every document of it can be read', () {
    final EditorStore store = exampleStore();
    final WorldDocuments documents = WorldDocuments(store);
    expect(documents.all.length, ExampleSet.documents.length);
    for (final reading in documents.all) {
      expect(reading.unread, isNull, reason: reading.runtimeId);
    }
    store.dispose();
  });

  test('it comes into a workspace in one step', () {
    final Workspace workspace = Workspace(
      read: (String _) => null,
      write: (String _, String _) => true,
    );
    int told = 0;
    workspace.addListener(() => told++);
    final Set<String> added = ExampleSet.addTo(
      workspace,
      ExampleSet.missingIn(workspace),
    );
    expect(workspace.docs.map((WorkspaceDoc it) => it.id).toSet(), added);
    expect(workspace.docs.length, ExampleSet.documents.length);
    expect(told, 1);
    expect(ExampleSet.missingIn(workspace), isEmpty);
    workspace.dispose();
  });
}

List<String> _differences(Object? a, Object? b, String at) => switch ((a, b)) {
  (final Map<String, Object?> a, final Map<String, Object?> b) => <String>[
    for (final String key in <String>{...a.keys, ...b.keys})
      ..._differences(a[key], b[key], at.isEmpty ? key : '$at.$key'),
  ],
  _ => jsonEncode(a) == jsonEncode(b) ? const <String>[] : <String>[at],
};
