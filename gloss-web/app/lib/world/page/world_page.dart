import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../frame/document_body.dart' show column;
import '../../frame/dock_title.dart';
import '../../frame/document_header.dart';
import '../../frame/document_words.dart' show kindAndTitle;
import '../../frame/reading_order.dart';
import '../../frame/tool.dart';
import '../../l10n/hui_localizations.dart';
import '../../session/editor_scope.dart';
import '../../session/editor_session.dart';
import '../../session/editor_ui.dart';
import '../../session/open_workspace.dart';
import '../../session/watch.dart';
import '../../state/notifier.dart';
import '../../state/workspace.dart';
import '../world_play.dart';
import '../world_visit.dart';
import 'world_dock.dart';
import 'world_list.dart' show ExampleOffer;
import 'world_picture.dart';

/// All documents of the workspace at once, in one meadow. What the dock has
/// beside it is a second tab here where the window has no room for a dock.
class WorldPage extends StatefulWidget {
  const WorldPage(this.open, {super.key});

  final OpenWorkspace open;

  static const String tabsId = 'world';

  @override
  State<WorldPage> createState() => _WorldPageState();
}

class _WorldPageState extends State<WorldPage> {
  EditorSession? _session;
  late WorldVisit _visit;
  late WorldPlay _play;

  @override
  void dispose() {
    final EditorSession? session = _session;
    if (session == null) return;
    session.playback.moves(this, false);
    if (identical(_visit.play, _play)) _visit.leave();
  }

  void _enter(EditorSession session) {
    _session = session;
    _visit = WorldVisit.of(session);
    _play = _visit.enter(widget.open);
    PageWindow.of(context).afterBuild(() {
      if (!mounted) return;
      _visit.arrive();
      // The list goes on beside a picture that a phone does not show.
      session.playback.moves(this, true);
    });
  }

  Widget get _picture => WorldPicturePane(
    _play,
    leads: true,
    over: _offer,
    said: () => switch (_pickOf(_session!)) {
      final WorkspaceDoc document => kindAndTitle(document),
      null => null,
    },
  );

  Widget? _offer() {
    final EditorSession session = _session!;
    if (ExampleOffer.of(session, _play.rows) != ExampleOffer.picture) {
      return null;
    }
    return StyledBox(
      styles: const <BoxStyle>[_middle],
      children: <Widget>[
        Button.primary(
          label: huiText('Open the example set'),
          onPressed: session.documents.openExamples,
        ),
      ],
    );
  }

  static const BoxStyle _middle = BoxStyle(
    position: BoxPosition.absolute,
    left: Length.zero,
    right: Length.zero,
    top: Length.percent(62),
    layer: 1,
    width: Length.fitContent,
    margin: Insets.symmetric(horizontal: Length.auto),
  );

  @override
  Widget build(BuildContext context) {
    if (_session == null) _enter(EditorScope.of(context));
    final EditorSession session = _session!;
    final EditorUi ui = session.ui;
    return Watch<(bool, bool, bool, String?)>(
      on: <Listenable>[session, ui, widget.open.workspace],
      pick: () => (
        ui.sideCovers,
        ui.sideCovers && ui.frontPage != null,
        ui.dockShown,
        _pickOf(session)?.title,
      ),
      builder: (BuildContext context, (bool, bool, bool, String?) seen) {
        final (bool narrow, bool listed, bool _, String? pick) = seen;
        final String beside = pick ?? huiText('What you see');
        return StyledBox(
          styles: const <BoxStyle>[column],
          children: <Widget>[
            WorkBar.header(
              middle: narrow
                  ? WorkTabs<bool>(
                      id: WorldPage.tabsId,
                      label: huiText('View'),
                      selected: listed,
                      onSelected: (bool list) =>
                          ui.frontPage = list ? EditorUi.propertiesPage : null,
                      tabs: <WorkTab<bool>>[
                        WorkTab<bool>(false, huiText('World')),
                        WorkTab<bool>(true, beside),
                      ],
                    )
                  : DockTitle(huiText('World')),
              end: <Widget>[
                if (!narrow)
                  WorkToolButton(
                    toolOf(
                      session,
                      'view.dock',
                      buttonId: DocumentHeader.dockButton,
                      label: session.dockText,
                      icon: dockIcon(session),
                    ),
                  ),
              ],
            ),
            if (narrow)
              WorkTabPanel(
                tabs: WorldPage.tabsId,
                label: listed ? beside : huiText('World'),
                child: WorkFade(
                  show: listed,
                  fills: true,
                  child: listed ? const WorldDock() : _picture,
                ),
              )
            else
              _picture,
          ],
        );
      },
    );
  }

  static WorkspaceDoc? _pickOf(EditorSession session) =>
      switch (session.ui.worldPick) {
        final String id => session.open?.workspace.byId(id),
        null => null,
      };
}
