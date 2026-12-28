part of 'server_connection.dart';

/// Pairing did not produce a token: [code] is the server's error code, or
/// the [PairingFailure.code] of a failure no server answered with.
class PairingRefused implements Exception {
  const PairingRefused(this.code, this.copy, {this.retryAfter});

  /// Refused for [failure].
  PairingRefused.because(PairingFailure failure)
    : this(failure.code, ErrorCopy(failure.code, '', ''));

  final String code;
  final ErrorCopy copy;

  /// The wait a `rate-limited` answer named (the pairing limit).
  final Duration? retryAfter;

  /// The case [code] falls under, which the pairing card words apart.
  PairingFailure get failure => PairingFailure.of(code);

  @override
  String toString() => 'pairing refused: $code';
}

/// Whether a `hello` answer offers editor protocol 1.
bool speaksProtocol(Map<String, Object?> hello) {
  final Object? protocols = hello['protocols'];
  return hello['protocol'] == 1 ||
      (protocols is List<Object?> && protocols.contains(1));
}

/// Paths that set out together. Each proves the server on its own; then they
/// go on one after the other until one has won.
class _Race {
  final Completer<void> _over = Completer<void>();
  Future<void> _before = Future<void>.value();
  bool won = false;

  bool get isOver => _over.isCompleted;
  Future<void> get over => _over.future;

  /// One path made it: the others close.
  void win() {
    won = true;
    end();
  }

  void end() {
    if (!isOver) _over.complete();
  }

  /// Runs [step] after the paths that proved the server earlier. Returns null
  /// without running it when the race is over by then.
  Future<T?> turn<T extends Object>(Future<T?> Function() step) async {
    final Future<void> before = _before;
    final Completer<void> done = Completer<void>();
    _before = done.future;
    await before;
    try {
      return isOver ? null : await step();
    } finally {
      done.complete();
    }
  }

  /// [work] unless [budget] runs out ([silent]) or the race ends first. What
  /// comes after that goes to [late].
  Future<T> within<T>(
    Future<T> work,
    ConnectionPath path,
    Future<void> budget, {
    required String silent,
    void Function(T value)? late,
  }) {
    bool left = false;
    if (late != null) {
      unawaited(
        work.then((T value) {
          if (left) late(value);
        }, onError: (Object _) {}),
      );
    }
    Never leave(String code) {
      left = true;
      throw TransportFailure(path, code);
    }

    return Future.any(<Future<T>>[
      work,
      budget.then((void _) => leave(silent)),
      over.then((void _) => leave('closed')),
    ]);
  }

  /// Opens [path], then asks for the server behind it. A relay socket that
  /// never opened is the relay's fault, a silent hello the server's.
  Future<ServerTransport> open(
    Future<ServerTransport> opening,
    ConnectionPath path,
    Future<void> budget,
  ) => within(
    opening,
    path,
    budget,
    silent: path == ConnectionPath.relay ? 'relay-unreachable' : 'timeout',
    late: (ServerTransport transport) => unawaited(transport.close()),
  );
}

/// Sends `GET /v1/hello` with a fresh challenge and says whether the answer
/// proves the server pinned by [fingerprint]. A relay can echo a fingerprint,
/// and so can whoever answers at the server's address.
Future<(ApiResponse, bool)> _greet(
  ServerTransport transport,
  String fingerprint,
) async {
  final String challenge = newChallenge();
  final ApiResponse hello = await transport.send(
    ApiRequest(
      'GET',
      '/v1/hello',
      headers: <String, String>{challengeHeader: challenge},
    ),
  );
  final Object? body = hello.body;
  return (
    hello,
    hello.ok &&
        body is Map<String, Object?> &&
        body['fingerprint'] == fingerprint &&
        await verifyServerProof(
          hello.headers,
          challenge: challenge,
          fingerprint: fingerprint,
        ),
  );
}
