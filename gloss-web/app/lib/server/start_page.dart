import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../attention/connection_words.dart';
import '../commands/key_handler.dart';
import '../dialogs/dialog_parts.dart';
import '../dialogs/settings_page.dart';
import '../frame/kit_words.dart';
import '../l10n/hui_localizations.dart';
import '../services/editor_sync_workspace.dart';
import '../services/image_library.dart';
import '../services/server/server_connection.dart';
import '../services/server/server_hub.dart';
import '../services/server/server_profiles.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../state/workspace.dart';
import '../state/workspace_route.dart';
import 'pair_block.dart';
import 'start_rows.dart';

/// The first screen: back to a workspace, pairing a server, or a new start in
/// this browser.
class StartPage extends StatefulWidget {
  const StartPage({super.key});

  static const String newDocumentId = 'start-new-document';

  @override
  State<StartPage> createState() => _StartPageState();
}

class _StartPageState extends State<StartPage> {
  /// Asks again for servers that did not answer, while the page is open.
  Timer? _again;
  ServerHub? _heard;
  bool _hasFocused = false;

  @override
  void didChangeDependencies() {
    final ServerHub hub = EditorScope.of(context).servers;
    if (identical(hub, _heard)) return;
    _leave();
    _heard = hub..addListener(_changed);
    // Asking tells the listeners, which are built just now.
    PageWindow.of(context).afterBuild(() {
      if (mounted) hub.probeServers();
    });
    _again = Timer.periodic(
      const Duration(seconds: 10),
      (Timer _) => hub.probeUnreachable(),
    );
  }

  @override
  void dispose() => _leave();

  void _leave() {
    _again?.cancel();
    _heard?.removeListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  LocalSummary _localOf(EditorSession session) {
    final Workspace? workspace = session.local;
    final ImageLibrary? images = session.localImages;
    return workspace == null || images == null
        ? const LocalSummary(documents: 0, hasWork: false)
        : LocalSummary(
            documents: workspace.docs.length,
            images: images.images.length,
            hasWork: !editorSyncIsSampleWorkspace(workspace, images),
          );
  }

  /// The first key goes on with what somebody did last.
  void _focusFirst(String id) {
    if (_hasFocused) return;
    _hasFocused = true;
    final PageWindow window = PageWindow.of(context);
    window.afterBuild(() {
      if (mounted && !window.hasFocus) window.focus(id);
    });
  }

  void _readAgain(EditorSession session) {
    session.servers
      ..reload()
      ..probeServers();
    if (session.servers.profiles.unreadable) {
      session.messages.warn(
        huiText('Could not read the saved servers'),
        slot: 'servers',
      );
    }
  }

  void _forgetList(EditorSession session) {
    final ServerHub hub = session.servers;
    final String? list = hub.profiles.removeList();
    hub.reload();
    if (list == null) return;
    session.messages.undoWhile(
      huiText('Forgot the saved servers'),
      () {
        hub.profiles.putBack(list);
        hub.reload();
      },
      on: hub,
      holds: () => hub.servers.isEmpty,
      slot: 'servers',
    );
  }

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    final bool unreadable = session.servers.profiles.unreadable;
    final LocalSummary local = _localOf(session);
    final List<ContinueRow> rows = continueRows(
      servers: session.servers.servers,
      local: local,
      tokenOf: session.servers.token,
      now: DateTime.now(),
    );
    final bool first = rows.isEmpty && !unreadable;
    _focusFirst(
      rows.isEmpty ? StartPage.newDocumentId : _ContinueList.idOf(rows.first),
    );
    final Widget pair = _Block(
      title: huiText('Pair a server'),
      padded: true,
      child: const PairBlock(),
    );
    final Widget browser = _Block(
      title: huiText('In this browser'),
      padded: true,
      child: _InBrowser(leads: first, isNew: !local.hasWork),
    );
    return WorkScroll(
      padding: 0,
      child: StyledBox(
        styles: const <BoxStyle>[_page],
        children: <Widget>[
          StyledBox(
            styles: const <BoxStyle>[_column, _wide],
            children: <Widget>[
              if (unreadable)
                _Block(
                  title: huiText('Servers'),
                  child: WorkEmpty.failed(
                    title: huiText('Could not read the saved servers'),
                    actions: <Widget>[
                      Button.outline(
                        label: huiText('Try again'),
                        size: ButtonSize.sm,
                        onPressed: () => _readAgain(session),
                      ),
                      Button.outline(
                        label: huiText('Forget servers'),
                        size: ButtonSize.sm,
                        onPressed: () => _forgetList(session),
                      ),
                    ],
                  ),
                ),
              if (rows.isNotEmpty)
                _Block(
                  title: huiText('Continue'),
                  child: _ContinueList(session, rows),
                ),
              if (first) browser else pair,
            ],
          ),
          StyledBox(
            styles: const <BoxStyle>[_column, _narrow],
            children: <Widget>[if (first) pair else browser],
          ),
        ],
      ),
    );
  }

  static const BoxStyle _page = BoxStyle(
    display: BoxDisplay.flex,
    justify: BoxAlign.center,
    align: BoxAlign.start,
    columnGap: Length.px(12),
    rowGap: Length.px(12),
    maxWidth: Length.px(1040),
    width: Length.percent(100),
    margin: Insets.only(left: Length.auto, right: Length.auto),
    padding: Insets.only(
      left: Length.px(12),
      right: Length.px(12),
      top: Length.px(48),
      bottom: Length.px(24),
    ),
    on: <BoxOn>[
      BoxOn(
        BoxWhen.atMost(900),
        BoxStyle(
          direction: FlexDirection.column,
          align: BoxAlign.stretch,
          padding: Insets.all(Length.px(12)),
        ),
      ),
    ],
  );
  static const BoxStyle _column = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(12),
    minWidth: Length.zero,
  );
  static const BoxStyle _wide = BoxStyle(grow: 1, basis: Length.zero);
  static const BoxStyle _narrow = BoxStyle(
    width: Length.px(320),
    shrink: 0,
    on: <BoxOn>[BoxOn(BoxWhen.atMost(900), BoxStyle(width: Length.auto))],
  );
}

/// A box of the start page under its title.
class _Block extends StatelessWidget {
  const _Block({required this.title, required this.child, this.padded = false});

  final String title;
  final Widget child;

  /// Whether the content needs room that rows bring themselves.
  final bool padded;

  static const BoxStyle _room = BoxStyle(
    padding: Insets.only(
      left: Length.px(8),
      right: Length.px(8),
      top: Length.px(2),
      bottom: Length.px(8),
    ),
    minWidth: Length.zero,
  );

  @override
  Widget build(BuildContext context) => WorkIsland(
    label: title,
    children: <Widget>[
      WorkHeading(title),
      padded
          ? StyledBox(
              styles: const <BoxStyle>[_room],
              children: <Widget>[child],
            )
          : child,
    ],
  );
}

class _InBrowser extends StatelessWidget {
  const _InBrowser({required this.leads, required this.isNew});

  /// Whether nothing was done here before, so that this is the way to start.
  final bool leads;

  /// Whether the workspace of this browser has nothing in it yet.
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    void newDocument() =>
        unawaited(session.openLocalAnd(session.dialogs.newDocument));
    final ArcaneGlyph icon = ArcaneIcon.filePlus(size: IconSize.sm);
    return DialogLine(
      wraps: true,
      children: <Widget>[
        if (leads)
          Button(
            id: StartPage.newDocumentId,
            label: huiText('New document'),
            icon: icon,
            size: ButtonSize.sm,
            onPressed: newDocument,
          )
        else
          Button.outline(
            id: StartPage.newDocumentId,
            label: huiText('New document'),
            icon: icon,
            size: ButtonSize.sm,
            onPressed: newDocument,
          ),
        if (isNew)
          Button.outline(
            label: huiText('Open the example set'),
            icon: ArcaneIcon.layers(size: IconSize.sm),
            size: ButtonSize.sm,
            onPressed: () =>
                unawaited(session.openLocalAnd(session.documents.openExamples)),
          ),
        Button.outline(
          label: huiText('Import'),
          icon: ArcaneIcon.fileInput(size: IconSize.sm),
          size: ButtonSize.sm,
          onPressed: () =>
              unawaited(session.openLocalAnd(session.dialogs.import)),
        ),
      ],
    );
  }
}

/// The paired servers and the workspace of this browser. A row is the link to
/// its workspace.
class _ContinueList extends StatelessWidget {
  const _ContinueList(this.session, this.rows);

  final EditorSession session;
  final List<ContinueRow> rows;

  static String idOf(ContinueRow row) => 'continue-${row.key}';

  @override
  Widget build(BuildContext context) => WorkList(
    label: huiText('Continue'),
    onKey: (KeyPress press, String _) => KeyCommands(session).letter(press),
    children: <Widget>[
      for (final (int index, ContinueRow row) in rows.indexed)
        _row(row, leads: index == 0),
    ],
  );

  WorkRow _row(ContinueRow row, {required bool leads}) {
    final ServerProfile? server = row.server;
    final (String, WorkTone)? state = server == null
        ? null
        : serverState(
            session.servers.status(server.id),
            paired: session.servers.hasToken(server.id),
          );
    return WorkRow(
      id: idOf(row),
      name: <String>[row.name, ?state?.$1, row.line].join(', '),
      leading: server == null
          ? ArcaneIcon.monitor(size: IconSize.sm)
          : ArcaneIcon.server(size: IconSize.sm),
      content: _RowWords(row, state),
      href: server == null ? '#/workspace' : serverWorkspaceHash(server.id),
      marks: <Widget>[WorkOnly.wide(child: _Open(leads: leads))],
      menu: server == null ? const <ArcaneMenuItem>[] : _menu(server),
      menuLabel: (_) => KitWords.menuOf(row.name),
      keepsTools: true,
    );
  }

  List<ArcaneMenuItem> _menu(ServerProfile server) {
    final ServerHub hub = session.servers;
    final bool ended =
        !hub.hasToken(server.id) ||
        hub.status(server.id).phase == ConnectionPhase.needsPairing;
    return <ArcaneMenuItem>[
      if (ended)
        MenuItemAction(
          label: huiText('Pair again'),
          icon: ArcaneIcon.link(size: IconSize.sm),
          onSelect: () => session.go(pairAgainHash(server.id)),
        ),
      MenuItemAction(
        label: huiText('Settings'),
        icon: ArcaneIcon.settings(size: IconSize.sm),
        onSelect: () =>
            session.dialogs.settings(SettingsPage.servers, server.id),
      ),
      MenuItemAction(
        label: huiText('Forget server'),
        icon: ArcaneIcon.trash2(size: IconSize.sm),
        onSelect: () => session.forgetServer(server.id),
      ),
    ];
  }
}

/// The name of a workspace, how its server stands and what it holds.
class _RowWords extends StatelessWidget {
  const _RowWords(this.row, this.state);

  final ContinueRow row;
  final (String, WorkTone)? state;

  static const BoxStyle _box = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(2),
    minWidth: Length.zero,
    padding: Insets.symmetric(vertical: Length.px(6)),
  );
  static const BoxStyle _name = BoxStyle(
    weight: 600,
    whiteSpace: WhiteSpace.nowrap,
    overflowX: BoxOverflow.hidden,
    ellipsis: true,
  );
  static const BoxStyle _facts = BoxStyle(
    display: BoxDisplay.flex,
    wrap: true,
    align: BoxAlign.center,
    columnGap: Length.px(12),
    rowGap: Length.px(2),
  );

  @override
  Widget build(BuildContext context) => StyledBox(
    tag: BoxTag.span,
    styles: const <BoxStyle>[_box],
    children: <Widget>[
      StyledBox.text(row.name, styles: const <BoxStyle>[_name]),
      StyledBox(
        tag: BoxTag.span,
        styles: const <BoxStyle>[_facts],
        children: <Widget>[
          if (state case (final String word, final WorkTone tone))
            QuietText(word, tone: tone),
          QuietText(row.line),
          if (row.warning case final String warning)
            QuietText(warning, tone: WorkTone.warning),
        ],
      ),
    ],
  );
}

/// Says what a press on the row does. The row itself is the link.
class _Open extends StatelessWidget {
  const _Open({required this.leads});

  final bool leads;

  static const BoxStyle _box = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    minHeight: Length.rem(1.625),
    padding: Insets.symmetric(horizontal: Length.px(12)),
    corners: BoxCorners.all(Length.px(4)),
    fontSize: Length.rem(.8125),
    weight: 500,
  );
  static final Map<(WorkColors, bool), BoxStyle> _known =
      <(WorkColors, bool), BoxStyle>{};

  @override
  Widget build(BuildContext context) {
    final WorkColors c = WorkColors.of(context);
    return StyledBox.text(
      huiTextKey('action.open', 'Open'),
      styles: <BoxStyle>[
        _box,
        _known[(c, leads)] ??= leads
            ? BoxStyle(
                background: c.accent,
                color: c.onAccent,
                border: BoxLines.all(BoxLine(1, c.accent)),
              )
            : BoxStyle(border: BoxLines.all(BoxLine(1, c.border))),
      ],
    );
  }
}
