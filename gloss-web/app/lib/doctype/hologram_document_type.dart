library;

import 'package:arcane_ui/arcane_ui.dart'
    show ArcaneGlyph, ArcaneIcon, IconSize;
import 'package:gloss_editor/l10n/hui_localizations.dart';

import '../config/gloss_templates.dart';
import '../logic/hologram_validation.dart';
import '../logic/validation.dart' show HuiIssue;
import '../model/gloss_hologram_box.dart' show defaultHologramDisplayStyle;
import '../model/model.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import 'document_type.dart';
import 'gloss_document_type.dart';

/// The Gloss world-anchored hologram document (`HologramDoc.java`): a text
/// line stack rendered as one `TextDisplay` at an anchor.
final class HologramDocumentType extends GlossDocumentTypeAdapter {
  const HologramDocumentType();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.hologram;

  @override
  String get noun => huiText('hologram');

  @override
  String get pluralLabel => huiText('Holograms');

  @override
  int get tabOrder => 40;

  @override
  String? get syncWireKind => 'hologram';

  @override
  HuiIconStyle get displayStyle => defaultHologramDisplayStyle();

  @override
  ArcaneGlyph railIcon() => ArcaneIcon.star(size: IconSize.sm);

  @override
  GlossDoc decodeDoc(String json) => decodeGlossHologramDoc(json);

  @override
  String encodeDoc(GlossDoc doc) =>
      encodeGlossHologramDoc(doc as GlossHologramDoc);

  @override
  GlossDoc newBlank() => buildBlankGlossHologram();

  @override
  bool looksLike(Object? decoded) => looksLikeHologramDoc(decoded);

  @override
  String get codeShapeError =>
      'That is not a hologram document: it needs "schemaVersion" and an '
      '"anchor" object.';

  @override
  String get defaultDocumentName => 'new-hologram';

  @override
  List<HuiIssue> validate(DocumentStateView state) {
    final GlossDoc? doc = state.glossDoc;
    if (doc is! GlossHologramDoc) return const <HuiIssue>[];
    return validateHologramDoc(doc, animations: state.workspaceAnimations);
  }

  @override
  List<DocumentTemplateSection> get templateSections =>
      <DocumentTemplateSection>[
        DocumentTemplateSection(
          templates: <DocumentTemplate>[
            DocumentTemplate(
              id: 'hologram-showcase',
              name: 'Welcome showcase',
              description:
                  'Four lines showing bracket hex, legacy colors, a PAPI '
                  'placeholder chip and a playing |animation.rainbow| line.',
              detail: '4 lines',
              create: (EditorStore store) => store.newGlossDocument(
                this,
                name: 'welcome-hologram',
                from: buildShowcaseGlossHologram(),
              ),
            ),
          ],
        ),
      ];
}
