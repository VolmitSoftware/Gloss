/// Paired servers and their connections, kept apart from document state. The
/// saved list is shared by every tab: each change re-reads it before writing,
/// and another tab's change reloads it here. Pure Dart.
library;

import 'dart:async';

import '../../l10n/hui_localizations.dart';
import '../../state/notifier.dart';
import 'error_copy.dart';
import 'pairing.dart';
import 'scope_words.dart';
import 'server_connection.dart';
import 'server_profiles.dart';
import 'transport.dart';

typedef HubListener = void Function();

/// Opens a path for a server fingerprint.
typedef HubTransportFactory = Future<ServerTransport> Function(
  ConnectionPath path,
  String url,
  String fingerprint,
);

class ServerHub implements Listenable {
  ServerHub({
    required this.profiles,
    required this.open,
    this.onForget,
    this.delay = realDelay,
    this.pageOrigin = _noOrigin,
    this.handshakeTimeout = const Duration(seconds: 5),
    this.chance,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    _servers = profiles.load();
    _listening.add(profiles.changes.listen((void _) => reload()));
    _listening.add(profiles.tokenChanges.listen((String? _) => _tokensMoved()));
    _listening.add(profiles.reachChanges.listen(_reachHeard));
  }

  /// How long a server that was online keeps that word while its dropped
  /// connection opens again: a break shorter than this changes nothing on
  /// screen; a failed attempt says Not reachable at once, and that word
  /// stays through every retry. The save bar keeps its
  /// word for the same time.
  static const Duration settle = Duration(seconds: 3);

  /// How long a server that does not answer is asked to end a pairing. The
  /// next start of the page asks again.
  static const Duration farewell = Duration(seconds: 30);

  static String? _noOrigin() => null;

  final ServerProfileStore profiles;

  /// Called with a forgotten server's id, to remove its browser workspace.
  final Future<void> Function(String serverId)? onForget;

  final HubTransportFactory open;
  final Delay delay;
  final Duration handshakeTimeout;

  /// Between 0 and 1: spreads the waits before a reconnect.
  final double Function()? chance;

  /// The page's origin, read when pairing: an https page may be kept from a
  /// plain http server on the local network.
  final String? Function() pageOrigin;
  final DateTime Function() _now;
  final List<StreamSubscription<Object?>> _listening =
      <StreamSubscription<Object?>>[];

  List<ServerProfile> _servers = const <ServerProfile>[];

  /// Set when the browser refused to store the last pairing or server list.
  bool storageRefused = false;
  final Map<String, ServerConnection> _connections =
      <String, ServerConnection>{};

  /// Connections that end the pairing of a forgotten server, by token id. One
  /// opens with the forgetting: a page that closes has no time left for it.
  final Map<String, ServerConnection> _leaving = <String, ServerConnection>{};
  final List<HubListener> _listeners = <HubListener>[];

  /// Reachability of saved servers without a live connection, by id.
  final Map<String, ConnectionStatus> _probes = <String, ConnectionStatus>{};

  /// What a dropped connection shows until its first round is over, by id:
  /// online for [settle], then not reachable.
  final Map<String, ConnectionStatus> _held = <String, ConnectionStatus>{};

  /// What this tab last told the others, by id.
  final Map<String, bool> _told = <String, bool>{};

  List<ServerProfile> get servers => _servers;

  @override
  void addListener(HubListener listener) => _listeners.add(listener);

  @override
  void removeListener(HubListener listener) => _listeners.remove(listener);

  void _changed() {
    for (final HubListener listener in List<HubListener>.of(_listeners)) {
      listener();
    }
  }

  ServerProfile? server(String id) {
    for (final ServerProfile profile in _servers) {
      if (profile.id == id) return profile;
    }
    return null;
  }

  /// The connection for a saved server, made on first use.
  ServerConnection connection(String id) {
    final ServerConnection? existing = _connections[id];
    if (existing != null) return existing;
    final ServerProfile profile = server(id)!;
    final ServerConnection connection = _connectionTo(
      profile,
      profiles.token(profile),
    );
    ConnectionStatus? before;
    connection.statuses.listen((ConnectionStatus status) {
      final ConnectionStatus? previous = before;
      before = status;
      if (status.phase == ConnectionPhase.needsPairing) {
        _ended(connection);
      }
      if (status.online) {
        _held.remove(id);
        _probes.remove(id);
        _tell(id, online: true);
        final Object? name = status.hello?['serverName'];
        if (name is String) _rename(id, name);
      } else if (_firstRound(status) &&
          (_held.containsKey(id) || (previous?.online ?? false))) {
        // The word stays until the first round after a drop fails or
        // [settle] passes.
        if (!_held.containsKey(id)) {
          _held[id] = previous!;
          unawaited(delay(settle).then((void _) => _settled(id)));
        }
      } else {
        _held.remove(id);
        if (_unreachable(status)) _tell(id, online: false);
      }
      _changed();
    });
    connection.tokenChanges.listen((ServerToken token) {
      final ServerProfile? saved = server(id);
      // Another tab may have paired again meanwhile. Its token is the newer.
      final String? kept = saved == null
          ? null
          : profiles.token(saved)?.tokenId;
      if (saved != null && (kept == null || kept == token.tokenId)) {
        if (!profiles.saveToken(saved, token)) storageRefused = true;
        _noteReach(saved, token);
      }
      _changed();
    });
    _connections[id] = connection;
    return connection;
  }

  ServerConnection _connectionTo(ServerProfile profile, ServerToken? token) =>
      ServerConnection(
        profile: profile,
        token: token,
        open: (ConnectionPath path, String url) =>
            open(path, url, profile.fingerprint),
        delay: delay,
        handshakeTimeout: handshakeTimeout,
        pageOrigin: pageOrigin(),
        chance: chance,
        now: _now,
      );

  /// Keeps what [token] allows with the server, for pairing again.
  void _noteReach(ServerProfile saved, ServerToken token) {
    if (saved.scopes.length == token.scopes.length &&
        saved.scopes.every(token.has)) {
      return;
    }
    _store(saved.copyWith(scopes: token.scopes, folders: token.folders));
  }

  /// The server takes the token of [connection] no longer. A newer one that
  /// another tab has paired since carries on.
  void _ended(ServerConnection connection) {
    final ServerProfile? saved = server(connection.profile.id);
    final ServerToken? ended = connection.endedToken;
    if (saved == null || ended == null) return;
    profiles.forgetToken(saved, ended.tokenId);
    if (saved.scopes.isEmpty) _noteReach(saved, ended);
    if (profiles.token(saved) == null) return;
    scheduleMicrotask(() => _resume(connection));
  }

  /// Gives a connection without a token the one the store holds by now.
  void _resume(ServerConnection connection) {
    if (connection.token != null ||
        !identical(_connections[connection.profile.id], connection)) {
      return;
    }
    final ServerToken? next = profiles.token(connection.profile);
    if (next == null) return;
    connection.token = next;
    unawaited(connection.connect());
  }

  /// Checks every saved server that has no live connection with one
  /// `GET /v1/hello` (no token, no event stream), so the start page shows
  /// Online, Not reachable or Checking without opening a workspace. A
  /// server whose hello carries a name takes it.
  void probeServers() => _probeWhere((ServerProfile _) => true);

  /// Checks again only the saved servers the last check found not reachable,
  /// so a start page left open sees a server come back.
  void probeUnreachable() => _probeWhere(
    (ServerProfile profile) =>
        _probes[profile.id]?.phase == ConnectionPhase.offline,
  );

  void _probeWhere(bool Function(ServerProfile profile) wanted) {
    for (final ServerProfile profile in _servers) {
      if (!wanted(profile)) continue;
      final ServerConnection? live = _connections[profile.id];
      if (live != null && live.status.phase != ConnectionPhase.offline) {
        continue;
      }
      final ConnectionStatus? last = _probes[profile.id];
      if (last?.phase == ConnectionPhase.connecting) continue;
      // Checking a server found not reachable again keeps that word until
      // the answer (attempt 1); only a first check says Checking.
      _probes[profile.id] = ConnectionStatus(
        ConnectionPhase.connecting,
        probed: true,
        attempt: last?.phase == ConnectionPhase.offline ? 1 : 0,
        problem: last?.problem,
      );
      unawaited(
        probeServer(
          profile,
          (ConnectionPath path, String url) =>
              open(path, url, profile.fingerprint),
        ).then(((ConnectionPath, String?)? found) {
          _probes[profile.id] = found == null
              ? ConnectionStatus(
                  ConnectionPhase.offline,
                  probed: true,
                  problem: transportCopy('no-answer'),
                )
              : ConnectionStatus(
                  ConnectionPhase.online,
                  path: found.$1,
                  probed: true,
                );
          if (found?.$2 != null) _rename(profile.id, found!.$2!);
          _tell(profile.id, online: found != null);
          _changed();
        }),
      );
    }
    _changed();
  }

  /// Gives a saved server the name it reports, keeping the one it has when
  /// the server sends none.
  void _rename(String id, String name) {
    final ServerProfile? profile = server(id);
    final String trimmed = name.trim();
    if (profile == null || trimmed.isEmpty || profile.name == trimmed) return;
    _store(profile.copyWith(name: trimmed));
  }

  /// Keeps the server's document and image counts for the start page.
  void noteCounts(String id, {required int documents, required int images}) {
    final ServerProfile? profile = server(id);
    if (profile == null ||
        (profile.documents == documents && profile.images == images)) {
      return;
    }
    _store(profile.copyWith(documents: documents, images: images));
  }

  /// The browser came back online or the tab became visible: a connection
  /// on the relay probes the direct path now, and one waiting to reconnect
  /// tries again now instead of waiting out its backoff.
  void wake() {
    for (final ServerConnection connection in _connections.values) {
      connection.probeNow();
      if (connection.status.phase == ConnectionPhase.reconnecting) {
        connection.retryNow();
      }
    }
  }

  /// Where a saved server stands: its live connection (still online for
  /// [settle] while a drop's first round runs), or else the last check, by
  /// this tab or told by another.
  ConnectionStatus status(String id) {
    final ConnectionStatus? live = _connections[id]?.status;
    if (live != null && live.phase != ConnectionPhase.offline) {
      return live.online ? live : (_held[id] ?? live);
    }
    return _probes[id] ??
        live ??
        const ConnectionStatus(ConnectionPhase.offline);
  }

  static bool _retrying(ConnectionStatus status) =>
      status.phase == ConnectionPhase.connecting ||
      status.phase == ConnectionPhase.reconnecting;

  /// The round right after a loss while online: no attempt failed yet and
  /// no retry is scheduled.
  static bool _firstRound(ConnectionStatus status) =>
      _retrying(status) && status.attempt == 0 && status.retryAt == null;

  /// A live connection that failed an attempt and is retrying.
  static bool _unreachable(ConnectionStatus status) =>
      status.phase == ConnectionPhase.reconnecting ||
      (status.phase == ConnectionPhase.connecting && status.attempt > 0);

  /// The settle time after a drop ran out: the live state shows, and the
  /// other tabs hear it when the server still does not answer.
  void _settled(String id) {
    if (_held.remove(id) == null) return;
    final ConnectionStatus? live = _connections[id]?.status;
    if (live != null && _retrying(live)) {
      _held[id] = const ConnectionStatus(
        ConnectionPhase.connecting,
        attempt: 1,
      );
      _tell(id, online: false);
    }
    _changed();
  }

  /// Tells the other tabs, once per change, whether [id] answers.
  void _tell(String id, {required bool online}) {
    if (_told[id] == online) return;
    _told[id] = online;
    profiles.saveReach(id, online: online, at: _now());
  }

  /// Another tab learned whether [id] answers: a tab without a live
  /// connection to it says the same.
  void _reachHeard(String id) {
    final ConnectionStatus? live = _connections[id]?.status;
    if (live != null && live.phase != ConnectionPhase.offline) return;
    final bool? online = profiles.reach(id);
    if (online == null || server(id) == null) return;
    _told[id] = online;
    _probes[id] = online
        ? const ConnectionStatus(ConnectionPhase.online, probed: true)
        : ConnectionStatus(
            ConnectionPhase.offline,
            probed: true,
            problem: transportCopy('no-answer'),
          );
    _changed();
  }

  /// The token this tab holds for [id], if any.
  ServerToken? token(String id) {
    final ServerProfile? profile = server(id);
    if (profile == null) return null;
    return _connections[id]?.token ?? profiles.token(profile);
  }

  bool hasToken(String id) => token(id) != null;

  /// Reads the saved servers again: another tab saved or forgot one.
  void reload() {
    _servers = profiles.load();
    for (final String id in _connections.keys.toList()) {
      if (server(id) == null) unawaited(_connections.remove(id)!.dispose());
    }
    _changed();
  }

  /// Another tab paired a server again: a connection waiting for a token
  /// takes the new one.
  void _tokensMoved() {
    for (final ServerConnection connection in _connections.values.toList()) {
      _resume(connection);
    }
    _changed();
  }

  void _store(ServerProfile profile) {
    _servers = <ServerProfile>[
      for (final ServerProfile existing in profiles.load())
        if (existing.id != profile.id) existing,
      profile,
    ]..sort((ServerProfile a, ServerProfile b) => a.name.compareTo(b.name));
    if (!profiles.save(_servers)) storageRefused = true;
    _changed();
  }

  /// Pairs with a link, saves the server and its token and returns the server
  /// id. Throws [PairingRefused] or [PairingCodeError]. The server alone
  /// judges whether the link still works: the clock here may be wrong.
  Future<String> pair(
    String code, {
    required bool remember,
    String? client,
  }) async {
    final PairingPayload payload = decodePairingCode(extractPairingCode(code));
    final (ServerToken token, String? named) = await pairServer(
      payload,
      (ConnectionPath path, String url) => open(path, url, payload.fingerprint),
      client: client,
      pageOrigin: pageOrigin(),
    );
    final ServerProfile? known = server(payload.serverId);
    final ServerProfile profile = ServerProfile(
      fingerprint: payload.fingerprint,
      serverKey: payload.serverKey,
      name:
          named ??
          payload.serverName ??
          known?.name ??
          payload.label ??
          huiText('Server {id}', <String, Object?>{
            'id': payload.serverId.substring(0, 8),
          }),
      directUrl: payload.directUrl,
      relayUrl: payload.relayUrl,
      label: payload.label,
      client: client,
      remember: remember,
      scopes: token.scopes,
      folders: token.folders,
      documents: known?.documents,
      images: known?.images,
    );
    final ServerToken? replaced = this.token(profile.id);
    storageRefused = false;
    if (!profiles.saveToken(profile, token)) storageRefused = true;
    _store(profile);
    // A workspace open on this server keeps its connection: it takes the new
    // token and addresses and connects again, so its stream no longer runs
    // on the old token.
    final ServerConnection? existing = _connections[profile.id];
    if (existing != null) {
      existing.updateProfile(profile);
      existing.token = token;
      unawaited(existing.reconnect());
    }
    if (replaced != null && replaced.tokenId != token.tokenId) {
      unawaited(end(ForgottenServer(known ?? profile, replaced)));
    }
    return profile.id;
  }

  /// Whether the relay a link names answers, checked when the pairing card
  /// opens: with it, a refusal of the direct address does not matter.
  /// Only the relay socket is opened; nothing is sent to the server. True
  /// for a link without a relay.
  Future<bool> relayAnswers(String code) async {
    final PairingPayload payload = decodePairingCode(extractPairingCode(code));
    final String? url = payload.relayUrl;
    if (url == null) return true;
    ServerTransport? transport;
    try {
      transport = await open(
        ConnectionPath.relay,
        url,
        payload.fingerprint,
      ).timeout(handshakeTimeout);
      return true;
    } on Object {
      return false;
    } finally {
      await transport?.close();
    }
  }

  /// Whether the link's direct address answers but refuses this page's
  /// origin, so the pairing card can name the setting before Pair. Only
  /// `hello` is sent; a silent or missing address is no refusal.
  Future<bool> directRefusesOrigin(String code) async {
    final PairingPayload payload = decodePairingCode(extractPairingCode(code));
    final String? url = payload.directUrl;
    if (url == null) return false;
    ServerTransport? transport;
    try {
      transport = await open(
        ConnectionPath.direct,
        url,
        payload.fingerprint,
      ).timeout(handshakeTimeout);
      final ApiResponse hello = await transport
          .send(const ApiRequest('GET', '/v1/hello'))
          .timeout(handshakeTimeout);
      return hello.errorCode == 'origin-not-allowed';
    } on TransportFailure catch (failure) {
      return failure.code == 'origin-not-allowed';
    } on Object {
      return false;
    } finally {
      await transport?.close();
    }
  }

  /// Connects [id] with the token this tab holds.
  Future<void> connect(String id) async {
    final ServerConnection connection = this.connection(id);
    connection.token ??= profiles.token(connection.profile);
    await connection.connect();
  }

  Future<void> disconnect(String id) async => _connections[id]?.disconnect();

  /// Closes [id]'s connection and forgets it until it is used again.
  Future<void> release(String id) async {
    final ServerConnection? connection = _connections.remove(id);
    await connection?.dispose();
    _changed();
  }

  /// What to run on [id] for a link like the one it was paired with.
  String pairAgainCommand(String id) {
    final ServerProfile? profile = server(id);
    final ServerToken? held = token(id);
    return pairCommand(
      scopes: held?.scopes ?? profile?.scopes ?? const <String>[],
      folders: held == null ? profile?.folders : held.folders,
    );
  }

  /// Takes a server out of this browser. Until [end] the pairing still stands
  /// on the server, the workspace stays, and [restore] brings both back.
  ForgottenServer? forget(String id) {
    final ServerProfile? profile = server(id);
    if (profile == null) return null;
    final ForgottenServer gone = ForgottenServer(profile, token(id));
    unawaited(_connections.remove(id)?.dispose());
    profiles.forgetToken(profile);
    _servers = <ServerProfile>[
      for (final ServerProfile existing in profiles.load())
        if (existing.id != id) existing,
    ];
    _probes.remove(id);
    _held.remove(id);
    _told.remove(id);
    if (!profiles.save(_servers)) storageRefused = true;
    if (gone.token case final ServerToken token) {
      unawaited(_farewellTo(profile, token).connect());
    }
    _changed();
    return gone;
  }

  ServerConnection _farewellTo(ServerProfile profile, ServerToken token) =>
      _leaving[token.tokenId] ??= _connectionTo(profile, token);

  /// Takes a [forget] back. When the server was paired again meanwhile, the
  /// new pairing stands and the old one ends.
  void restore(ForgottenServer gone) {
    if (server(gone.profile.id) != null) {
      unawaited(end(gone));
      return;
    }
    if (gone.token case final ServerToken token) {
      unawaited(_leaving.remove(token.tokenId)?.dispose());
      if (!profiles.saveToken(gone.profile, token)) storageRefused = true;
    }
    _store(gone.profile);
  }

  /// Ends the pairing of a forgotten server on the server too, and removes
  /// its browser workspace. What a closing page does not finish, the next one
  /// does ([endForgotten]).
  Future<void> end(ForgottenServer gone) async {
    profiles.keepForgotten(gone);
    final ServerToken? token = gone.token;
    final Future<bool> asked = token == null
        ? Future<bool>.value(true)
        : _end(gone.profile, token);
    if (server(gone.profile.id) == null) await onForget?.call(gone.profile.id);
    // A pairing nobody uses ends by itself.
    if (await asked || !token!.expiresAt.isAfter(_now().toUtc())) {
      profiles.dropForgotten(gone);
    }
  }

  /// Goes on with what an earlier page had no time for.
  void endForgotten() {
    for (final ForgottenServer gone in profiles.forgotten()) {
      unawaited(end(gone));
    }
  }

  /// Whether the server has said that [token] is over.
  Future<bool> _end(ServerProfile profile, ServerToken token) async {
    final ServerConnection connection = _farewellTo(profile, token);
    final Future<bool> asked = _askToEnd(connection);
    final bool ended = await Future.any(<Future<bool>>[
      asked,
      delay(farewell).then((void _) => false),
    ]);
    _leaving.remove(token.tokenId);
    await connection.dispose();
    return ended;
  }

  static Future<bool> _askToEnd(ServerConnection connection) async {
    unawaited(connection.connect());
    while (true) {
      switch (connection.status.phase) {
        case ConnectionPhase.online:
          try {
            final ApiResponse answer = await connection.requestRetrying(
              const ApiRequest('DELETE', '/v1/token'),
            );
            return answer.status < 500 && answer.status != 429;
          } on TransportFailure {
            continue;
          } on NotConnected {
            continue;
          }
        case ConnectionPhase.connecting:
        case ConnectionPhase.reconnecting:
          await connection.statuses.first;
        case ConnectionPhase.needsPairing:
          return true;
        case ConnectionPhase.refused:
        case ConnectionPhase.offline:
          return false;
      }
    }
  }

  void dispose() {
    for (final StreamSubscription<Object?> subscription in _listening) {
      unawaited(subscription.cancel());
    }
    for (final ServerConnection connection in _connections.values) {
      unawaited(connection.dispose());
    }
    for (final ServerConnection connection in _leaving.values) {
      unawaited(connection.dispose());
    }
    _connections.clear();
    _leaving.clear();
    _listeners.clear();
  }
}
