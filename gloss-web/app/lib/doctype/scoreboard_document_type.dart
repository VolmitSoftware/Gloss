library;

import 'package:arcane_ui/arcane_ui.dart'
    show ArcaneGlyph, ArcaneIcon, IconSize;
import 'package:gloss_editor/l10n/hui_localizations.dart';

import '../config/gloss_templates.dart';
import '../logic/scoreboard_validation.dart';
import '../logic/validation.dart' show HuiIssue;
import '../model/model.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import 'document_type.dart';
import 'gloss_document_type.dart';

/// The Gloss sidebar scoreboard document (`BoardDoc.java`). Kind slug
/// `scoreboard` — deliberately not `board`, which this editor already spent
/// on the legacy name of the world-panel kind.
final class ScoreboardDocumentType extends GlossDocumentTypeAdapter {
  const ScoreboardDocumentType();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.scoreboard;

  @override
  String get noun => huiText('scoreboard');

  @override
  String get pluralLabel => huiText('Scoreboards');

  @override
  int get tabOrder => 60;

  @override
  String? get syncWireKind => 'scoreboard';

  @override
  ArcaneGlyph railIcon() => ArcaneIcon.panelRight(size: IconSize.sm);

  @override
  GlossDoc decodeDoc(String json) => decodeGlossScoreboardDoc(json);

  @override
  String encodeDoc(GlossDoc doc) =>
      encodeGlossScoreboardDoc(doc as GlossScoreboardDoc);

  @override
  GlossDoc newBlank() => buildDefaultGlossScoreboard();

  @override
  bool looksLike(Object? decoded) => looksLikeScoreboardDoc(decoded);

  @override
  String get codeShapeError =>
      'That is not a scoreboard document: it needs "schemaVersion", '
      '"select", "presentation" and "variants".';

  @override
  String get defaultDocumentName => 'new-scoreboard';

  @override
  List<HuiIssue> validate(DocumentStateView state) {
    final GlossDoc? doc = state.glossDoc;
    if (doc is! GlossScoreboardDoc) return const <HuiIssue>[];
    return validateScoreboardDoc(doc, animations: state.workspaceAnimations);
  }

  @override
  List<DocumentTemplateSection> get templateSections =>
      <DocumentTemplateSection>[
        DocumentTemplateSection(
          templates: <DocumentTemplate>[
            DocumentTemplate(
              id: 'scoreboard-default',
              name: 'Default board',
              description:
                  'The shipped default: three welcome lines and an always-true '
                  'selection rule. Exactly what plugins/Gloss/boards/ starts '
                  'with.',
              detail: '3 lines',
              isBlank: true,
              create: (EditorStore store) => store.newGlossDocument(
                this,
                name: 'default',
                from: buildDefaultGlossScoreboard(),
              ),
            ),
            DocumentTemplate(
              id: 'scoreboard-showcase',
              name: 'Server showcase',
              description:
                  'A conditional sidebar with authored RGB, PAPI, numeric '
                  'math, live metrics and a low-health presentation.',
              create: (EditorStore store) => store.newGlossDocument(
                this,
                name: 'showcase',
                from: buildShowcaseGlossScoreboard(),
              ),
            ),
            DocumentTemplate(
              id: 'scoreboard-animation-showcase',
              name: 'Animation showcase',
              description:
                  'One scoreboard line for each shipped text-animation '
                  'effect, ready to preview and edit.',
              create: (EditorStore store) => store.newGlossDocument(
                this,
                name: 'animation-showcase',
                from: buildAnimationShowcaseGlossScoreboard(),
              ),
            ),
          ],
        ),
      ];
}
