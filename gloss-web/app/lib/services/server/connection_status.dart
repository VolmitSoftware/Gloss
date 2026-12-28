part of 'server_connection.dart';

enum ConnectionPhase {
  /// Not connected and not trying.
  offline,

  /// Trying a path.
  connecting,

  /// Requests and the event stream work.
  online,

  /// Lost or never reached; waiting to try again.
  reconnecting,

  /// The token is missing, expired or revoked: pair again.
  needsPairing,

  /// A path answered with another server's fingerprint, or another protocol.
  /// Nothing more is tried until the user acts.
  refused,
}

class ConnectionStatus {
  const ConnectionStatus(
    this.phase, {
    this.path,
    this.attempt = 0,
    this.retryAt,
    this.problem,
    this.hello,
    this.probed = false,
  });

  /// From a reachability check of a saved server (`GET /v1/hello`), not a
  /// connection: online, connecting (checking) or offline (not reachable).
  final bool probed;

  final ConnectionPhase phase;
  final ConnectionPath? path;

  /// Failed attempts since the last time the connection was online.
  final int attempt;
  final DateTime? retryAt;

  /// Why the connection is not online, in plain words.
  final ErrorCopy? problem;

  String? get message => problem?.text;

  /// The last `hello` answer from the server.
  final Map<String, Object?>? hello;

  bool get online => phase == ConnectionPhase.online;
}

/// The request needs a connection that is not online.
class NotConnected implements Exception {
  const NotConnected(this.status);

  final ConnectionStatus status;

  @override
  String toString() => 'Not connected: ${status.message ?? status.phase.name}';
}

typedef Delay = Future<void> Function(Duration duration);

Future<void> realDelay(Duration duration) => Future<void>.delayed(duration);

/// Wait before try [attempt] when the server has been gone for [away]. Try 0
/// follows a loss: 0.2 to 1 s, so that pages that lost the same server do not
/// all come back at once. Then 1 to 5 s through the first minute, so a restart
/// is caught within seconds, and from there 10 to 30 s, or 5 s while the page
/// is [visible]. [chance] (0 to 1) takes up to half of a wait away.
Duration reconnectDelay(
  int attempt, {
  required double chance,
  Duration away = Duration.zero,
  bool visible = false,
}) {
  if (attempt == 0) return Duration(milliseconds: 200 + (800 * chance).round());
  const List<int> early = <int>[1, 1, 2, 2, 3, 3, 4, 5];
  final int seconds;
  if (away < const Duration(minutes: 1)) {
    seconds = early[math.min(attempt, early.length) - 1];
  } else {
    final int late = (away.inSeconds - 60) ~/ 30;
    seconds = math.min(visible ? 5 : 30, 5 << math.min(late + 1, 3));
  }
  return Duration(milliseconds: (seconds * 500 * (1 + chance)).round());
}

/// The tab is in front, by [PageActivity].
bool pageVisible() => !PageActivity.hidden;

/// How many times a `rate-limited` or `busy` answer is retried.
const int retryLimit = 5;

/// Authorized requests one connection keeps in flight. The server allows 8
/// per token and answers the ninth `429`; two stay free for the direct-path
/// probe.
const int maxRequestsInFlight = 6;

/// Waits between direct-path probes while on the relay: the last one repeats.
const List<Duration> defaultProbeIntervals = <Duration>[
  Duration(seconds: 15),
  Duration(seconds: 30),
  Duration(seconds: 60),
];
