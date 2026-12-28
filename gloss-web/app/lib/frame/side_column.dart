import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../l10n/hui_localizations.dart';
import '../library/changes_view.dart';
import '../library/contents_view.dart';
import '../library/library_view.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/editor_ui.dart';
import '../session/open_workspace.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import 'document_body.dart' show column;

/// The column at the start: Library, Contents and, for a server, Changes.
class SideColumn extends StatelessWidget {
  const SideColumn({super.key});

  static const String tabsId = 'side';

  static String labelOf(SideTab tab) => switch (tab) {
    SideTab.library => huiText('Library'),
    SideTab.contents => huiText('Contents'),
    SideTab.changes => huiText('Changes'),
  };

  @override
  Widget build(BuildContext context) {
    final EditorUi ui = EditorScope.of(context).ui;
    return WatchOpen<(SideTab, bool, int)>(
      also: (EditorSession session, OpenWorkspace open) => <Listenable>[
        session.attention,
        ?open.sync,
      ],
      pick: (EditorSession _, OpenWorkspace open) =>
          (ui.side, open.isServer, open.sync?.choiceCount ?? 0),
      builder:
          (BuildContext context, OpenWorkspace _, (SideTab, bool, int) seen) {
            final (SideTab tab, bool server, int choices) = seen;
            return StyledBox(
              styles: const <BoxStyle>[column],
              children: <Widget>[
                WorkBar.header(
                  middle: WorkTabs<SideTab>(
                    id: tabsId,
                    fills: true,
                    label: huiText('Lists'),
                    selected: tab,
                    onSelected: ui.showTab,
                    tabs: <WorkTab<SideTab>>[
                      for (final SideTab each in SideTab.values)
                        if (server || each != SideTab.changes)
                          WorkTab<SideTab>(
                            each,
                            labelOf(each),
                            mark: each == SideTab.changes && choices > 0
                                ? WorkCount(
                                    choices,
                                    tone: WorkTone.warning,
                                    label: huiPlural(
                                      'attention.choices',
                                      choices,
                                      oneEnglish:
                                          '{count} document needs a choice.',
                                      otherEnglish:
                                          '{count} documents need a choice.',
                                    ),
                                  )
                                : null,
                          ),
                    ],
                  ),
                ),
                WorkTabPanel(
                  tabs: tabsId,
                  label: labelOf(tab),
                  child: WorkFade(
                    show: tab,
                    fills: true,
                    child: switch (tab) {
                      SideTab.library => const LibraryView(),
                      SideTab.contents => const ContentsView(),
                      SideTab.changes => const ChangesView(),
                    },
                  ),
                ),
              ],
            );
          },
    );
  }
}
