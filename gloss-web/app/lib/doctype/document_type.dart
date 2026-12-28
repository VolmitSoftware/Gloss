/// Per-kind document behavior behind [EditorStore]'s generic lifecycle.
///
/// [WorkspaceDocKind] stays the identity enum, but everything a kind DOES —
/// codec, validation, views, capabilities, templates, creation — lives on its
/// [DocumentTypeAdapter]. Adding a document kind means one enum value plus one
/// adapter registered in [DocumentTypeRegistry]; consumers go through the
/// registry instead of switching on the enum, which `doctype_guard_test.dart`
/// enforces by failing on new `WorkspaceDocKind.` references outside this
/// directory.
///
/// How a kind is shown is not in here: the stages and settings of a kind are
/// described below `lib/kinds/`.
library;

import 'package:arcane_ui/arcane_ui.dart' show ArcaneGlyph;

import '../host/chat_filters.dart';
import '../logic/canvas_scene.dart';
import '../logic/document_presets.dart';
import '../logic/gloss_text.dart'
    show GlossAnimationResolver, GlossEmojiResolver;
import '../logic/validation.dart' show HuiIssue;
import '../model/model.dart';
import '../services/catalogs.dart';
import '../services/image_library.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import '../state/workspace_panel.dart';
import 'unread_reason.dart';

/// Read-only view of the document state an adapter operates on.
///
/// [EditorStore] implements this. Adapters never see the store's private
/// fields; the store hands itself in wherever per-kind work needs the live
/// document.
abstract interface class DocumentStateView {
  WorkspacePanelData? get panelDoc;

  /// The menu slot. Always a valid [HuiMenu], but only the live document
  /// while the menu kind is active.
  HuiMenu get menu;

  /// The container-preview slot, or null while another kind is active.
  HuiPreviewDoc? get previewDoc;

  /// The Gloss document slot (hologram, animation or scoreboard model), or
  /// null while another kind is active.
  GlossDoc? get glossDoc;

  /// The workspace's animation documents, for text-pipeline rendering and
  /// reference validation.
  GlossAnimationResolver get workspaceAnimations;

  /// The emoji available to text rendering: the shipped catalog with the
  /// workspace's emoji documents layered over it by id.
  GlossEmojiResolver get workspaceEmoji;

  HuiCatalogs get catalogs;

  ImageLibrary? get images;

  /// The filter engine that checks patterns of channels and behaviors.
  ChatFilters get filters;

  /// Resolves the validation-scale canvas scene for the menu slot and caches
  /// it for overlap reporting — the store memoizes text and image decoding
  /// behind this call.
  CanvasScene resolveValidationScene();
}

/// The result of decoding a stored workspace document for adoption.
final class AdoptedDocument {
  const AdoptedDocument({required this.editorId, this.model, this.unread});

  /// The per-kind model to install, or null for kinds with no in-store model.
  final Object? model;

  /// The id the editor works under: the sanitized runtime id for kinds that
  /// have one, the document title otherwise.
  final String editorId;

  /// Why the stored text could not be read, when [model] is a blank one that
  /// stands in for it.
  final UnreadReason? unread;
}

/// What one document contributes to a workspace-wide menu rename.
final class MenuRenameRewrite {
  const MenuRenameRewrite({
    this.json,
    this.navigationLinks = 0,
    this.panelRoots = 0,
    this.failureResolver,
  });

  static const MenuRenameRewrite none = MenuRenameRewrite();

  /// Replacement document JSON, or null when the document does not reference
  /// the renamed menu.
  final String? json;

  /// Rewritten navigation-action targets, for the rename summary.
  final int navigationLinks;

  /// Rewritten world-panel root references, for the rename summary.
  final int panelRoots;

  /// Aborts the whole rename with this message when the document could not be
  /// read safely.
  final String Function()? failureResolver;

  String? get failure => failureResolver?.call();
}

/// A named starter document offered by the templates dialog.
final class DocumentTemplate {
  const DocumentTemplate({
    required this.id,
    required this.name,
    required this.description,
    this.detail,
    this.isBlank = false,
    required this.create,
  });

  final String id;
  final String name;
  final String description;

  /// What it is made of, in two words.
  final String? detail;

  /// Whether a document of the kind starts like this anyway. Blank would make
  /// the same one and is not offered beside it.
  final bool isBlank;

  /// Creates a fresh workspace document from this template and adopts it.
  final void Function(EditorStore store) create;
}

/// One heading-plus-grid section of a kind's template tab.
final class DocumentTemplateSection {
  const DocumentTemplateSection({this.title, required this.templates});

  /// Section heading, or null for a kind with a single unlabelled grid.
  final String? title;
  final List<DocumentTemplate> templates;
}

/// Everything one [WorkspaceDocKind] knows how to do.
abstract class DocumentTypeAdapter {
  const DocumentTypeAdapter();

  WorkspaceDocKind get kind;

  /// Lowercase noun for user-facing messages ('menu', 'preview', 'flow map').
  String get noun;

  /// Plural, title-case name of the kind, for the top bar's mode tabs and the
  /// library's scoped headings ('Scoreboards').
  String get pluralLabel;

  /// Position in the mode tab strip and the library-rail create row. Spaced by
  /// tens so a new kind can land between two without renumbering the rest.
  int get tabOrder;

  /// Whether the server draws anything from this kind.
  bool get hasRuntimePreview => true;

  /// Whether the kind answers clicks in Play.
  bool get plays => false;

  bool supportsView(EditorView view) => switch (view) {
    EditorView.visual || EditorView.properties => true,
    EditorView.preview => plays,
    EditorView.code => transferable,
  };

  /// The tabs of this kind. The first one is where it opens.
  List<EditorView> get availableViews => <EditorView>[
    for (final EditorView view in EditorView.values)
      if (supportsView(view)) view,
  ];

  /// Whether documents of this kind carry a canonical runtime id.
  bool get hasRuntimeId;

  String? get fixedRuntimeId => null;

  /// Whether the document is runtime JSON that can be imported, exported and
  /// copied. Editor-only kinds are not.
  bool get transferable;

  /// Whether edits run through the store's snapshot-driven undo stack.
  bool get undoable;

  String? get syncWireKind;

  /// How a text of this kind stands in the world while the file has no style.
  HuiIconStyle get displayStyle => HuiIconStyle();

  /// The file the plugin keeps document [id] in, relative to its data folder,
  /// as `EditorSyncDocumentKind.path` writes it. A kind whose fixed id is its
  /// collection name is one file (names.json); presets, the only kind
  /// without a preset collection, is named by its wire kind.
  String? dataPath(String id) {
    final String? wireKind = syncWireKind;
    if (wireKind == null) return null;
    final String collection = DocumentPresets.collection(wireKind) ?? wireKind;
    if (fixedRuntimeId == collection) return '$collection.json';
    return '$collection/${fixedRuntimeId ?? id}.json';
  }

  /// Library-rail document icon.
  ArcaneGlyph railIcon();

  /// Library-rail create-button icon. Distinct from [railIcon] where the
  /// established chrome differs.
  ArcaneGlyph createIcon() => railIcon();

  /// Creates a fresh document of this kind in [folderId] and adopts it.
  /// A null folder places the document at the workspace root.
  /// [runtimeId] overrides the default id for kinds that have one.
  void createNew(EditorStore store, {String? folderId, String? runtimeId});

  /// Decodes [doc] for adoption. Never throws: an unreadable document comes
  /// back as a default replacement model with [AdoptedDocument.failure] set.
  AdoptedDocument adopt(WorkspaceDoc doc);

  String duplicateJson(WorkspaceDoc doc, Workspace workspace) => doc.json;

  /// Decodes one undo snapshot back into this kind's model. Throws
  /// [HuiFormatException] when the snapshot does not parse.
  Object decodeSnapshot(String snapshot);

  /// The active document encoded for undo snapshots and autosave.
  String snapshot(DocumentStateView state);

  /// The active document's runtime JSON for export, byte-preserved where the
  /// kind supports it. Throws [StateError] for non-[transferable] kinds.
  String exportJson(DocumentStateView state);

  /// Validation issues for the active document. Never throws.
  List<HuiIssue> validate(DocumentStateView state);

  /// What [doc] contributes to renaming menu [previous] to [next].
  MenuRenameRewrite rewriteForMenuRename(
    WorkspaceDoc doc,
    String previous,
    String next,
  );

  List<DocumentTemplateSection> get templateSections =>
      const <DocumentTemplateSection>[];
}
