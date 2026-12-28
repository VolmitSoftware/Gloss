import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../attention/connection_words.dart';
import '../dialogs/dialog_parts.dart';
import '../frame/reading_order.dart';
import '../l10n/hui_localizations.dart';
import '../logic/image_paths.dart' show huiFormatBytes;
import '../services/editor_sync.dart';
import '../services/editor_sync_controller.dart';
import '../services/server/scope_words.dart';
import '../services/server/server_connection.dart';
import '../services/server/server_hub.dart';
import '../services/server/server_profiles.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import '../state/workspace_route.dart';
import 'server_parts.dart';

/// The paired servers: how each stands, what its pairing allows, and the way
/// to end it. The one that is open comes first.
class ServerSettings extends StatefulWidget {
  const ServerSettings({this.server, super.key});

  /// The server to unfold, instead of the open one.
  final String? server;

  @override
  State<ServerSettings> createState() => _ServerSettingsState();
}

class _ServerSettingsState extends State<ServerSettings> {
  final Set<String> _unfolded = <String>{};

  @override
  void didChangeDependencies() {
    if (_unfolded.isNotEmpty) return;
    final EditorSession session = EditorScope.of(context);
    final List<ServerProfile> servers = session.servers.servers;
    if (widget.server ??
            session.open?.serverId ??
            (servers.isEmpty ? null : servers.first.id)
        case final String id) {
      _unfolded.add(id);
    }
  }

  static int _factsOf(EditorSession session) {
    final ServerHub hub = session.servers;
    final EditorSyncController? sync = session.open?.sync;
    return Object.hash(
      session.advanced,
      Object.hashAll(<Object?>[
        for (final ServerProfile server in hub.servers) ...<Object?>[
          server,
          hub.status(server.id),
          hub.token(server.id)?.expiresAt,
        ],
      ]),
      sync?.status,
      sync?.statusDetail,
      sync?.documentCount,
      sync?.imageCount,
    );
  }

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return Watch<int>(
      on: <Listenable>[session, session.servers, ?session.open?.sync],
      pick: () => _factsOf(session),
      builder: (BuildContext context, int _) => _list(session),
    );
  }

  Widget _list(EditorSession session) {
    final String? open = session.open?.serverId;
    final List<ServerProfile> servers = <ServerProfile>[
      for (final ServerProfile server in session.servers.servers)
        if (server.id == open) server,
      for (final ServerProfile server in session.servers.servers)
        if (server.id != open) server,
    ];
    if (servers.isEmpty) {
      return WorkEmpty(
        title: huiText('No server is paired'),
        icon: ArcaneIcon.server,
        actions: <Widget>[
          Button(
            label: huiText('Pair a server'),
            size: ButtonSize.sm,
            onPressed: () {
              session.ui.closeAll();
              session.dialogs.pair();
            },
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final ServerProfile server in servers)
          WorkGroup(
            id: 'server-settings-${server.id}',
            label: server.name,
            open: _unfolded.contains(server.id),
            onToggle: (bool open) => setState(
              () =>
                  open ? _unfolded.add(server.id) : _unfolded.remove(server.id),
            ),
            builder: () => _ServerGroup(
              server,
              sync: server.id == open ? session.open!.sync : null,
            ),
          ),
      ],
    );
  }
}

class _ServerGroup extends StatelessWidget {
  const _ServerGroup(this.server, {required this.sync});

  final ServerProfile server;

  /// The connection of the open workspace, when this is its server.
  final EditorSyncController? sync;

  static const BoxStyle _end = BoxStyle(
    padding: Insets.only(
      left: Length.px(WorkSize.inset),
      right: Length.px(WorkSize.inset),
      top: Length.px(4),
      bottom: Length.px(12),
    ),
    minWidth: Length.zero,
  );

  (String, WorkTone) _state(EditorSession session) => switch (sync) {
    final EditorSyncController sync => connectionWord(sync.status),
    null => serverState(
      session.servers.status(server.id),
      paired: session.servers.hasToken(server.id),
    ),
  };

  /// What went wrong and what to do, while something is wrong.
  String? _trouble() => switch (sync?.status) {
    EditorSyncStatus.reconnecting ||
    EditorSyncStatus.offline ||
    EditorSyncStatus.refused ||
    EditorSyncStatus.elsewhere => sync!.statusDetail,
    // The state says that the pairing ended. A tab that never had it differs.
    EditorSyncStatus.ended
        when sync!.connectionStatus.problem?.code == 'no-token' =>
      sync!.statusDetail,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    final EditorSyncController? sync = this.sync;
    final ServerToken? token = session.servers.token(server.id);
    final (String word, WorkTone tone) = _state(session);
    final int? documents = sync?.documentCount ?? server.documents;
    final int? images = sync?.imageCount ?? server.images;
    final SyncImageWeight? weight = sync?.serverImageWeight;
    final Map<String, int> readOnly =
        sync?.readOnlyKinds ?? const <String, int>{};
    final ConnectionStatus status = session.servers.status(server.id);
    final bool ended =
        sync?.status == EditorSyncStatus.ended ||
        status.phase == ConnectionPhase.needsPairing;
    return WorkProperties(
      children: <Widget>[
        WorkProperty(
          label: huiText('State'),
          control: QuietText(word, tone: tone, status: true, size: 13),
          note: _trouble(),
        ),
        if (documents != null)
          WorkProperty(
            label: huiText('Documents'),
            control: StyledBox.text('$documents'),
          ),
        if (images != null)
          WorkProperty(
            label: huiText('Images'),
            control: StyledBox.text(
              weight == null
                  ? '$images'
                  : '${weight.count}, ${huiFormatBytes(weight.bytes)}',
              reading: BoxReading.ofText,
            ),
          ),
        if (token != null) ...<Widget>[
          WorkProperty(
            label: huiText('Pairing ends'),
            tip: huiText(
              'Each use restarts the timer; a pairing not used for that long ends.',
            ),
            control: StyledBox.text(
              huiText('{time} unless used', <String, Object?>{
                'time': inOwnOrder(context, dateText(token.expiresAt)),
              }),
            ),
          ),
          WorkProperty(
            label: huiText('Allows'),
            control: TextLines(scopeLines(token.scopes)),
          ),
          if (token.folders case final List<String> folders)
            WorkProperty(
              label: huiText('Folders'),
              control: TextLines(folders),
            ),
        ],
        if (readOnly.isNotEmpty)
          WorkProperty(
            label: huiText('Read only here'),
            tip: huiText(
              'This editor has no form for these kinds. They stay on the server unchanged.',
            ),
            control: TextLines(<String>[
              for (final MapEntry<String, int> kind in readOnly.entries)
                '${kind.key} ${kind.value}',
            ]),
          ),
        if (session.advanced) ...<Widget>[
          if (status.online && status.path != null)
            WorkProperty(
              label: huiText('Path'),
              control: StyledBox.text(pathLabel(status.path!)),
            ),
          copyRow(
            huiText('Fingerprint'),
            server.fingerprint,
            tip: huiText('Must match what /gloss editor status prints.'),
          ),
          if (server.directUrl case final String direct)
            copyRow(huiText('Direct'), direct),
          if (server.relayUrl case final String relay)
            copyRow(huiText('Relay'), relay),
          if (token != null) copyRow(huiText('Token'), token.tokenId),
        ],
        StyledBox(
          styles: const <BoxStyle>[_end],
          children: <Widget>[_buttons(session, ended: ended)],
        ),
      ],
    );
  }

  Widget _buttons(EditorSession session, {required bool ended}) {
    final EditorSyncController? sync = this.sync;
    final bool isConnected = switch (sync?.connectionStatus.phase) {
      ConnectionPhase.online ||
      ConnectionPhase.connecting ||
      ConnectionPhase.reconnecting => true,
      _ => false,
    };
    return DialogLine(
      wraps: true,
      children: <Widget>[
        if (sync != null && !ended && sync.status != EditorSyncStatus.elsewhere)
          Button.outline(
            label: isConnected ? huiText('Disconnect') : huiText('Reconnect'),
            size: ButtonSize.sm,
            onPressed: () =>
                isConnected ? unawaited(sync.disconnect()) : sync.reconnect(),
          ),
        Button.outline(
          label: huiText('Pair again'),
          size: ButtonSize.sm,
          onPressed: () {
            session.ui.closeAll();
            session.go(pairAgainHash(server.id));
          },
        ),
        Button.outline(
          label: huiText('Forget server'),
          size: ButtonSize.sm,
          onPressed: () {
            session.ui.closeAll();
            session.forgetServer(server.id);
          },
        ),
      ],
    );
  }
}
