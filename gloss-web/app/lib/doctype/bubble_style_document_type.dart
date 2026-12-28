library;

import 'package:arcane_ui/arcane_ui.dart'
    show ArcaneGlyph, ArcaneIcon, IconSize;
import 'package:gloss_editor/l10n/hui_localizations.dart';

import '../config/gloss_templates.dart';
import '../logic/bubble_validation.dart';
import '../logic/validation.dart' show HuiIssue;
import '../model/gloss_hologram_box.dart' show defaultHologramDisplayStyle;
import '../model/model.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import 'document_type.dart';
import 'gloss_document_type.dart';

/// The Gloss chat-bubble style document (`BubbleStyleDoc.java`). Kind slug
/// `bubble-style` — one style per file under `plugins/Gloss/bubbles/`, with
/// `default.json` as the fallback every unmatched player gets.
final class BubbleStyleDocumentType extends GlossDocumentTypeAdapter {
  const BubbleStyleDocumentType();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.bubbleStyle;

  @override
  String get noun => huiText('bubble style');

  @override
  String get pluralLabel => huiText('Bubble styles');

  @override
  int get tabOrder => 90;

  @override
  String? get syncWireKind => 'bubble-style';

  @override
  HuiIconStyle get displayStyle => defaultHologramDisplayStyle();

  @override
  ArcaneGlyph railIcon() => ArcaneIcon.messageCircle(size: IconSize.sm);

  @override
  GlossDoc decodeDoc(String json) => decodeGlossBubbleStyleDoc(json);

  @override
  String encodeDoc(GlossDoc doc) =>
      encodeGlossBubbleStyleDoc(doc as GlossBubbleStyleDoc);

  @override
  GlossDoc newBlank() => buildDefaultGlossBubbleStyle();

  @override
  bool looksLike(Object? decoded) => looksLikeBubbleStyleDoc(decoded);

  @override
  String get codeShapeError =>
      'That is not a bubble-style document: it needs "schemaVersion" plus '
      'bubble keys such as "wordWrapChars", "maxAliveMs" or "motion".';

  @override
  String get defaultDocumentName => 'new-bubble-style';

  @override
  List<HuiIssue> validate(DocumentStateView state) {
    final GlossDoc? doc = state.glossDoc;
    if (doc is! GlossBubbleStyleDoc) return const <HuiIssue>[];
    return validateBubbleStyleDoc(doc);
  }

  @override
  List<DocumentTemplateSection>
  get templateSections => <DocumentTemplateSection>[
    DocumentTemplateSection(
      templates: <DocumentTemplate>[
        DocumentTemplate(
          id: 'bubble-default',
          name: 'Default style',
          description:
              'The shipped default: gray prefix, one block above the eyes, '
              '32-visible-character wrap, and the legacy fly-away curve '
              'authored as an expression, with one white shine band crossing '
              'the complete wrapped message twice. Exactly what '
              'plugins/Gloss/bubbles/default.json starts with, and the file '
              'name "default" is the fallback id.',
          isBlank: true,
          create: (EditorStore store) => store.newGlossDocument(
            this,
            name: 'default',
            from: buildDefaultGlossBubbleStyle(),
          ),
        ),
        DocumentTemplate(
          id: 'bubble-showcase',
          name: 'VIP overworld',
          description:
              'A formatted, animated, fading arc that auto-applies to '
              'a typed world-and-group condition at priority 10, with a '
              'wide pink shimmer sweeping the whole wrapped block.',
          create: (EditorStore store) => store.newGlossDocument(
            this,
            name: 'vip',
            from: buildShowcaseGlossBubbleStyle(),
          ),
        ),
      ],
    ),
  ];
}
