/// One paired server's connection (schema/editor/README.md, section 9.3).
/// Pure Dart over [ServerTransport].
library;

import 'dart:async';
import 'dart:math' as math;

import 'error_copy.dart';
import 'event_overlap.dart';
import 'local_network.dart';
import 'page_activity.dart';
import 'pairing.dart';
import 'request_pacer.dart';
import 'server_profiles.dart';
import 'server_proof.dart';
import 'transport.dart';

part 'connection_rounds.dart';
part 'connection_session.dart';
part 'connection_status.dart';
part 'handshake.dart';
part 'pair_server.dart';

/// One server's connection. Tries every path of the profile at the same time
/// and keeps the first that proves the server, pins the fingerprint on every
/// `hello`, keeps the event stream open, and reconnects with backoff. While
/// online over the relay with a direct path paired, it probes the direct path
/// every [probeIntervals] and moves back to it without going offline.
class ServerConnection {
  ServerConnection({
    required this._profile,
    required this.open,
    this.token,
    this.delay = realDelay,
    this.handshakeTimeout = const Duration(seconds: 5),
    this.visible = pageVisible,
    this.probeIntervals = defaultProbeIntervals,
    this.overlap = const Duration(seconds: 2),
    this.pageOrigin,
    double Function()? chance,
    DateTime Function()? now,
  }) : assert(probeIntervals.isNotEmpty),
       _chance = chance ?? math.Random().nextDouble,
       _now = now ?? DateTime.now;

  final TransportFactory open;
  final Delay delay;

  /// How long one path gets to open and answer hello, and again to open the
  /// event stream (its `open` frame), before it is closed.
  final Duration handshakeTimeout;

  /// Whether the page is in front, read before each reconnect wait.
  final bool Function() visible;

  /// Waits before each direct-path probe while on the relay; the last repeats.
  final List<Duration> probeIntervals;

  /// How long a recovered direct event stream runs beside the relay stream
  /// before the switch commits.
  final Duration overlap;

  /// This page's origin, named when the server refuses it.
  final String? pageOrigin;

  /// Between 0 and 1: spreads every wait before a reconnect.
  final double Function() _chance;
  final DateTime Function() _now;
  ServerToken? token;

  /// The token the server took no longer.
  ServerToken? endedToken;

  ServerProfile _profile;
  ServerTransport? _transport;
  EventSubscription? _subscription;
  ConnectionStatus _status = const ConnectionStatus(ConnectionPhase.offline);
  Map<String, Object?>? _hello;
  Map<String, Object?>? _opened;
  bool _running = false;

  /// Bumped by every connect and disconnect: a loop or handshake started
  /// under an older value never goes online, opens a stream or speaks.
  int _generation = 0;
  Completer<void>? _lost;
  Completer<void>? _wake;

  /// The paths that are trying now.
  _Race? _race;
  ConnectionPath? _lostPath;
  int _counter = 0;

  /// The relay path kept open while the server is away from it, so the
  /// reconnect starts the moment the relay says it is back.
  ServerTransport? _parked;

  /// When the connection was last online; null before it ever was.
  DateTime? _lastOnline;

  /// Paces authorized requests to the server's per-token rate.
  final RequestPacer _pacer = RequestPacer();

  /// Keeps at most [maxRequestsInFlight] authorized requests in flight.
  final RequestSlots _slots = RequestSlots(maxRequestsInFlight);

  /// The server closed the stream it had just opened (4000 + status): a
  /// refusal, so the next attempt waits instead of going at once.
  bool _streamRefused = false;

  /// Set by [dispose]: nothing more is said on the streams.
  bool _silent = false;

  /// The server's wait from a refused event stream, used for the next retry.
  Duration? _refusedWait;

  /// Bumped whenever the online path changes or is lost; a probe that sees
  /// another value than it started with gives up.
  int _session = 0;
  Completer<void>? _probeWake;

  /// Ends a probe's overlap early; only the session ending completes it.
  Completer<void>? _overlapEnds;
  EventOverlap? _overlap;

  /// Requests still waiting for an answer, per transport.
  final Map<ServerTransport, int> _inFlight = <ServerTransport, int>{};

  /// Transports replaced by a switch, closed once their requests answered.
  final Set<ServerTransport> _retired = <ServerTransport>{};

  final StreamController<ConnectionStatus> _statuses =
      StreamController<ConnectionStatus>.broadcast(sync: true);
  final StreamController<Map<String, Object?>> _events =
      StreamController<Map<String, Object?>>.broadcast(sync: true);
  final StreamController<ServerToken> _tokens =
      StreamController<ServerToken>.broadcast(sync: true);

  ServerProfile get profile => _profile;

  /// The saved server after pairing again: new addresses or name.
  void updateProfile(ServerProfile next) {
    if (next.fingerprint == _profile.fingerprint) _profile = next;
  }

  ConnectionStatus get status => _status;
  Stream<ConnectionStatus> get statuses => _statuses.stream;

  /// Server events while online, the stream's `open` frame first.
  Stream<Map<String, Object?>> get events => _events.stream;

  /// The token after the server moved its expiry or scopes (`open` frame).
  Stream<ServerToken> get tokenChanges => _tokens.stream;

  Map<String, Object?>? get hello => _hello;

  /// The last `open` frame of the event stream.
  Map<String, Object?>? get opened => _opened;

  void _emit(ConnectionStatus status) {
    _status = status;
    if (!_silent) _statuses.add(status);
  }

  /// Starts connecting; returns once the first attempt round ended.
  Future<void> connect() {
    if (_running) {
      retryNow();
      return Future<void>.value();
    }
    if (token == null) {
      _emit(
        ConnectionStatus(
          ConnectionPhase.needsPairing,
          problem: transportCopy('no-token'),
        ),
      );
      return Future<void>.value();
    }
    _running = true;
    final int generation = ++_generation;
    final Completer<void> firstRound = Completer<void>();
    unawaited(
      _loop(generation, firstRound).catchError((Object error) {
        if (!firstRound.isCompleted) firstRound.complete();
        if (generation != _generation) return;
        // The loop itself failed: say so, and start it again after a wait.
        _running = false;
        final Duration wait = reconnectDelay(1, chance: _chance());
        _emit(
          ConnectionStatus(
            ConnectionPhase.reconnecting,
            retryAt: _now().add(wait),
            problem: transportCopy('dropped'),
            hello: _hello,
          ),
        );
        unawaited(
          delay(wait).then((void _) {
            if (!_running &&
                token != null &&
                _status.phase == ConnectionPhase.reconnecting) {
              unawaited(connect());
            }
          }),
        );
      }),
    );
    return firstRound.future;
  }

  /// Connects again with the current [token] and [profile], after pairing
  /// again: an online session ends and the next one opens at once, without
  /// going offline; a connection waiting to retry tries now, and a stopped one
  /// connects.
  Future<void> reconnect() {
    if (!_running) return connect();
    final ServerTransport? transport = _transport;
    final Completer<void>? lost = _lost;
    if (transport == null || lost == null || lost.isCompleted) {
      retryNow();
      return Future<void>.value();
    }
    _lastOnline = _now();
    unawaited(_drop());
    _emit(
      ConnectionStatus(
        ConnectionPhase.reconnecting,
        path: transport.path,
        hello: _hello,
      ),
    );
    lost.complete();
    return Future<void>.value();
  }

  /// Skips the wait before the next attempt.
  void retryNow() {
    final Completer<void>? wake = _wake;
    if (wake != null && !wake.isCompleted) wake.complete();
  }

  /// Skips the wait before the next direct-path probe (the browser came back
  /// online or the tab became visible). Does nothing unless on the relay.
  void probeNow() {
    final Completer<void>? wake = _probeWake;
    if (wake != null && !wake.isCompleted) wake.complete();
  }

  void _endSession() {
    _session++;
    _overlap = null;
    probeNow();
    final Completer<void>? overlapEnds = _overlapEnds;
    if (overlapEnds != null && !overlapEnds.isCompleted) overlapEnds.complete();
  }

  Future<void> disconnect() async {
    _running = false;
    _generation++;
    _lastOnline = null;
    _race?.end();
    retryNow();
    final Completer<void>? lost = _lost;
    if (lost != null && !lost.isCompleted) lost.complete();
    await _drop();
    await _unpark();
    _emit(const ConnectionStatus(ConnectionPhase.offline));
  }

  /// Ends the online session. A relay path whose server just left stays
  /// open, parked for the reconnect.
  Future<void> _drop() async {
    final EventSubscription? subscription = _subscription;
    ServerTransport? closing = _transport;
    _subscription = null;
    _transport = null;
    _endSession();
    if (closing case final RelayLink relay
        when !relay.isClosed && !relay.serverOnline && _running) {
      final ServerTransport? parked = _parked;
      _parked = closing;
      closing = parked;
    }
    await subscription?.cancel();
    await closing?.close();
  }

  Future<void> _unpark() async {
    final ServerTransport? parked = _parked;
    _parked = null;
    await parked?.close();
  }

  /// The parked relay path when it is still open, taken for an attempt.
  ServerTransport? _takeParked(ConnectionPath path) {
    final ServerTransport? parked = _parked;
    if (parked == null || parked.path != path) return null;
    _parked = null;
    if ((parked as RelayLink).isClosed) {
      unawaited(parked.close());
      return null;
    }
    return parked;
  }

  /// The words for a path no server answered on: once the connection has
  /// been online, the first minute of silence is a restart.
  ErrorCopy _silence(ErrorCopy problem) {
    final DateTime? online = _lastOnline;
    // A relay that does not open is the relay's fault, whatever the server
    // does (a relay-only pairing).
    if (problem.code == 'relay-unreachable') return problem;
    if (online == null ||
        _now().difference(online) >= const Duration(minutes: 1)) {
      return problem;
    }
    return transportCopy('restarting');
  }

  bool _live(int generation) => _running && generation == _generation;

  /// Relay close reasons that refuse the stream rather than lose the path.
  static const Set<String> _relayRefusals = <String>{
    'rate-limited',
    'capacity',
  };

  /// Sends an authorized request on the open path. A path failure starts a
  /// reconnect and is rethrown. A counted request
  /// refused as replayed takes the server's counter and goes again once.
  Future<ApiResponse> request(ApiRequest request) async {
    if (_transport == null ||
        _status.phase != ConnectionPhase.online ||
        token == null) {
      throw NotConnected(_status);
    }
    await _slots.take();
    try {
      await _pacer.take();
      final ApiResponse response = await _send(request);
      if (request.counted && response.errorCode == 'counter-replayed') {
        final Object? seen = response.error?['counter'];
        if (seen is num) _counter = math.max(_counter, seen.toInt());
        return await _send(request);
      }
      return response;
    } finally {
      _slots.release();
    }
  }

  /// [request], sent again after the server's hint while it answers
  /// `rate-limited` or `busy` with one, at most [retries] times. The last
  /// answer comes back either way, so nothing is dropped unsaid. Only for
  /// requests that are safe to repeat.
  Future<ApiResponse> requestRetrying(
    ApiRequest request, {
    int retries = retryLimit,
    math.Random? jitter,
  }) async {
    final math.Random random = jitter ?? math.Random();
    for (int attempt = 0; ; attempt++) {
      final ApiResponse response = await this.request(request);
      final Duration? wait = response.retryAfter;
      if (wait == null ||
          attempt >= retries ||
          !(response.errorCode == 'rate-limited' ||
              response.errorCode == 'busy')) {
        return response;
      }
      await delay(
        wait + Duration(milliseconds: 10 + random.nextInt(40) + attempt * 25),
      );
      if (_status.phase != ConnectionPhase.online) throw NotConnected(_status);
    }
  }

  /// Stops reconnecting and closes everything; says nothing more after.
  Future<void> dispose() async {
    await disconnect();
    _silent = true;
    await _statuses.close();
    await _events.close();
    await _tokens.close();
  }
}
