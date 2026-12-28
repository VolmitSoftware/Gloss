part of 'server_connection.dart';

/// Exchanges a pairing link's secret for a token over the first path that
/// answers as the pinned server, and returns the server's name when it sends
/// one. A path that fails then leaves the exchange to the other.
///
/// Each path has [pathTimeout] to open and answer hello. The secret goes out
/// only after that, over one path at a time, and is never cut, so an abandoned
/// path cannot use up the link. What the server says to it is its last word.
///
/// When no path pairs, the refusal names the first of: the server refusing
/// the secret; a path that answered without pairing (another server, or an
/// error such as `origin-not-allowed`); the browser blocking the direct path
/// from the https page at [pageOrigin], ahead of a relay that is also down
/// because the user can lift it; the relay not answering; the server missing
/// from the relay when the link has no direct address that stayed silent too;
/// and last, no answer at all.
Future<(ServerToken, String?)> pairServer(
  PairingPayload payload,
  TransportFactory open, {
  String? client,
  String? pageOrigin,
  Duration pathTimeout = const Duration(seconds: 8),
}) async {
  final _Race race = _Race();
  final Map<ConnectionPath, PairingRefused> refusals =
      <ConnectionPath, PairingRefused>{};
  final Map<ConnectionPath, PairingRefused> answers =
      <ConnectionPath, PairingRefused>{};
  final Map<ConnectionPath, String> silent = <ConnectionPath, String>{};
  (ServerToken, String?)? paired;

  Future<void> exchange(ServerTransport transport, Object? hello) async {
    final ConnectionPath path = transport.path;
    final ApiResponse response = await transport.send(
      ApiRequest(
        'POST',
        '/v1/pair',
        body: <String, Object?>{
          'tokenId': payload.tokenId,
          'secret': payload.secret,
          if (client != null && client.isNotEmpty)
            'client': client.length > 128 ? client.substring(0, 128) : client,
        },
      ),
    );
    final Object? answer = response.body;
    if (!response.ok) {
      refusals[path] = PairingRefused(
        response.errorCode ?? codeForStatus(response.status),
        response.problem(origin: pageOrigin),
        retryAfter: response.retryAfter,
      );
      race.end();
      return;
    }
    final ServerToken? token =
        answer is Map<String, Object?> &&
            answer['fingerprint'] == payload.fingerprint
        ? ServerToken.fromJson(answer)
        : null;
    if (token == null) {
      answers[path] = PairingRefused.because(PairingFailure.wrongServer);
      return;
    }
    final Object? named =
        (answer! as Map<String, Object?>)['serverName'] ??
        (hello! as Map<String, Object?>)['serverName'];
    paired = (
      token,
      named is String && named.trim().isNotEmpty ? named.trim() : null,
    );
    race.win();
  }

  Future<void> reach(ConnectionPath path, String url) async {
    ServerTransport? transport;
    bool heard = false;
    try {
      final Future<void> budget = realDelay(pathTimeout);
      final ServerTransport opened = transport = await race.open(
        open(path, url),
        path,
        budget,
      );
      if (opened case final RelayLink relay when !relay.serverOnline) {
        silent[path] = 'server-offline';
        return;
      }
      final (ApiResponse hello, bool proven) = await race.within(
        _greet(opened, payload.fingerprint),
        path,
        budget,
        silent: 'timeout',
      );
      heard = true;
      if (!hello.ok || hello.body is! Map<String, Object?>) {
        answers[path] = PairingRefused(
          hello.errorCode ?? codeForStatus(hello.status),
          hello.problem(origin: pageOrigin),
          retryAfter: hello.retryAfter,
        );
      } else if (!proven) {
        answers[path] = PairingRefused.because(PairingFailure.wrongServer);
      } else {
        await race.turn(() async {
          await exchange(opened, hello.body);
          return null;
        });
      }
    } on TransportFailure catch (failure) {
      if (failure.code == 'origin-not-allowed') {
        // The server answered and refused this page's origin.
        answers[path] = PairingRefused.because(PairingFailure.originNotAllowed);
      } else if (!heard || path == ConnectionPath.relay) {
        silent[path] = failure.code;
      }
    } on Object {
      // A malformed answer or a bug counts as no answer.
    } finally {
      await transport?.close();
    }
  }

  await Future.any(<Future<void>>[
    race.over,
    Future.wait(<Future<void>>[
      if (payload.directUrl case final String url)
        reach(ConnectionPath.direct, url),
      if (payload.relayUrl case final String url)
        reach(ConnectionPath.relay, url),
    ]),
  ]);
  if (paired case final (ServerToken, String?) done) return done;
  throw refusals[ConnectionPath.direct] ??
      refusals[ConnectionPath.relay] ??
      answers[ConnectionPath.direct] ??
      answers[ConnectionPath.relay] ??
      PairingRefused.because(_noPairing(silent, payload.directUrl, pageOrigin));
}

/// What keeps both paths from the server, by the failure code of each.
PairingFailure _noPairing(
  Map<ConnectionPath, String> silent,
  String? directUrl,
  String? pageOrigin,
) {
  final String? direct = silent[ConnectionPath.direct];
  final bool directSilent = direct == 'unreachable' || direct == 'timeout';
  if (directSilent && browserMayBlock(pageOrigin, directUrl!)) {
    return PairingFailure.localNetworkBlocked;
  }
  final String? relay = silent[ConnectionPath.relay];
  if (relay == 'relay-unreachable') return PairingFailure.relayUnreachable;
  // The server missing from the relay while its own address is silent too is
  // the server, not the relay. A timeout there is the server's silence.
  final bool relayFault =
      relay == 'server-offline' ||
      relay == 'server-left' ||
      (relay != null && relay != 'timeout' && knownRelayCopy(relay) != null);
  return relayFault && !directSilent
      ? PairingFailure.relayUnavailable
      : PairingFailure.unreachable;
}

/// Asks the paths of [profile] together who is there, without a token, and
/// returns the first on which the pinned server proves itself, with the
/// server's name; null when none does within [timeout]. Opens no event stream.
Future<(ConnectionPath, String?)?> probeServer(
  ServerProfile profile,
  TransportFactory open, {
  Duration timeout = const Duration(seconds: 8),
}) async {
  final _Race race = _Race();
  (ConnectionPath, String?)? found;

  Future<void> ask(ConnectionPath path, String url) async {
    ServerTransport? transport;
    try {
      final Future<void> budget = realDelay(timeout);
      final ServerTransport opened = transport = await race.open(
        open(path, url),
        path,
        budget,
      );
      if (opened case final RelayLink relay when !relay.serverOnline) return;
      final (ApiResponse hello, bool proven) = await race.within(
        _greet(opened, profile.fingerprint),
        path,
        budget,
        silent: 'timeout',
      );
      if (!proven || race.isOver) return;
      final Object? name = (hello.body! as Map<String, Object?>)['serverName'];
      found = (path, name is String ? name : null);
      race.win();
    } on Object {
      // No answer on this path.
    } finally {
      await transport?.close();
    }
  }

  await Future.any(<Future<void>>[
    race.over,
    Future.wait(<Future<void>>[
      if (profile.directUrl case final String url)
        ask(ConnectionPath.direct, url),
      if (profile.relayUrl case final String url)
        ask(ConnectionPath.relay, url),
    ]),
  ]);
  return found;
}
