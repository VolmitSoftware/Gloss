/// Guards the document-type registry refactor.
///
/// Per-kind behavior lives on [DocumentTypeAdapter]s in `lib/doctype/`;
/// adding a document kind must mean one enum value plus one adapter, never a
/// new `WorkspaceDocKind.` branch site scattered through the app. The first
/// test fails the build when one appears outside the allowed files; the rest
/// pin the registry's coverage and the frozen sync-wire mapping.
library;

import 'dart:io';

import 'package:gloss_editor/doctype/doctype.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

/// Files allowed to name `WorkspaceDocKind.` values: the enum's own
/// declaration (identity plus the stored-slug compat mapping) and the doctype
/// layer itself.
const List<String> _allowedPrefixes = <String>[
  'lib/doctype/',
  'lib/kinds/',
  'lib/state/workspace.dart',
  'lib/state/workspace/documents.dart',
  'lib/state/workspace/loading.dart',
];

void main() {
  test('WorkspaceDocKind values are only named by the doctype layer', () {
    final List<String> offenders = <String>[];
    final List<FileSystemEntity> entries = Directory('lib')
        .listSync(recursive: true);
    for (final FileSystemEntity entry in entries) {
      if (entry is! File || !entry.path.endsWith('.dart')) continue;
      final String path = entry.path.replaceAll('\\', '/');
      if (_allowedPrefixes.any(path.startsWith)) continue;
      final List<String> lines = entry.readAsLinesSync();
      for (int index = 0; index < lines.length; index++) {
        if (lines[index].contains('WorkspaceDocKind.')) {
          offenders.add('$path:${index + 1}: ${lines[index].trim()}');
        }
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'Per-kind behavior belongs in lib/doctype/ or in lib/kinds/. '
          'Route these through the registry instead:\n${offenders.join('\n')}',
    );
  });

  test('no template stands beside Blank under the same word', () {
    for (final DocumentTypeAdapter type in DocumentTypeRegistry.all) {
      for (final DocumentTemplateSection section in type.templateSections) {
        for (final DocumentTemplate template in section.templates) {
          expect(
            template.name.toLowerCase(),
            isNot(contains('blank')),
            reason: template.id,
          );
        }
      }
    }
  });

  test('every document kind has a registered adapter', () {
    for (final WorkspaceDocKind kind in WorkspaceDocKind.values) {
      final DocumentTypeAdapter adapter = DocumentTypeRegistry.of(kind);
      expect(adapter.kind, kind);
      expect(adapter.noun, isNotEmpty);
      expect(
        adapter.availableViews,
        isNotEmpty,
        reason: 'every kind needs a default view',
      );
    }
    expect(DocumentTypeRegistry.all.length, WorkspaceDocKind.values.length);
  });

  test('sync wire kinds stay on the protocol-v3 slugs', () {
    expect(DocumentTypeRegistry.byWireKind('menu'), DocumentTypes.menu);
    expect(DocumentTypeRegistry.byWireKind('panel'), DocumentTypes.panel);
    expect(DocumentTypeRegistry.byWireKind('board'), isNull);
    expect(DocumentTypeRegistry.byWireKind('hologram'), DocumentTypes.hologram);
    expect(
      DocumentTypeRegistry.byWireKind('animation'),
      DocumentTypes.animation,
    );
    expect(
      DocumentTypeRegistry.byWireKind('scoreboard'),
      DocumentTypes.scoreboard,
    );
    expect(DocumentTypeRegistry.byWireKind('scoreboards'), isNull);
    expect(DocumentTypeRegistry.byWireKind('motd'), DocumentTypes.motd);
    expect(DocumentTypeRegistry.byWireKind('emoji'), DocumentTypes.emoji);
    expect(
      DocumentTypeRegistry.byWireKind('bubble-style'),
      DocumentTypes.bubbleStyle,
    );
    expect(DocumentTypeRegistry.byWireKind('bubbles'), isNull);
    expect(DocumentTypeRegistry.byWireKind('tablist'), DocumentTypes.tablist);
    expect(
      DocumentTypeRegistry.byWireKind('real-drops'),
      DocumentTypes.realDrops,
    );
    expect(
      DocumentTypeRegistry.byWireKind('damage-indicators'),
      DocumentTypes.damageIndicators,
    );
    expect(DocumentTypes.containerPreview.syncWireKind, 'container-preview');
    expect(
      DocumentTypeRegistry.byWireKind('inventory'),
      DocumentTypes.inventory,
    );
    expect(
      DocumentTypeRegistry.byWireKind('nameplate'),
      DocumentTypes.nameplate,
    );
    expect(DocumentTypeRegistry.byWireKind('nametag'), DocumentTypes.nametag);
    expect(DocumentTypeRegistry.byWireKind('marker'), DocumentTypes.marker);
  });

  test('should open every kind with its picture', () {
    for (final DocumentTypeAdapter adapter in DocumentTypeRegistry.all) {
      expect(adapter.availableViews.take(2), <EditorView>[
        EditorView.visual,
        EditorView.properties,
      ], reason: adapter.noun);
    }
  });

  test('should offer Play for what answers clicks and Code for files', () {
    expect(DocumentTypes.menu.availableViews, EditorView.values);
    expect(DocumentTypes.containerPreview.availableViews, EditorView.values);
    expect(DocumentTypes.scoreboard.availableViews, const <EditorView>[
      EditorView.visual,
      EditorView.properties,
      EditorView.code,
    ]);
    expect(DocumentTypes.behavior.availableViews, const <EditorView>[
      EditorView.visual,
      EditorView.properties,
      EditorView.code,
    ]);
    expect(DocumentTypes.panel.availableViews, const <EditorView>[
      EditorView.visual,
      EditorView.properties,
    ]);
  });

  test('every kind has a plural and a place of its own', () {
    final Set<int> orders = <int>{};
    for (final DocumentTypeAdapter adapter in DocumentTypeRegistry.all) {
      expect(adapter.pluralLabel, isNotEmpty);
      expect(
        orders.add(adapter.tabOrder),
        isTrue,
        reason: 'two kinds claim tab order ${adapter.tabOrder}',
      );
    }
  });

  test('the mode tabs are in tabOrder', () {
    final List<DocumentTypeAdapter> tabs = DocumentTypeRegistry.tabs;
    expect(tabs.length, DocumentTypeRegistry.all.length);
    for (int i = 1; i < tabs.length; i++) {
      expect(tabs[i - 1].tabOrder, lessThan(tabs[i].tabOrder));
    }
    expect(tabs.first, DocumentTypes.menu);
    expect(
      DocumentTypeRegistry.byKindName(DocumentTypes.scoreboard.kind.name),
      DocumentTypes.scoreboard,
    );
    expect(DocumentTypeRegistry.byKindName('not-a-kind'), isNull);
  });

  test('capabilities carry the per-kind rules the store used to switch on', () {
    expect(DocumentTypes.menu.hasRuntimeId, isTrue);
    expect(DocumentTypes.containerPreview.hasRuntimeId, isTrue);
    expect(DocumentTypes.panel.hasRuntimeId, isFalse);
    for (final WorkspaceDocKind kind in WorkspaceDocKind.values) {
      expect(
        DocumentTypeRegistry.of(kind).hasRuntimeId,
        kind.hasRuntimeId,
        reason: 'adapter and enum must agree for $kind',
      );
    }
    expect(DocumentTypes.panel.transferable, isFalse);
    expect(DocumentTypes.panel.undoable, isTrue);
    expect(DocumentTypes.hologram.hasRuntimeId, isTrue);
    expect(DocumentTypes.hologram.transferable, isTrue);
    expect(DocumentTypes.hologram.undoable, isTrue);
    expect(DocumentTypes.animation.hasRuntimeId, isTrue);
    expect(DocumentTypes.animation.transferable, isTrue);
    expect(DocumentTypes.animation.undoable, isTrue);
    expect(DocumentTypes.scoreboard.hasRuntimeId, isTrue);
    expect(DocumentTypes.scoreboard.transferable, isTrue);
    expect(DocumentTypes.scoreboard.undoable, isTrue);
    expect(DocumentTypes.motd.hasRuntimeId, isTrue);
    expect(DocumentTypes.motd.transferable, isTrue);
    expect(DocumentTypes.motd.undoable, isTrue);
    expect(DocumentTypes.emoji.hasRuntimeId, isTrue);
    expect(DocumentTypes.emoji.transferable, isTrue);
    expect(DocumentTypes.emoji.undoable, isTrue);
    expect(DocumentTypes.bubbleStyle.hasRuntimeId, isTrue);
    expect(DocumentTypes.bubbleStyle.transferable, isTrue);
    expect(DocumentTypes.bubbleStyle.undoable, isTrue);
    expect(DocumentTypes.damageIndicators.hasRuntimeId, isTrue);
    expect(DocumentTypes.damageIndicators.transferable, isTrue);
    expect(DocumentTypes.damageIndicators.undoable, isTrue);
    expect(DocumentTypes.tablist.hasRuntimeId, isTrue);
    expect(DocumentTypes.tablist.transferable, isTrue);
    expect(DocumentTypes.tablist.undoable, isTrue);
  });
}
