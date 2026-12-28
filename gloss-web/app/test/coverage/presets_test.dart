/// A document that only names a preset is drawn with the values of it, for
/// every collection of `presets.json`.
library;

import 'package:gloss_editor/doctype/doctype.dart' show DocumentTypeRegistry;
import 'package:gloss_editor/logic/document_presets.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:mcp_link/mcp_link.dart' show Json;
import 'package:test/test.dart';

import 'documents/documents.dart';
import 'plugin_fields.dart';
import 'schemas.dart';
import 'seen_fields.dart';

const String _presets = 'gloss-presets.schema.json';
final RegExp _collection = RegExp(r'^\.presets\.([^{]+)\{\}');

/// The kind whose documents take a preset of [collection].
WorkspaceDocKind _kindOf(String collection) => schemas.values.firstWhere(
  (WorkspaceDocKind kind) =>
      DocumentPresets.collection(DocumentTypeRegistry.of(kind).syncWireKind) ==
      collection,
);

/// A document [name] of [kind] with [values] from a preset, one it builds on,
/// or the defaults of its collection.
List<CoverageDocument> _documents(
  WorkspaceDocKind kind,
  String collection,
  Json values, {
  required String from,
}) => <CoverageDocument>[
  (
    WorkspaceDocKind.presets,
    'presets',
    <String, Object?>{
      if (from == 'defaults') 'defaults': <String, Object?>{collection: values},
      'presets': <String, Object?>{
        collection: <String, Object?>{
          'base': <String, Object?>{
            'values': from == 'extends' ? values : const <String, Object?>{},
          },
          'shown': <String, Object?>{
            'extends': 'base',
            'values': from == 'values' ? values : const <String, Object?>{},
          },
        },
      },
    },
  ),
  if (kind == WorkspaceDocKind.panel) ...<CoverageDocument>[
    coverageDocuments.firstWhere(
      (CoverageDocument it) => it.$1 == WorkspaceDocKind.menu,
    ),
    (kind, 'cover', panelDocument(_uses)),
  ] else
    (kind, 'cover', _uses),
];

const Json _uses = <String, Object?>{'preset': 'shown'};

void main() {
  test('the editor knows the collections of the plugin and no other', () {
    expect(<String>{
      for (final String path in PluginFields(_presets).byPath.keys)
        ?_collection.firstMatch(path)?[1],
    }, DocumentPresets.kinds);
  });

  for (final String collection in DocumentPresets.kinds) {
    test(collection, () async {
      final WorkspaceDocKind kind = _kindOf(collection);
      final Json whole = kind == WorkspaceDocKind.panel
          ? panel
          : coverageDocuments
                .firstWhere((CoverageDocument it) => it.$1 == kind)
                .$3;
      Future<String> print(String from) async {
        final SeenFields editor = await SeenFields.open(
          _documents(kind, collection, whole, from: from),
        );
        return editor.print(kind, 'cover');
      }

      final String bare = await print('nothing');
      final String shown = await print('values');
      expect(shown, isNot(bare));
      expect(await print('extends'), shown);
      expect(await print('defaults'), shown);
    });
  }
}
