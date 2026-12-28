import 'dart:async';

import 'package:gloss_editor/services/server/error_copy.dart';
import 'package:gloss_editor/services/server/server_connection.dart';
import 'package:gloss_editor/services/server/server_profiles.dart';
import 'package:gloss_editor/services/server/transport.dart';
import 'package:test/test.dart';

import 'support/fake_transport.dart';

/// Both ways to a server set out together: the first that proves it wins.
void main() {
  late FakeNetwork network;
  late Waits waits;
  late ServerConnection connection;
  late double chance;

  ServerConnection make([ServerProfile profile = bothPaths]) =>
      ServerConnection(
        profile: profile,
        token: liveServerToken,
        open: network.open,
        delay: waits.call,
        handshakeTimeout: handshakeBudget,
        visible: () => true,
        chance: () => chance,
      );

  setUp(() {
    network = FakeNetwork(serverHandler());
    waits = Waits();
    chance = 0;
    connection = make();
  });

  tearDown(() => connection.dispose());

  group('connecting', () {
    test('should not wait for an address that does not answer', () async {
      network.silent.add(ConnectionPath.direct);
      await connection.connect();
      expect(connection.status.path, ConnectionPath.relay);
      expect(network.opened.take(2), <ConnectionPath>[
        ConnectionPath.direct,
        ConnectionPath.relay,
      ]);
    });

    test('should not wait for a relay that does not answer', () async {
      network.silent.add(ConnectionPath.relay);
      await connection.connect();
      expect(connection.status.path, ConnectionPath.direct);
    });

    test('should close the way that came second and open one stream', () async {
      await connection.connect();
      await settle();
      expect(connection.status.path, ConnectionPath.direct);
      expect(network.streams, hasLength(1));
      expect(network.transportOn(ConnectionPath.direct).closed, isFalse);
      for (final FakeTransport transport in network.transports) {
        expect(transport.closed, transport.path == ConnectionPath.relay);
      }
    });

    test('should close a way that opens after the other has won', () async {
      final Completer<void> opens = Completer<void>();
      connection = ServerConnection(
        profile: bothPaths,
        token: liveServerToken,
        open: (ConnectionPath path, String url) async {
          if (path == ConnectionPath.relay) await opens.future;
          return network.open(path, url);
        },
        delay: waits.call,
        handshakeTimeout: handshakeBudget,
      );
      await connection.connect();
      opens.complete();
      await settle();
      expect(network.transportOn(ConnectionPath.relay).closed, isTrue);
      expect(connection.status.path, ConnectionPath.direct);
    });

    test(
      'should go on over the relay when the address belongs to another server',
      () async {
        network.pathHandlers[ConnectionPath.direct] = serverHandler(
          fingerprint: 'sha256:${'0' * 64}',
        );
        await connection.connect();
        expect(connection.status.phase, ConnectionPhase.online);
        expect(connection.status.path, ConnectionPath.relay);
      },
    );

    test('should keep trying when one way has another server and the other is silent', () async {
      network.pathHandlers[ConnectionPath.direct] = serverHandler(
        fingerprint: 'sha256:${'0' * 64}',
      );
      network.down.add(ConnectionPath.relay);
      await connection.connect();
      expect(connection.status.phase, ConnectionPhase.reconnecting);
      expect(connection.status.problem, transportCopy('wrong-server'));
    });

    test(
      'should send the stream over the second way when the first refuses it',
      () async {
        network.closeBeforeOpen[ConnectionPath.direct] = '4503 busy';
        await connection.connect();
        expect(connection.status.path, ConnectionPath.relay);
        expect(
          network.streams.map(
            ((ConnectionPath, FakeSubscription) stream) => stream.$1,
          ),
          <ConnectionPath>[ConnectionPath.direct, ConnectionPath.relay],
        );
      },
    );

    test('should go online the moment the server is back on the relay though its address is silent', () async {
      network.silent.add(ConnectionPath.direct);
      network.serverOnRelay = false;
      final Future<void> round = connection.connect();
      await settle();
      expect(connection.status.phase, ConnectionPhase.connecting);
      network.serverReturns();
      await round;
      expect(connection.status.path, ConnectionPath.relay);
      expect(
        network.opened.where(
          (ConnectionPath path) => path == ConnectionPath.relay,
        ),
        hasLength(1),
        reason: 'the open relay connection goes on',
      );
    });

    test(
      'should close both ways when the connection is not wanted any more',
      () async {
        network.gate = (ConnectionPath path, ApiRequest request) =>
            Completer<void>().future;
        final Future<void> round = connection.connect();
        await settle();
        expect(network.transports, hasLength(2));
        await connection.disconnect();
        await round;
        await settle();
        expect(
          network.transports.every(
            (FakeTransport transport) => transport.closed,
          ),
          isTrue,
        );
        expect(connection.status.phase, ConnectionPhase.offline);
      },
    );
  });

  group('after a loss', () {
    /// What the page waits for once the connection of [profile] is lost.
    Future<Duration> waitAfterLoss(double by, ServerProfile profile) async {
      chance = by;
      connection = make(profile);
      await connection.connect();
      await network.lastStream.end();
      await settle();
      expect(connection.status.phase, ConnectionPhase.reconnecting);
      return waits.durations.single;
    }

    for (final (String way, ServerProfile profile) in <(String, ServerProfile)>[
      ('relay', relayOnly),
      ('address', directOnly),
    ]) {
      test(
        'should wait 0.2 to 1 second by chance before it asks the $way again',
        () async {
          expect(
            await waitAfterLoss(0, profile),
            const Duration(milliseconds: 200),
          );
          waits.releaseAll();
          await settle();
          expect(connection.status.phase, ConnectionPhase.online);
          await connection.dispose();
          expect(await waitAfterLoss(1, profile), const Duration(seconds: 1));
        },
      );
    }

    test('should wait the growing pauses after that try', () async {
      await waitAfterLoss(1, relayOnly);
      network.down.add(ConnectionPath.relay);
      final List<int> ladder = <int>[];
      for (int round = 0; round < 4; round++) {
        waits.releaseAll();
        await settle();
        ladder.add(waits.durations.single.inSeconds);
      }
      expect(ladder, <int>[1, 1, 2, 2]);
    });

    test('should try at once when asked during the wait', () async {
      await waitAfterLoss(1, relayOnly);
      connection.retryNow();
      await settle();
      expect(connection.status.phase, ConnectionPhase.online);
    });
  });

  group('pairing', () {
    setUp(() => network.handler = pairingServer());

    Future<void> pair() => pairServer(
      fakePayload(
        directUrl: 'http://127.0.0.1:9799',
        relayUrl: 'ws://127.0.0.1:9797',
      ),
      network.open,
    );

    test('should not wait for an address that does not answer', () async {
      network.silent.add(ConnectionPath.direct);
      await pair();
      expect(network.sentTo('/v1/pair').single.$1, ConnectionPath.relay);
    });

    test('should send the secret over one way and close both', () async {
      await pair();
      await settle();
      expect(network.sentTo('/v1/pair'), hasLength(1));
      expect(
        network.transports.every((FakeTransport transport) => transport.closed),
        isTrue,
      );
    });

    test(
      'should send the secret over the second way when the first breaks',
      () async {
        network.pathHandlers[ConnectionPath.direct] = serverHandler(
          rest: (ApiRequest request) =>
              throw const TransportFailure(ConnectionPath.direct, 'dropped'),
        );
        await pair();
        expect(
          network
              .sentTo('/v1/pair')
              .map(((ConnectionPath, ApiRequest) sent) => sent.$1),
          <ConnectionPath>[ConnectionPath.direct, ConnectionPath.relay],
        );
      },
    );
  });
}
