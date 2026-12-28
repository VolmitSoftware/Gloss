library;

import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart'
    show ArcaneGlyph, ArcaneIcon, IconSize;
import 'package:gloss_editor/l10n/hui_localizations.dart';

import '../config/defaults.dart';
import '../config/templates.dart';
import '../logic/canvas_scene.dart';
import '../logic/validation.dart';
import '../model/model.dart';
import '../services/showcase_randomizer.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import 'document_type.dart';
import 'unread_reason.dart';

/// The menu: the kind with all four views.
final class MenuDocumentType extends DocumentTypeAdapter {
  const MenuDocumentType();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.menu;

  @override
  bool get plays => true;

  @override
  String get noun => huiText('menu');

  @override
  String get pluralLabel => huiText('Menus');

  @override
  int get tabOrder => 10;

  @override
  bool get hasRuntimeId => true;

  @override
  bool get transferable => true;

  @override
  bool get undoable => true;

  @override
  String? get syncWireKind => 'menu';

  @override
  ArcaneGlyph railIcon() => ArcaneIcon.fileBraces(size: IconSize.sm);

  @override
  ArcaneGlyph createIcon() => ArcaneIcon.filePlus(size: IconSize.sm);

  @override
  void createNew(EditorStore store, {String? folderId, String? runtimeId}) =>
      store.newDocument(
        name: huiText('New menu'),
        // The file has the same name in every language.
        runtimeId: runtimeId ?? 'new-menu',
        folderId: folderId,
      );

  @override
  AdoptedDocument adopt(WorkspaceDoc doc) {
    final String editorId = sanitizeMenuId(doc.runtimeId!);
    try {
      return AdoptedDocument(
        editorId: editorId,
        model: decodeHuiMenu(doc.json),
      );
    } catch (error) {
      return AdoptedDocument(
        editorId: editorId,
        model: createDefaultMenu(),
        unread: UnreadReason.of(error, doc.json),
      );
    }
  }

  @override
  Object decodeSnapshot(String snapshot) => decodeHuiMenu(snapshot);

  @override
  String snapshot(DocumentStateView state) => encodeHuiMenu(state.menu);

  @override
  String exportJson(DocumentStateView state) => snapshot(state);

  @override
  List<HuiIssue> validate(DocumentStateView state) {
    final CanvasScene scene = state.resolveValidationScene();
    return validateHuiMenu(
      state.menu,
      knownImagePaths: state.images?.paths,
      knownMaterials: state.catalogs.loaded
          ? state.catalogs.materialKeys
          : null,
      knownSounds: state.catalogs.loaded ? state.catalogs.soundKeys : null,
      customItems: state.catalogs.customItems,
      overlaps: scene.overlaps,
    );
  }

  @override
  MenuRenameRewrite rewriteForMenuRename(
    WorkspaceDoc doc,
    String previous,
    String next,
  ) {
    final HuiMenu menu;
    try {
      menu = decodeHuiMenu(doc.json);
    } catch (_) {
      return MenuRenameRewrite(
        failureResolver: () => huiText(
          'Cannot safely rename while menu "{id}" is unreadable.',
          <String, Object?>{'id': doc.runtimeId},
        ),
      );
    }
    final int changed = _rewriteNavigationTargets(menu, previous, next);
    if (changed == 0) return MenuRenameRewrite.none;
    return MenuRenameRewrite(
      json: encodeHuiMenu(menu),
      navigationLinks: changed,
    );
  }

  int _rewriteNavigationTargets(HuiMenu menu, String previous, String next) {
    int changed = 0;
    for (final HuiComponent component in <HuiComponent>[
      ...menu.components,
      for (final HuiMenuVariant variant in menu.variants) ...variant.components,
    ]) {
      final List<List<HuiAction>> branches = switch (component.data) {
        final HuiButtonData button => <List<HuiAction>>[button.actions],
        final HuiToggleData toggle => <List<HuiAction>>[
          toggle.trueActions,
          toggle.falseActions,
        ],
        HuiDecorationData() ||
        HuiRuntimeComponentData() => const <List<HuiAction>>[],
      };
      for (final List<HuiAction> actions in branches) {
        for (final HuiAction action in actions) {
          if (action is HuiNavigateAction && action.target == previous) {
            action.target = next;
            changed++;
          }
        }
      }
    }
    return changed;
  }

  @override
  List<DocumentTemplateSection> get templateSections =>
      <DocumentTemplateSection>[
        DocumentTemplateSection(
          templates: <DocumentTemplate>[
            DocumentTemplate(
              id: 'feature-gallery',
              name: 'Everything showcase',
              description:
                  'A complete editable menu with every component type, all '
                  'six action types, click triggers, custom hitboxes, styled '
                  'icons, resizing, and live placeholders.',
              create: (EditorStore store) => store.createDocumentFromMenu(
                'feature-gallery',
                buildRandomMenuShowcase(store, math.Random(20260819)),
              ),
            ),
            for (final HuiTemplate template in huiTemplates)
              DocumentTemplate(
                id: template.id,
                name: template.name,
                description: template.description,
                detail: template.detail,
                create: (EditorStore store) =>
                    store.createDocumentFromMenu(template.id, template.build()),
              ),
          ],
        ),
      ];
}
