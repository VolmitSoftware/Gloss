library;

import 'package:arcane_ui/arcane_ui.dart'
    show ArcaneGlyph, ArcaneIcon, IconSize;
import 'package:gloss_editor/l10n/hui_localizations.dart';

import '../config/gloss_templates.dart';
import '../logic/real_drop_validation.dart';
import '../logic/validation.dart' show HuiIssue;
import '../model/model.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import 'document_type.dart';
import 'gloss_document_type.dart';

final class RealDropDocumentType extends GlossDocumentTypeAdapter {
  const RealDropDocumentType();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.realDrops;

  @override
  String get noun => huiText('real-drop settings');

  @override
  String get pluralLabel => huiText('Real drops');

  @override
  int get tabOrder => 110;

  @override
  String? get syncWireKind => 'real-drops';

  @override
  HuiIconStyle get displayStyle => defaultRealDropLabelStyle();

  @override
  ArcaneGlyph railIcon() => ArcaneIcon.package(size: IconSize.sm);

  @override
  GlossDoc decodeDoc(String json) => decodeGlossRealDropSettingsDoc(json);

  @override
  String encodeDoc(GlossDoc doc) =>
      encodeGlossRealDropSettingsDoc(doc as GlossRealDropSettingsDoc);

  @override
  GlossDoc newBlank() => buildDefaultGlossRealDrops();

  @override
  bool looksLike(Object? decoded) => looksLikeRealDropSettingsDoc(decoded);

  @override
  String get codeShapeError =>
      'That is not a real-drop settings document: it needs "schemaVersion", '
      '"presentation", "variants", and "audience".';

  @override
  String get fixedRuntimeId => 'default';

  @override
  String get defaultDocumentName => 'default';

  @override
  List<HuiIssue> validate(DocumentStateView state) {
    final GlossDoc? doc = state.glossDoc;
    if (doc is! GlossRealDropSettingsDoc) return const <HuiIssue>[];
    return validateRealDropSettingsDoc(doc);
  }

  @override
  List<DocumentTemplateSection> get templateSections =>
      <DocumentTemplateSection>[
        DocumentTemplateSection(
          templates: <DocumentTemplate>[
            DocumentTemplate(
              id: 'real-drops-default',
              name: 'Default real drops',
              description:
                  'The byte-identical settings Gloss extracts on first run.',
              isBlank: true,
              create: (EditorStore store) => store.newGlossDocument(
                this,
                name: 'default',
                from: buildDefaultGlossRealDrops(),
              ),
            ),
            DocumentTemplate(
              id: 'real-drops-palmer-house',
              name: 'Palmer House drift',
              description:
                  'Slow, upright and legible: loot you are meant to read '
                  'from across the room.',
              create: (EditorStore store) => store.newGlossDocument(
                this,
                name: 'palmer-house',
                from: buildPalmerHouseGlossRealDrops(),
              ),
            ),
            DocumentTemplate(
              id: 'real-drops-sawmill',
              name: 'Sawmill scatter',
              description:
                  'Fast, wide and messy: a mined stack thrown across the '
                  'floor, five models to a stack.',
              create: (EditorStore store) => store.newGlossDocument(
                this,
                name: 'sawmill',
                from: buildSawmillGlossRealDrops(),
              ),
            ),
            DocumentTemplate(
              id: 'real-drops-quiet',
              name: 'Quiet woods',
              description:
                  'Small, still ground clutter: no labels, no tumble, and a '
                  'four-tick poll for the cheapest run.',
              create: (EditorStore store) => store.newGlossDocument(
                this,
                name: 'quiet-woods',
                from: buildQuietGlossRealDrops(),
              ),
            ),
          ],
        ),
      ];
}
