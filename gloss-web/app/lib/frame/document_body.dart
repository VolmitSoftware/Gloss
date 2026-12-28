import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../code/code_view.dart';
import '../commands/commands.dart' show viewLabel;
import '../l10n/hui_localizations.dart';
import '../property/property_context.dart';
import '../property/property_page.dart';
import '../property/specs.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../session/watch.dart';
import '../state/editor_store.dart';
import '../world/page/world_page.dart';
import 'document_header.dart';
import 'empty_editor.dart';
import 'stage_view.dart';

/// The middle of the editor: the open document in the chosen tab.
class DocumentBody extends StatelessWidget {
  const DocumentBody({super.key});

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return WatchOpen<(String?, EditorView, String?, bool)>(
      pick: (EditorSession session, OpenWorkspace open) =>
          session.ui.inWorld && !open.workspace.isEmpty
          // What is picked in the World changes nothing around it.
          ? ('', EditorView.visual, null, true)
          : (
              open.workspace.activeId,
              open.store.view,
              session.ui.sideCovers ? session.ui.frontPage : null,
              false,
            ),
      builder:
          (
            BuildContext context,
            OpenWorkspace open,
            (String?, EditorView, String?, bool) seen,
          ) {
            final (
              String? document,
              EditorView view,
              String? front,
              bool inWorld,
            ) = seen;
            if (inWorld) return WorldPage(open);
            if (document == null) return const EmptyEditor();
            final DockPage? page = front == null
                ? null
                : pageOf(session.spec, front);
            return StyledBox(
              styles: const <BoxStyle>[column],
              children: <Widget>[
                const DocumentHeader(),
                WorkTabPanel(
                  tabs: DocumentHeader.tabsId,
                  label: page?.label.text ?? viewLabel(view),
                  child: WorkFade(
                    show: (document, view, page?.id),
                    fills: true,
                    child: page == null ? _tab(view) : dockPageView(page),
                  ),
                ),
              ],
            );
          },
      closed: WorkLoading(huiText('Loading')),
    );
  }

  static Widget _tab(EditorView view) => switch (view) {
    EditorView.visual => const StageView.stage(),
    EditorView.properties => const PropertyPage(maxWidth: 760),
    EditorView.preview => const StageView.play(),
    EditorView.code => const CodeView(),
  };
}

/// A column that fills what is left and lets only its parts scroll.
const BoxStyle column = BoxStyle(
  display: BoxDisplay.flex,
  direction: FlexDirection.column,
  grow: 1,
  minWidth: Length.zero,
  minHeight: Length.zero,
);

/// The page [id] of the dock, wherever the kind has it.
DockPage? pageOf(KindSpec? spec, String id) {
  if (spec == null) return null;
  if (spec.playPage case final DockPage play when play.id == id) return play;
  for (final DockPage page in spec.dockPages) {
    if (page.id == id) return page;
  }
  return null;
}

Widget dockPageView(DockPage page) => StageView(
  (KindSpec _, PropertyContext context) => page.build(context),
  key: ValueKey<String>('page-${page.id}'),
);
