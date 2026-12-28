import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../l10n/hui_localizations.dart';
import '../property/property_context.dart';
import '../property/property_page.dart';
import '../property/specs.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/editor_ui.dart';
import '../session/open_workspace.dart';
import '../session/watch.dart';
import '../world/page/world_dock.dart';
import 'dock_title.dart';
import 'document_body.dart';
import 'stage_view.dart';

/// The column at the end: what the tab in the middle does not show.
class Dock extends StatelessWidget {
  const Dock({super.key});

  static const String tabsId = 'dock';

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return WatchOpen<(String?, DockContent?, String)>(
      pick: (EditorSession session, OpenWorkspace open) =>
          (open.workspace.activeId, session.dockContent, session.ui.dockPage),
      builder:
          (
            BuildContext context,
            OpenWorkspace open,
            (String?, DockContent?, String) seen,
          ) {
            final (String? document, DockContent? content, String page) = seen;
            final KindSpec? spec = session.spec;
            if (document == null || content == null || spec == null) {
              return const SizedBox.shrink();
            }
            return switch (content) {
              DockContent.world => const WorldDock(),
              DockContent.properties when session.ui.inWorld =>
                const WorldDock(),
              DockContent.stage => WorkFade(
                show: (document, content),
                fills: true,
                child: const StageView.stage(),
              ),
              DockContent.play => _single(document, spec.playPage!),
              DockContent.properties when spec.dockPages.isEmpty => WorkFade(
                show: (document, content),
                fills: true,
                child: const PropertyPage(titled: true),
              ),
              DockContent.properties => _paged(
                session.ui,
                document,
                spec,
                page,
              ),
            };
          },
    );
  }

  /// One page with its name on top.
  static Widget _single(String document, DockPage page) => WorkFade(
    show: (document, page.id),
    fills: true,
    child: StyledBox(
      styles: const <BoxStyle>[column],
      children: <Widget>[
        WorkBar.header(
          middle: DockTitle(page.label.text),
          end: <Widget>[if (page.tools != null) _tools(page)],
        ),
        dockPageView(page),
      ],
    ),
  );

  /// Properties and the pages that the kind has beside it, as tabs.
  static Widget _paged(
    EditorUi ui,
    String document,
    KindSpec spec,
    String chosen,
  ) {
    final DockPage? page = pageOf(spec, chosen);
    return StyledBox(
      styles: const <BoxStyle>[column],
      children: <Widget>[
        WorkBar.header(
          middle: WorkTabs<String>(
            id: tabsId,
            label: huiText('Panel'),
            selected: page?.id ?? EditorUi.propertiesPage,
            onSelected: (String id) => ui.dockPage = id,
            tabs: <WorkTab<String>>[
              WorkTab<String>(EditorUi.propertiesPage, huiText('Properties')),
              for (final DockPage each in spec.dockPages)
                WorkTab<String>(each.id, each.label.text),
            ],
          ),
          end: <Widget>[if (page?.tools != null) _tools(page!)],
        ),
        WorkTabPanel(
          tabs: tabsId,
          label: page?.label.text ?? huiText('Properties'),
          child: WorkFade(
            show: (document, page?.id),
            fills: true,
            child: page == null ? const PropertyPage() : dockPageView(page),
          ),
        ),
      ],
    );
  }

  static Widget _tools(DockPage page) => StageView(
    (KindSpec _, PropertyContext context) => page.tools!(context),
    key: ValueKey<String>('tools-${page.id}'),
  );
}
