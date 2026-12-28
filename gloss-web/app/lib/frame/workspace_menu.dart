import 'package:arcane_ui/arcane_ui.dart';

import '../attention/connection_words.dart';
import '../l10n/hui_localizations.dart';
import '../services/server/server_profiles.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import '../state/workspace_route.dart';

/// Which workspace is open, and the way to another one.
class WorkspaceMenu extends StatelessWidget {
  const WorkspaceMenu({super.key});

  static String _state(EditorSession session, String serverId) => serverState(
    session.servers.status(serverId),
    paired: session.servers.hasToken(serverId),
  ).$1;

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return Watch<String>(
      on: <Listenable>[session, session.servers],
      pick: () => <String>[
        _name(session),
        session.open?.serverId ?? '',
        for (final ServerProfile server in session.servers.servers)
          '${server.id} ${server.name} ${_state(session, server.id)}',
      ].join('\n'),
      builder: (BuildContext context, String _) => StyledBox(
        styles: const <BoxStyle>[_box],
        children: <Widget>[
          ArcaneDropdownMenu(
            width: 260,
            trigger: Button.ghost(
              id: 'workspace-menu',
              label: _name(session),
              semanticLabel: huiText('Workspace: {name}', <String, Object?>{
                'name': _name(session),
              }),
              icon: (session.open?.isServer ?? false
                  ? ArcaneIcon.server
                  : ArcaneIcon.laptop)(size: IconSize.sm),
              size: ButtonSize.sm,
              truncate: true,
            ),
            items: _items(session),
          ),
        ],
      ),
    );
  }

  static const BoxStyle _box = BoxStyle(
    display: BoxDisplay.flex,
    minWidth: Length.zero,
    maxWidth: Length.px(220),
  );

  static String _name(EditorSession session) =>
      session.open?.name ?? session.openingName;

  static List<ArcaneMenuItem> _items(EditorSession session) {
    final String? open = session.open?.serverId;
    final bool local = session.open != null && open == null;
    return <ArcaneMenuItem>[
      for (final ServerProfile server in session.servers.servers)
        MenuItemAction(
          label: server.name,
          description: _state(session, server.id),
          icon: (server.id == open ? ArcaneIcon.check : ArcaneIcon.server)(
            size: IconSize.sm,
          ),
          onSelect: () => session.go(serverWorkspaceHash(server.id)),
        ),
      MenuItemAction(
        label: huiText('This browser'),
        icon: (local ? ArcaneIcon.check : ArcaneIcon.laptop)(size: IconSize.sm),
        onSelect: () => session.go('#/workspace'),
      ),
      const MenuItemSeparator(),
      MenuItemAction(
        label: huiText('Pair a server'),
        icon: ArcaneIcon.link(size: IconSize.sm),
        onSelect: session.dialogs.pair,
      ),
      MenuItemAction(
        label: huiText('Start page'),
        icon: ArcaneIcon.house(size: IconSize.sm),
        onSelect: () => session.go('#/'),
      ),
    ];
  }
}
