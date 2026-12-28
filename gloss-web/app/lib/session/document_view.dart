import '../doctype/doctype.dart';
import '../frame/places.dart';
import '../kinds/kinds.dart';
import '../l10n/hui_localizations.dart';
import '../property/json_path.dart';
import '../property/page_rows.dart';
import '../property/part_tree.dart';
import '../property/property_context.dart';
import '../property/specs.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import 'editor_session.dart';
import 'editor_ui.dart';
import 'open_workspace.dart';

/// What stands beside the tab in the middle.
enum DockContent { properties, stage, play, world }

/// How the open document is shown: its parts, the tab in the middle and what
/// the dock has beside it.
extension DocumentView on EditorSession {
  /// The description of the kind of the open document.
  KindSpec? get spec {
    final EditorStore? store = open?.store;
    return store == null || !store.hasActiveDocument
        ? null
        : specOf(store.docType.kind);
  }

  /// Whether what is done with the open document has it before its eyes: alone,
  /// or picked in the World.
  bool get showsDocument =>
      (open?.store.hasActiveDocument ?? false) &&
      (!ui.inWorld || ui.worldPick != null);

  /// The parts of the open document, as they are now.
  PartTree? get parts {
    final OpenWorkspace? open = this.open;
    final KindSpec? spec = this.spec;
    return open == null || spec == null
        ? null
        : PartTree(spec, PartContext.document(this, open));
  }

  /// The part that Properties shows and the stage marks.
  OpenPart? get openPart => parts?.resolve(ui.part);

  /// Null while there is nothing to put beside the middle. Of a file that
  /// cannot be read there is only the text.
  DockContent? get dockContent {
    final EditorStore? store = open?.store;
    if (store != null && ui.inWorld) {
      return store.workspace.isEmpty
          ? null
          : ui.worldPick == null || store.unread != null
          ? DockContent.world
          : DockContent.properties;
    }
    if (store == null || !store.hasActiveDocument || store.unread != null) {
      return null;
    }
    return switch (store.view) {
      EditorView.visual => DockContent.properties,
      EditorView.properties || EditorView.code => DockContent.stage,
      EditorView.preview => spec?.playPage == null ? null : DockContent.play,
    };
  }

  bool get hasDock => dockContent != null;

  /// How much room the middle has, as the panes were last left.
  double get middleWidth {
    double width = ui.viewport;
    if (!ui.sideCovers && ui.panes.sideOpen) width -= ui.panes.sideWidth;
    if (!ui.dockCovers && ui.panes.dockOpen && hasDock) {
      width -= ui.panes.dockWidth;
    }
    return width;
  }

  /// The context of the whole open document, with the open part as its
  /// `part`. Stages and the pages of a kind are drawn for it.
  PartContext? get stageContext {
    final OpenWorkspace? open = this.open;
    if (open == null || !open.store.hasActiveDocument) return null;
    return PartContext.document(
      this,
      open,
    ).at(JsonPath.document, part: openPart?.ref);
  }

  /// The text of the button that folds the dock.
  String get dockText {
    final bool shown = ui.dockShown;
    return switch (dockContent) {
      DockContent.stage =>
        shown ? huiText('Hide stage') : huiText('Show stage'),
      DockContent.play || DockContent.world =>
        shown ? huiText('Hide panel') : huiText('Show panel'),
      _ => shown ? huiText('Hide properties') : huiText('Show properties'),
    };
  }

  /// Shows the tab [view]. A tab that the kind does not have changes nothing.
  void showView(EditorView view) {
    final EditorStore? store = open?.store;
    if (store == null || !store.supportsView(view)) return;
    ui.frontPage = null;
    store.view = view;
    leaveWorld();
    catchFocus(Places.middle);
  }

  /// Shows the setting [path] of the open document as text.
  void showInCode(JsonPath path) {
    showView(EditorView.code);
    ui.openPart(ui.part, reveal: path);
  }

  /// Shows the file with the presets as text, because one that cannot be read
  /// has no settings.
  void openPresets() {
    final OpenWorkspace? open = this.open;
    for (final WorkspaceDoc document
        in open?.workspace.docs ?? const <WorkspaceDoc>[]) {
      if (document.kind != DocumentTypes.presets.kind) continue;
      open!.store.openDocument(document.id);
      showView(EditorView.code);
      return;
    }
  }

  /// Opens [part] where it can be changed: in the dock beside the stage, or
  /// in the tab Properties where there is no dock.
  void editPart(PartRef part) {
    ui.openPart(part);
    if (dockContent == DockContent.properties && !ui.sideCovers) {
      ui
        ..dockPage = EditorUi.propertiesPage
        ..showDock(true);
    } else {
      showView(EditorView.properties);
    }
  }

  /// Opens [part] with the caret in its name, and goes [back] with Enter and
  /// Escape. A part whose name nothing shows stays as it is.
  void editName(OpenPart part, {required void Function() back}) {
    final String? field = PageRows.nameOf(part)?.field;
    if (field == null) return;
    editPart(part.ref);
    ui
      ..openPart(part.ref, reveal: part.context.root)
      ..wayBack.open(back);
    focus(field);
  }
}
