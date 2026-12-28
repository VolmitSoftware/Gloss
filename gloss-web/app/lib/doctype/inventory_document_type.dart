library;

import 'package:arcane_ui/arcane_ui.dart'
    show ArcaneGlyph, ArcaneIcon, IconSize;
import 'package:gloss_editor/l10n/hui_localizations.dart';

import '../config/gloss_templates.dart';
import '../logic/display_lane_validation.dart';
import '../logic/validation.dart' show HuiIssue;
import '../model/model.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import 'document_type.dart';
import 'gloss_document_type.dart';

final class InventoryDocumentType extends GlossDocumentTypeAdapter {
  const InventoryDocumentType();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.inventory;

  @override
  String get noun => huiText('inventory');

  @override
  String get pluralLabel => huiText('Inventories');

  @override
  int get tabOrder => 120;

  @override
  bool get plays => true;

  @override
  String? get syncWireKind => 'inventory';

  @override
  ArcaneGlyph railIcon() => ArcaneIcon.layoutGrid(size: IconSize.sm);

  @override
  GlossDoc decodeDoc(String json) => decodeGlossInventoryDoc(json);

  @override
  String encodeDoc(GlossDoc doc) =>
      encodeGlossInventoryDoc(doc as GlossInventoryDoc);

  @override
  GlossDoc newBlank() => buildBlankGlossInventory();

  @override
  bool looksLike(Object? decoded) => looksLikeInventoryDoc(decoded);

  @override
  String get codeShapeError =>
      'That is not an inventory document: it needs "schemaVersion", a '
      '"resolution" such as 9x3, and a mask, keys or slots.';

  @override
  String get defaultDocumentName => 'new-inventory';

  @override
  List<HuiIssue> validate(DocumentStateView state) {
    final GlossDoc? doc = state.glossDoc;
    if (doc is! GlossInventoryDoc) return const <HuiIssue>[];
    return validateInventoryDoc(doc);
  }

  @override
  List<DocumentTemplateSection> get templateSections =>
      <DocumentTemplateSection>[
        DocumentTemplateSection(
          templates: <DocumentTemplate>[
            DocumentTemplate(
              id: 'inventory-chest',
              name: 'Empty chest',
              description: 'Shipped default',
              detail: '9x3',
              isBlank: true,
              create: (EditorStore store) {
                const String runtimeId = 'chest';
                store.newGlossDocument(
                  this,
                  name: runtimeId,
                  from: buildBlankGlossInventory(),
                );
              },
            ),
            DocumentTemplate(
              id: 'inventory-shop',
              name: 'Shop',
              description: 'Shipped example',
              detail: '9x6',
              create: (EditorStore store) {
                const String runtimeId = 'example';
                store.newGlossDocument(
                  this,
                  name: runtimeId,
                  from: buildShowcaseGlossInventory(),
                );
              },
            ),
          ],
        ),
      ];
}
