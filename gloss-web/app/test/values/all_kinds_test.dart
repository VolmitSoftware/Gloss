/// Every setting of every kind, opened as far as it goes.
library;

import 'package:arcane_ui/workbench.dart' show WorkProperty;
import 'package:arcane_ui_test/arcane_ui_test.dart' show PageFind;
import 'package:gloss_editor/property/page_rows.dart';
import 'package:gloss_editor/property/part_tree.dart';
import 'package:gloss_editor/property/rows/group_row.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/document_view.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/screen_driver.dart';

/// Opens what is closed on the page of the open part until nothing is left.
/// An entry of a list closes the one before it, so each opens once.
Future<void> _openAll(ScreenDriver screen, void Function() look) async {
  final Set<String> seen = <String>{};
  while (true) {
    final Set<String> folds = <String>{
      for (final FoldButton fold in screen.page.widgets<FoldButton>())
        if (!fold.open) fold.name,
    };
    final PageFind? next = screen.page
        .role('button')
        .all
        .where(
          (PageFind button) =>
              (button.semantics.expanded == false ||
                  folds.contains(button.name)) &&
              !_menus.any(button.name.startsWith) &&
              seen.add(button.name),
        )
        .firstOrNull;
    if (next == null) return;
    final String name = next.name;
    final String before = screen.session.open!.store.codeText;
    next.tap();
    await screen.settle();
    look();
    // Such as the window to pick a colour.
    if (screen.page.role('dialog').exists) await screen.key('Escape');
    // Looking changes nothing.
    expect(screen.session.open!.store.codeText == before, isTrue, reason: name);
  }
}

const List<String> _menus = <String>['More', 'Add', 'View'];

Iterable<OpenPart> _parts(PartTree parts) sync* {
  yield parts.whole;
  for (final PartGroup group in parts.groups) {
    for (final OpenPart part in parts.entries(group)) {
      yield part;
      for (final PartGroup below in group.below) {
        yield* parts.entries(below, within: part);
      }
    }
  }
}

/// The groups on the page of [part] that say their name again before a setting.
Iterable<String> _doubled(ScreenDriver screen, OpenPart part) sync* {
  final Set<(String?, String)> named = <(String?, String)>{
    for (final WorkProperty line in screen.page.widgets<WorkProperty>())
      (line.id, line.label),
  };
  for (final PageGroup group
      in PageRows.read(part, screen.session.parts!).groups) {
    final String name = group.spec.label.text;
    for (final PageRow row in group.rows) {
      final String place = group.context.root.join(row.spec.path).text;
      if (named.contains(('line-$place', name))) yield '${part.ref}: $name';
    }
  }
}

void main() {
  for (final WorkspaceDocKind kind in WorkspaceDocKind.values) {
    test('${kind.name} has a name for each of its fields', () async {
      final ScreenDriver screen = await ScreenDriver.open(
        host: await fixtureHost(kinds: <WorkspaceDocKind>[kind]),
      );
      final Set<String> doubled = <String>{};
      screen.page.run(() => screen.session.showView(EditorView.properties));
      await screen.settle();
      for (final PartRef part in <PartRef>[
        for (final OpenPart part in _parts(screen.session.parts!)) part.ref,
      ]) {
        screen.page.run(() => screen.session.editPart(part));
        await screen.settle();
        screen.page.mustBeSound();
        await _openAll(screen, screen.page.mustBeSound);
        doubled.addAll(_doubled(screen, screen.session.openPart!));
      }
      expect(doubled, isEmpty);
    });
  }
}
