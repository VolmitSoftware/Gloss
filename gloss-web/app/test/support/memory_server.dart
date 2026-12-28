import 'dart:async';
import 'dart:convert';

import 'package:gloss_editor/services/storage_service.dart';
import 'package:gloss_editor/services/server/transport.dart';
import 'package:gloss_editor/services/tab_lock.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/state/workspace_repository.dart';

import '../../tool/fake_server/api.dart';
import '../../tool/fake_server/events.dart' show StreamPath;
import '../../tool/fake_server/identity.dart';
import '../../tool/fake_server/kinds.dart';
import '../../tool/fake_server/protocol.dart'
    show FakeRequest, FakeResponse, Transport;
import 'memory_host.dart';
import 'screen_driver.dart';

/// A Gloss server that answers inside the test, without a port. It has the
/// small set of documents that the pretend server starts with.
///
/// ```dart
/// final MemoryServer server = MemoryServer();
/// final ScreenDriver screen = await server.open();
/// ```
final class MemoryServer {
  final FakeApi api = FakeApi(
    dataDirectory: null,
    allowedOrigins: const <String>['https://gloss.volmitsoftware.com'],
    serverName: 'Twin Peaks',
    catalogPageSize: 1000,
    requestsPerSecond: 100000,
    pairAttemptsPerMinute: 1000,
  );
  final List<_MemoryPath> _paths = <_MemoryPath>[];

  /// The page that talks to this server. What the server does is heard there
  /// at once, on the clock of that page.
  ScreenDriver? _screen;
  void _act(void Function() deed) {
    final ScreenDriver? screen = _screen;
    screen == null ? deed() : screen.page.run(deed);
  }

  /// Why nothing gets through, such as `unreachable` or `origin-not-allowed`.
  /// Null while the server answers.
  String? get trouble => _trouble;
  String? _trouble;
  set trouble(String? trouble) {
    _trouble = trouble;
    if (trouble != null) dropAll(null);
  }

  /// Whether the relay of its links answers.
  bool relayAnswers = true;

  /// How long the page waits before it hears that nothing gets through.
  Duration silence = Duration.zero;

  /// Whether the server finds a fault in every document that is published.
  bool rejects = false;

  /// The server ends every open connection, with the [reason] it gives.
  void dropAll(String? reason) => _act(() {
    for (final _MemoryPath path in _paths.toList()) {
      path.drop(reason);
    }
  });

  /// A host whose connections lead here.
  MemoryHost host({
    MemoryStorage? storage,
    TabLock tabs = const SoleTabLock(),
    WorkspaceRepository Function()? workspaces,
  }) => MemoryHost(
    storage: storage,
    tabs: tabs,
    workspaces: workspaces,
    connect: connect,
  );

  Future<ServerTransport> connect(
    ConnectionPath path,
    String url,
    String fingerprint,
  ) async {
    if (_trouble case final String code) {
      await Future<void>.delayed(silence);
      throw TransportFailure(path, code);
    }
    if (path == ConnectionPath.relay && !relayAnswers) {
      throw TransportFailure(path, 'relay-unreachable');
    }
    final _MemoryPath made = _MemoryPath(path, this);
    _paths.add(made);
    return made;
  }

  /// A pairing link that nobody has used. Its time has [passed] where the
  /// clock of the browser runs ahead; with [ended] the server says so too.
  String code({
    Duration lifetime = const Duration(days: 7),
    List<String> scopes = const <String>[],
    List<String> folders = const <String>[],
    bool passed = false,
    bool ended = false,
    bool relay = false,
  }) {
    final (link, String secret) = api.tokens.pair(
      orderedScopes(scopes),
      folders,
      null,
      null,
      lifetime,
    );
    if (ended) api.tokens.expireNow(link.tokenId);
    return pairingCode(
      directUrl: 'http://127.0.0.1:9799',
      relayUrl: relay ? 'wss://relay.example.net' : null,
      tokenId: link.tokenId,
      secret: secret,
      expiresAt: passed || ended
          ? DateTime.now().subtract(const Duration(minutes: 5))
          : link.expires,
      label: null,
      serverName: api.serverName,
      scopes: orderedScopes(scopes),
      folders: folders,
    );
  }

  /// How often the server was asked for [route], such as `DELETE /v1/token`.
  int asked(String route) => api.requestCounts[route] ?? 0;

  /// Somebody on the server changes a document, or deletes it with null.
  void edit(String kind, String id, Object? json) =>
      _act(() => api.serverEdit(kindNamed(kind)!, id, json, 'server'));

  /// The pairing ends on the server.
  void revoke() => _act(() => api.tokens.revoke('all'));

  /// Pairs [host] with this server and opens the server's workspace.
  Future<ScreenDriver> open({
    MemoryHost? host,
    double width = 1440,
    Duration lifetime = const Duration(days: 7),
    List<String> scopes = const <String>[],
    List<String> folders = const <String>[],
    bool tour = false,
  }) async {
    final ScreenDriver screen = await ScreenDriver.open(
      host: host ?? this.host(),
      address: '#/',
      width: width,
      tour: tour,
    );
    _screen = screen;
    String? id;
    screen.page.run(() async {
      id = await screen.session.servers.pair(
        code(lifetime: lifetime, scopes: scopes, folders: folders),
        remember: true,
        client: 'Test',
      );
    });
    await screen.until(() => id != null, orElse: 'The pairing never ended.');
    screen.page.run(() => screen.session.go('#/server/$id'));
    await screen.until(
      () =>
          screen.session.open?.isServer == true &&
          screen.session.attention.connection?.$1 == 'Online',
      orElse: 'The server never answered.',
    );
    return screen;
  }
}

final class _MemoryPath implements ServerTransport {
  _MemoryPath(this.path, this.server);

  @override
  final ConnectionPath path;
  final MemoryServer server;
  final List<_MemoryStream> _streams = <_MemoryStream>[];
  bool _closed = false;

  void _open() {
    final String? code = _closed ? 'unreachable' : server.trouble;
    if (code != null) throw TransportFailure(path, code);
  }

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    _open();
    final FakeResponse answer = await server.api.handle(
      FakeRequest(
        transport: Transport.direct,
        method: request.method,
        target: request.path,
        headers: request.headers,
        // As it would arrive: without the types of this side.
        body: _asSent(request),
      ),
    );
    _open();
    return ApiResponse(
      answer.status,
      answer.body == null ? null : jsonDecode(jsonEncode(answer.body)),
      headers: answer.headers,
      path: path,
    );
  }

  Object? _asSent(ApiRequest request) {
    if (request.body == null) return null;
    final Object? body = jsonDecode(jsonEncode(request.body));
    if (server.rejects && body is Map && body['documents'] is List) {
      for (final Object? change in body['documents'] as List<Object?>) {
        (change! as Map<String, Object?>)['json'] = '[]';
      }
    }
    return body;
  }

  @override
  Future<EventSubscription> subscribe(String token) async {
    _open();
    final _MemoryStream stream = _MemoryStream();
    final EventsOpened opened = server.api.openEvents(
      FakeRequest(
        transport: Transport.direct,
        method: 'GET',
        target: '/v1/events',
        headers: <String, String>{'authorization': 'Bearer $token'},
      ),
      StreamPath.direct,
      stream.emit,
      () => stream.end(null),
    );
    final Map<String, Object?>? first = opened.open;
    if (first == null) {
      final Object? error =
          (opened.response.body! as Map<String, Object?>)['error'];
      throw StreamRefused(
        opened.response.status,
        '${(error! as Map<String, Object?>)['code']}',
      );
    }
    stream.onEnd = opened.remove;
    _streams.add(stream);
    scheduleMicrotask(() => stream.emit(first));
    return stream;
  }

  void drop(String? reason) {
    for (final _MemoryStream stream in _streams.toList()) {
      stream.end(reason);
    }
    _streams.clear();
  }

  @override
  Future<void> close() async {
    _closed = true;
    drop(null);
  }
}

final class _MemoryStream implements EventSubscription {
  final StreamController<Map<String, Object?>> _events =
      StreamController<Map<String, Object?>>();
  void Function()? onEnd;

  @override
  String? closeReason;

  void emit(Map<String, Object?> event) {
    if (_events.isClosed) return;
    if (event['type'] == 'closing') closeReason = '${event['reason']}';
    _events.add(jsonDecode(jsonEncode(event)) as Map<String, Object?>);
  }

  void end(String? reason) {
    if (_events.isClosed) return;
    closeReason ??= reason;
    onEnd?.call();
    unawaited(_events.close());
  }

  @override
  Stream<Map<String, Object?>> get events => _events.stream;

  @override
  Future<void> cancel() async => end(null);
}

/// Another tab has every workspace until [letGo] or a take over.
final class OtherTab implements TabLock {
  final Map<String, TabLockEvents> _asked = <String, TabLockEvents>{};
  bool _held = true;

  @override
  void hold(String name, TabLockEvents events) {
    _asked[name] = events;
    _held ? events.onWaiting() : events.onHeld();
  }

  @override
  void takeOver(String name) {
    _held = false;
    _asked[name]?.onHeld();
  }

  @override
  void release(String name) => _asked.remove(name);

  /// The other tab closes.
  void letGo() {
    _held = false;
    for (final TabLockEvents events in _asked.values.toList()) {
      events.onHeld();
    }
  }
}
