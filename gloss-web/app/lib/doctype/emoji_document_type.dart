library;

import 'package:arcane_ui/arcane_ui.dart'
    show ArcaneGlyph, ArcaneIcon, IconSize;
import 'package:gloss_editor/l10n/hui_localizations.dart';

import '../config/gloss_templates.dart';
import '../logic/emoji_validation.dart';
import '../logic/validation.dart' show HuiIssue;
import '../model/model.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import 'document_type.dart';
import 'gloss_document_type.dart';

/// The Gloss chat emoji document (`EmojiDoc.java`). Kind slug `emoji` — one
/// emoji per file under `plugins/Gloss/emoji/`, the file name naming the chat
/// token `:<id>:`.
final class EmojiDocumentType extends GlossDocumentTypeAdapter {
  const EmojiDocumentType();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.emoji;

  @override
  String get noun => huiText('emoji');

  @override
  String get pluralLabel => huiText('Emoji');

  @override
  int get tabOrder => 80;

  @override
  String? get syncWireKind => 'emoji';

  @override
  ArcaneGlyph railIcon() => ArcaneIcon.smile(size: IconSize.sm);

  @override
  GlossDoc decodeDoc(String json) => decodeGlossEmojiDoc(json);

  @override
  String encodeDoc(GlossDoc doc) => encodeGlossEmojiDoc(doc as GlossEmojiDoc);

  @override
  GlossDoc newBlank() => buildBlankGlossEmoji();

  @override
  bool looksLike(Object? decoded) => looksLikeEmojiDoc(decoded);

  @override
  String get codeShapeError =>
      'That is not an emoji document: it needs "schemaVersion" plus an '
      '"emoji" value (a glyph or U+XXXX; escapes).';

  @override
  String get defaultDocumentName => 'new-emoji';

  @override
  List<HuiIssue> validate(DocumentStateView state) {
    final GlossDoc? doc = state.glossDoc;
    if (doc is! GlossEmojiDoc) return const <HuiIssue>[];
    return validateEmojiDoc(doc);
  }

  @override
  List<DocumentTemplateSection> get templateSections =>
      <DocumentTemplateSection>[
        DocumentTemplateSection(
          templates: <DocumentTemplate>[
            DocumentTemplate(
              id: 'emoji-heart',
              name: 'Shipped heart',
              description:
                  'The heart that Gloss ships: U+2764; with the <3 trigger. '
                  'No other default has a trigger.',
              create: (EditorStore store) => store.newGlossDocument(
                this,
                name: 'heart',
                from: buildHeartGlossEmoji(),
              ),
            ),
          ],
        ),
      ];
}
