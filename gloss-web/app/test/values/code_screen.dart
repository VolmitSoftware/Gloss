/// The tab Code of a real document, used the way a person does.
library;

import 'package:arcane_ui/workbench.dart';
import 'package:arcane_ui_test/arcane_ui_test.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/screen_driver.dart';

/// Opens the document of [kind] in Code, with [text] as its file.
Future<ScreenDriver> openCode(
  WorkspaceDocKind kind, {
  String? text,
  List<WorkspaceDocKind> beside = const <WorkspaceDocKind>[],
  double width = 1440,
  bool touch = false,
}) async {
  final MemoryHost host = await fixtureHost(
    kinds: <WorkspaceDocKind>[if (text == null) kind, ...beside],
  );
  if (text != null) {
    final Workspace workspace = await Workspace.open(
      repository: host.openWorkspaces(),
    );
    workspace.create(title: kind.name, json: text, kind: kind);
    await workspace.writesSettled;
    workspace.dispose();
  }
  final ScreenDriver screen = await ScreenDriver.open(
    host: host,
    width: width,
    touch: touch,
  );
  await screen.press('Code');
  return screen;
}

extension CodeScreen on ScreenDriver {
  EditorStore get store => session.open!.store;

  CaretControl get _control => page.widgets<WorkCode>().single.control!;

  /// What stands in the field, and where the caret is in it.
  String get code => _control.value!.text;
  int get caret => _control.value!.caret;

  /// The words before the caret on its line.
  String get before =>
      code.substring(code.lastIndexOf('\n', caret - 1) + 1, caret);

  Future<void> putCaret(int offset) {
    page.run(() => _control.select(offset));
    return settle();
  }

  /// Puts the caret behind the first [words].
  Future<void> putCaretAfter(String words) =>
      putCaret(code.indexOf(words) + words.length);

  PageFind get _field => page.role('textbox', 'Code');

  bool get isInCode => _field.isFocused;

  /// Types [words] at the caret.
  Future<void> write(String words) {
    _field.type(words);
    return settle();
  }

  /// Types [text] in place of the whole one.
  Future<void> writeAll(String text) {
    _field.edit(text);
    return settle();
  }

  /// The card that says what a key means, or null.
  String? get card => page.role('tooltip').all.firstOrNull?.words;

  List<String> get offers => <String>[
    for (final PageFind option in page.role('option').all) option.words,
  ];
}
