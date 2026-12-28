/// What every kind of document has to keep: its settings reach every value,
/// name places that exist, and take back what they wrote.
library;

import 'package:gloss_editor/config/field_docs.dart';
import 'package:gloss_editor/config/gloss_json_schema.dart';
import 'package:gloss_editor/doctype/doctype.dart';
import 'package:gloss_editor/kinds/kinds.dart' show specOf;
import 'package:gloss_editor/logic/document_presets.dart' show DocumentPresets;
import 'package:gloss_editor/logic/json_schema.dart';
import 'package:gloss_editor/property/document_editor.dart';
import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/page_rows.dart';
import 'package:gloss_editor/property/part_tree.dart';
import 'package:gloss_editor/property/property_context.dart';
import 'package:gloss_editor/property/property_page.dart';
import 'package:gloss_editor/property/rows/property_row.dart';
import 'package:gloss_editor/property/shared_groups.dart' show inheritanceGroup;
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/screen_driver.dart';

void main() {
  for (final WorkspaceDocKind kind in WorkspaceDocKind.values) {
    group(kind.name, () {
      late ScreenDriver screen;
      late EditorStore store;
      late PartTree parts;

      setUp(() async {
        screen = await ScreenDriver.open(
          host: await fixtureHost(kinds: <WorkspaceDocKind>[kind]),
        );
        store = screen.session.open!.store;
        parts = screen.session.parts!;
      });

      test('every value of the file has a place to be changed', () {
        final List<String> lost = <String>[
          for (final JsonPath path in _leaves(store.authoredJson))
            if (!_ownedByEditor.contains(path.steps.first) &&
                !(kind == WorkspaceDocKind.panel &&
                    _drawn.contains(path.steps.first)) &&
                !_shows(parts, path))
              path.text,
        ];
        expect(lost, isEmpty);
      });

      test('every setting stands in the JSON model and has its help', () {
        if (glossJsonSchemaFor(kind.name) == null) return;
        for (final OpenPart part in _all(parts)) {
          for (final PageGroup group in PageRows.read(part, parts).groups) {
            // A world panel in the presets has no model.
            if (group.context.shape case GlossJsonObject(
              openKeyType: GlossJsonType.any,
              fields: const <GlossJsonField>[],
            )) {
              continue;
            }
            for (final PageRow row in group.rows) {
              for (final JsonPath path in row.spec.paths) {
                if (path.isDocument || group.spec.id == 'other') continue;
                final GlossJsonField? field = group.context.field(path);
                expect(
                  field,
                  isNotNull,
                  reason: '${part.ref} has a row for ${path.text}',
                );
                final String? help = row.spec.help ?? field!.docKey;
                if (help == null) continue;
                expect(huiFieldDoc(help), isNotNull, reason: help);
              }
            }
          }
        }
      });

      test('a change in each group is taken back byte for byte', () async {
        final String before = store.codeText;
        final OpenPart whole = parts.whole;
        int changed = 0;
        for (final PageGroup group in PageRows.read(whole, parts).groups) {
          for (final PageRow row in group.rows) {
            final PropertyContext at = group.context;
            final Object? next = _other(at.value(row.spec.path));
            if (next == null) continue;
            final DocumentEditor document = at.document;
            final String? refused = document.write(
              at.root.join(row.spec.path),
              next,
              step: 'Set ${row.spec.path.text}',
            );
            if (refused != null) continue;
            changed++;
            break;
          }
        }
        while (store.canUndo) {
          store.performUndo();
        }
        expect(store.codeText, before);
        // A flow map is drawn, not filled in.
        if (kind != WorkspaceDocKind.panel) expect(changed, isPositive);
      });

      test('a screen reader stumbles over nothing, on any tab', () async {
        for (final EditorView view in EditorView.values) {
          if (!store.supportsView(view)) continue;
          screen.session.showView(view);
          await screen.settle();
          expect(screen.page.faults, isEmpty, reason: '$view');
        }
      });
    });
  }

  test('a document of every kind with presets can name one', () {
    for (final WorkspaceDocKind kind in WorkspaceDocKind.values) {
      final DocumentTypeAdapter type = DocumentTypeRegistry.of(kind);
      if (DocumentPresets.collection(type.syncWireKind) == null) continue;
      // The plugin never reads the file of a flow map.
      if (kind == WorkspaceDocKind.panel) continue;
      expect(
        specOf(kind).page.groups,
        contains(inheritanceGroup),
        reason: kind.name,
      );
    }
  });

  test('typing in a row builds that row, and not the page', () async {
    final ScreenDriver screen = await ScreenDriver.open(
      host: await fixtureHost(
        kinds: const <WorkspaceDocKind>[WorkspaceDocKind.hologram],
      ),
    );
    // The lists of materials and sounds arrive once and draw every row again.
    await screen.until(() => screen.session.catalogs.loaded);
    await screen.type('View range', '20');
    screen.forgetBuilds();
    await screen.type('View range', '21');
    expect(screen.builds(PropertyRow), lessThanOrEqualTo(2));
    expect(screen.builds(PropertyPage), 0);
  });
}

/// What the editor writes by itself.
const Set<Object> _ownedByEditor = <Object>{'schemaVersion', 'revision', 'id'};

/// What somebody draws on the canvas of a flow map.
const Set<Object> _drawn = <Object>{'nodes', 'edges'};

/// Every value of [json] that holds no other one.
Iterable<JsonPath> _leaves(
  Object? json, [
  JsonPath at = JsonPath.document,
]) sync* {
  switch (json) {
    case final Map<String, Object?> map when map.isNotEmpty:
      for (final MapEntry<String, Object?> entry in map.entries) {
        yield* _leaves(entry.value, at.key(entry.key));
      }
    case final List<Object?> list when list.isNotEmpty:
      for (final (int index, Object? entry) in list.indexed) {
        yield* _leaves(entry, at.at(index));
      }
    default:
      if (!at.isDocument) yield at;
  }
}

bool _shows(PartTree parts, JsonPath path) {
  // An empty list has its "+" in Contents.
  if (parts.groups.any((PartGroup group) => group.list == path)) return true;
  final OpenPart part = parts.partAt(path);
  for (final PartGroup group in part.group?.below ?? const <PartGroup>[]) {
    if (part.context.root.join(group.list) == path) return true;
  }
  // The title of the part or its stage has these.
  if (part.page.known.any(
    (JsonPath known) => part.context.root.join(known) == path,
  )) {
    return true;
  }
  for (final OpenPart one in <OpenPart>[part, parts.whole]) {
    for (final PageGroup group in PageRows.read(one, parts).groups) {
      for (final PageRow row in group.rows) {
        for (final JsonPath own in row.spec.paths) {
          if (group.context.root.join(own).contains(path)) return true;
        }
      }
    }
  }
  // The name of a part is changed in its list.
  return part.isEntry && part.context.root.contains(path) && path.last == 'id';
}

/// The document and every part of it, and the parts of those.
Iterable<OpenPart> _all(PartTree parts) sync* {
  yield parts.whole;
  Iterable<OpenPart> below(List<PartGroup> groups, OpenPart? within) sync* {
    for (final PartGroup group in groups) {
      for (final OpenPart part in parts.entries(group, within: within)) {
        yield part;
        yield* below(group.below, part);
      }
    }
  }

  yield* below(parts.spec.groups, null);
}

Object? _other(Object? value) => switch (value) {
  final bool on => !on,
  final num number => number + 1,
  final String text => '${text}a',
  final List<Object?> list => <Object?>[...list, ...list.take(1)],
  final Map<String, Object?> map => <String, Object?>{
    ...map,
    if (map.isNotEmpty) 'another': map.values.first,
  },
  _ => null,
};
