/// The names of the steps of Undo, in English and in another language.
library;

import 'dart:convert';
import 'dart:io';

import 'package:gloss_editor/l10n/hui_localizations.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import 'support/repositories.dart';

/// Every verb with every thing the sources write as a literal.
Set<String> _steps() {
  final RegExp step = RegExp(r"step: '([a-zA-Z ]+)'");
  final RegExp entry = RegExp(r"entry: '([a-zA-Z ]+)'");
  final Set<String> found = <String>{};
  for (final FileSystemEntity file in Directory(
    'lib',
  ).listSync(recursive: true)) {
    if (file is! File || !file.path.endsWith('.dart')) continue;
    final String text = file.readAsStringSync();
    for (final RegExpMatch match in step.allMatches(text)) {
      found.add(match.group(1)!);
    }
    for (final RegExpMatch match in entry.allMatches(text)) {
      for (final String verb in <String>[
        'add',
        'duplicate',
        'move',
        'delete',
      ]) {
        found.add('$verb ${match.group(1)}');
      }
    }
  }
  return found;
}

EditorStore _store() => EditorStore(
  workspace: Workspace(
    repository: CallbackWorkspaceRepository(
      reader: (String _) => null,
      writer: (String _, String _) => true,
    ),
    autoLoad: false,
  ),
)..newDocument();

String? _label(EditorStore store, String step) {
  final Map<String, Object?> json = <String, Object?>{
    ...store.authoredJson,
    'offset': <Object?>[store.canUndo ? 1 : 2, step.length, step.hashCode % 9],
  };
  expect(store.writeAuthored(step, json, step: true), isNull);
  return store.undoLabel;
}

void main() {
  setUp(huiLocalizations.resetToEnglish);
  tearDown(huiLocalizations.resetToEnglish);

  test('a step says what it did', () {
    final EditorStore store = _store();
    expect(_label(store, 'add particle layer'), 'add particle layer');
    expect(_label(store, 'change View range'), 'change View range');
    expect(_label(store, 'delete warps'), 'delete warps');
  });

  test('no step stays English in German', () {
    final Map<String, Object?> catalog = jsonDecode(
      File('l10n/de_DE.json').readAsStringSync(),
    ) as Map<String, Object?>;
    huiLocalizations.installSnapshot(
      HuiLocaleSnapshot(
        locale: 'de_DE',
        messages: (catalog['messages']! as Map<String, Object?>)
            .cast<String, String>(),
        contexts: (catalog['contexts']! as Map<String, Object?>)
            .cast<String, String>(),
        plurals: const <String, Map<HuiPluralForm, String>>{},
        previewMessages: const <String, String>{},
      ),
    );
    final EditorStore store = _store();
    final Set<String> steps = _steps();
    expect(steps, hasLength(greaterThan(60)));
    final RegExp english = RegExp(
      '\\b(add|change|delete|duplicate|move|rename|reset|look|part|line|key|'
      'list|image|page|layer|sort|body|branch|point|filter)\\b',
    );
    for (final String step in steps) {
      final String label = _label(store, step)!;
      expect(label, isNot(step), reason: step);
      expect(label, isNot(matches(english)), reason: '$step is "$label"');
    }
  });
}
