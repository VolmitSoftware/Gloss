library;

import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart'
    show ArcaneGlyph, ArcaneIcon, IconSize;
import 'package:gloss_editor/l10n/hui_localizations.dart';

import '../config/defaults.dart';
import '../config/preview_templates.dart';
import '../logic/preview_doc_validation.dart';
import '../logic/validation.dart' show HuiIssue;
import '../model/model.dart';
import '../services/showcase_randomizer.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import 'document_type.dart';
import 'unread_reason.dart';

/// The pixel-space container-preview card document.
final class ContainerPreviewDocumentType extends DocumentTypeAdapter {
  const ContainerPreviewDocumentType();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.containerPreview;

  @override
  bool get plays => true;

  @override
  String get noun => huiText('preview');

  @override
  String get pluralLabel => huiText('Previews');

  @override
  int get tabOrder => 20;

  @override
  bool get hasRuntimeId => true;

  @override
  bool get transferable => true;

  @override
  bool get undoable => true;

  @override
  String? get syncWireKind => 'container-preview';

  @override
  ArcaneGlyph railIcon() => ArcaneIcon.archive(size: IconSize.sm);

  @override
  void createNew(EditorStore store, {String? folderId, String? runtimeId}) =>
      store.newPreviewDocument(
        name: huiText('New preview'),
        runtimeId: runtimeId ?? 'new-preview',
        folderId: folderId,
      );

  @override
  AdoptedDocument adopt(WorkspaceDoc doc) {
    final String editorId = sanitizeMenuId(doc.runtimeId!);
    try {
      return AdoptedDocument(
        editorId: editorId,
        model: decodeHuiPreviewDoc(doc.json),
      );
    } catch (error) {
      return AdoptedDocument(
        editorId: editorId,
        model: HuiPreviewDoc(),
        unread: UnreadReason.of(error, doc.json),
      );
    }
  }

  @override
  Object decodeSnapshot(String snapshot) => decodeHuiPreviewDoc(snapshot);

  @override
  String snapshot(DocumentStateView state) =>
      encodeHuiPreviewDoc(state.previewDoc!);

  @override
  String exportJson(DocumentStateView state) => snapshot(state);

  @override
  List<HuiIssue> validate(DocumentStateView state) {
    final HuiPreviewDoc? doc = state.previewDoc;
    if (doc == null) return const <HuiIssue>[];
    return validatePreviewDoc(
      doc,
      knownMaterials: state.catalogs.loaded
          ? state.catalogs.materialKeys
          : null,
    );
  }

  @override
  MenuRenameRewrite rewriteForMenuRename(
    WorkspaceDoc doc,
    String previous,
    String next,
  ) => MenuRenameRewrite.none;

  @override
  List<DocumentTemplateSection> get templateSections =>
      <DocumentTemplateSection>[
        DocumentTemplateSection(
          title: 'On the server',
          templates: _templates(inGame: true),
        ),
        DocumentTemplateSection(
          title: 'Starters',
          templates: _templates(inGame: false),
        ),
      ];

  List<DocumentTemplate> _templates({
    required bool inGame,
  }) => <DocumentTemplate>[
    if (!inGame)
      DocumentTemplate(
        id: 'all-elements',
        name: 'Furnace expression lab',
        description:
            'A working furnace, blast-furnace, and smoker card demonstrating '
            'live timers, inventory functions, variants, repeat, math, '
            'localization, and animated color expressions.',
        create: (EditorStore store) => store.createDocumentFromPreview(
          'all-elements',
          buildRandomPreviewFurnaceLab(math.Random(20260819)),
        ),
      ),
    for (final HuiPreviewTemplate template in huiPreviewTemplates)
      if (template.inGame == inGame)
        DocumentTemplate(
          id: template.id,
          name: template.name,
          description: template.description,
          detail: template.detail,
          create: (EditorStore store) =>
              store.createDocumentFromPreview(template.id, template.build()),
        ),
  ];
}
