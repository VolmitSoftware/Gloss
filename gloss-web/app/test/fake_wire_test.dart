/// The wire of the pretend server, asked without a port: hello, pairing, the
/// end of a token, and what counts as a document that runs commands.
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:test/test.dart';

import '../tool/fake_server/api.dart';
import '../tool/fake_server/events.dart';
import '../tool/fake_server/identity.dart';
import '../tool/fake_server/kinds.dart';
import '../tool/fake_server/protocol.dart';
import '../tool/fake_server/tokens.dart';

const String _editor = 'https://gloss.volmitsoftware.com';

void main() {
  late FakeApi api;
  int counter = 0;

  setUp(() {
    api = FakeApi(
      dataDirectory: null,
      allowedOrigins: const <String>[_editor],
      serverName: 'Twin Peaks',
      catalogPageSize: 1000,
      requestsPerSecond: 1000,
      pairAttemptsPerMinute: 1000,
    );
  });

  Future<FakeResponse> ask(
    String method,
    String target, {
    String? token,
    Object? body,
    String? origin = _editor,
    Transport transport = Transport.direct,
    Map<String, String> headers = const <String, String>{},
  }) => api.handle(
    FakeRequest(
      transport: transport,
      method: method,
      target: target,
      body: body,
      headers: <String, String>{
        'origin': ?origin,
        if (token != null) 'authorization': 'Bearer $token',
        ...headers,
      },
    ),
  );

  (String, String) link({
    List<String>? scopes,
    List<String> folders = const <String>[],
    String? label,
  }) {
    final (WaitingLink waiting, String secret) = api.tokens.pair(
      scopes ?? defaultScopes,
      folders,
      label,
      null,
      const Duration(days: 7),
    );
    return (waiting.tokenId, secret);
  }

  Future<FakeResponse> exchange((String, String) link) => ask(
    'POST',
    '/v1/pair',
    body: <String, Object?>{'tokenId': link.$1, 'secret': link.$2},
  );

  Future<String> paired({List<String>? scopes, String? label}) async =>
      _body(await exchange(link(scopes: scopes, label: label)))['token']!
          as String;

  Future<FakeResponse> publish(String token, List<Object?> documents) => ask(
    'POST',
    '/v1/changes',
    token: token,
    headers: <String, String>{'x-gloss-counter': '${++counter}'},
    body: <String, Object?>{
      'idempotencyKey': 'publish-${counter.toString().padLeft(16, '0')}',
      'documents': documents,
    },
  );

  Map<String, Object?> put(String kind, String id, Object json) =>
      <String, Object?>{
        'op': 'put',
        'kind': kind,
        'id': id,
        'baseHash': api.store.document(kindNamed(kind)!, id)?.hash,
        'json': json is String ? json : jsonEncode(json),
      };

  group('hello', () {
    for (final Transport transport in Transport.values) {
      test('proves the server on the ${transport.name} path', () async {
        final String challenge = randomText(32);
        final FakeResponse hello = await ask(
          'GET',
          '/v1/hello',
          transport: transport,
          headers: <String, String>{'x-gloss-challenge': challenge},
        );
        final String key = hello.headers[serverKeyHeader]!;
        expect(key, fakeServerKey);
        expect(
          await Ed25519().verify(
            utf8.encode('$editorProofPrefix$challenge'),
            signature: Signature(
              base64Url.decode(
                base64Url.normalize(hello.headers[proofHeader]!),
              ),
              publicKey: SimplePublicKey(
                base64Url.decode(base64Url.normalize(key)),
                type: KeyPairType.ed25519,
              ),
            ),
          ),
          isTrue,
        );
      });
    }

    test('answers without a proof when the challenge is none', () async {
      for (final Map<String, String> headers in <Map<String, String>>[
        const <String, String>{},
        const <String, String>{'x-gloss-challenge': 'short'},
      ]) {
        final FakeResponse hello = await ask(
          'GET',
          '/v1/hello',
          headers: headers,
        );
        expect(hello.status, 200);
        expect(hello.headers.containsKey(proofHeader), isFalse);
      }
    });

    test('the page may read the proof', () async {
      final FakeResponse hello = await ask('GET', '/v1/hello');
      expect(
        hello.headers['Access-Control-Expose-Headers'],
        'ETag, Retry-After, X-Gloss-Server-Key, X-Gloss-Proof',
      );
    });
  });

  test('a page from elsewhere hears why it is refused', () async {
    const String elsewhere = 'https://example.org';
    final FakeResponse preflight = await ask(
      'OPTIONS',
      '/v1/hello',
      origin: elsewhere,
    );
    expect(preflight.status, 204);
    expect(preflight.headers['Access-Control-Allow-Origin'], elsewhere);
    final FakeResponse refused = await ask(
      'GET',
      '/v1/hello',
      origin: elsewhere,
    );
    expect(_code(refused), 'origin-not-allowed');
    expect(refused.headers['Access-Control-Allow-Origin'], elsewhere);
  });

  group('a link', () {
    test('that was used says so to whoever has its secret', () async {
      final (String, String) made = link();
      expect((await exchange(made)).status, 200);
      expect(_code(await exchange(made)), 'pairing-used');
      expect(
        _code(await exchange((made.$1, randomText(32)))),
        'pairing-invalid',
      );
    });

    test('that was revoked says so', () async {
      final (String, String) made = link();
      api.tokens.revoke(made.$1);
      expect(_code(await exchange(made)), 'pairing-revoked');
    });

    test('that expired says so each time', () async {
      final (String, String) made = link();
      api.tokens.expireNow(made.$1);
      expect(_code(await exchange(made)), 'pairing-expired');
      expect(_code(await exchange(made)), 'pairing-expired');
    });
  });

  group('a token', () {
    test('leaves out a label it does not have', () async {
      final String plain = await paired(label: '');
      final String named = await paired(label: 'laptop');
      expect(
        _body(await ask('GET', '/v1/token', token: plain)),
        isNot(contains('label')),
      );
      expect(
        _body(await ask('GET', '/v1/token', token: named))['label'],
        'laptop',
      );
    });

    test('ends itself, without a counter, as often as asked', () async {
      final String token = await paired();
      final List<Map<String, Object?>> heard = <Map<String, Object?>>[];
      bool closed = false;
      api.openEvents(
        FakeRequest(
          transport: Transport.direct,
          method: 'GET',
          target: '/v1/events',
          headers: <String, String>{'authorization': 'Bearer $token'},
        ),
        StreamPath.direct,
        heard.add,
        () => closed = true,
      );
      for (int turn = 0; turn < 2; turn++) {
        final FakeResponse gone = await ask(
          'DELETE',
          '/v1/token',
          token: token,
        );
        expect((gone.status, gone.body), (204, null));
      }
      expect(heard.last, containsPair('reason', 'token-revoked'));
      expect(closed, isTrue);
      expect(
        _code(await ask('GET', '/v1/catalog', token: token)),
        'token-revoked',
      );
      expect(_code(await ask('DELETE', '/v1/token')), 'unauthorized');
    });
  });

  group('publish:commands', () {
    const Map<String, Object?> asServer = <String, Object?>{
      'type': 'command',
      'source': 'server',
      'command': 'op Eve',
    };
    const Map<String, Object?> asPlayer = <String, Object?>{
      'type': 'command',
      'command': 'spawn',
    };
    Map<String, Object?> menu(Map<String, Object?> action) => <String, Object?>{
      'components': <Object?>[
        <String, Object?>{
          'id': 'go',
          'actions': <Object?>[action],
        },
      ],
    };

    Future<void> refuses(List<Object?> documents, List<String> named) async {
      final FakeResponse answer = await publish(await paired(), documents);
      expect(_code(answer), 'scope-missing');
      expect(_error(answer)['scope'], 'publish:commands');
      expect(_error(answer)['documents'], named);
      final FakeResponse allowed = await publish(
        await paired(scopes: allScopes),
        documents,
      );
      expect(_body(allowed)['status'], 'applied');
    }

    test('a menu that runs a command as the console', () async {
      await refuses(
        <Object?>[put('menu', 'gift', menu(asServer))],
        <String>['menu gift'],
      );
    });

    test('not a menu that runs one as the player', () async {
      final FakeResponse answer = await publish(await paired(), <Object?>[
        put('menu', 'home', menu(asPlayer)),
      ]);
      expect(_body(answer)['status'], 'applied');
    });

    test('a behavior with any command', () async {
      await refuses(
        <Object?>[
          put('behavior', 'greet', <String, Object?>{
            'schemaVersion': 1,
            'revision': 1,
            'actions': <Object?>[asPlayer],
          }),
        ],
        <String>['behavior greet'],
      );
    });

    test('a document that takes its commands from a preset', () async {
      final String owner = await paired(scopes: allScopes);
      expect(
        _body(
          await publish(owner, <Object?>[
            put('presets', 'presets', <String, Object?>{
              'schemaVersion': 1,
              'revision': 1,
              'presets': <String, Object?>{
                'menus': <String, Object?>{
                  'paid': <String, Object?>{'values': menu(asServer)},
                },
              },
            }),
          ]),
        )['status'],
        'applied',
      );
      await refuses(
        <Object?>[
          put('menu', 'gift', const <String, Object?>{'preset': 'paid'}),
        ],
        <String>['menu gift'],
      );
    });

    test('every document that uses a changed preset', () async {
      final String owner = await paired(scopes: allScopes);
      Map<String, Object?> presets(Map<String, Object?> values, int revision) =>
          <String, Object?>{
            'schemaVersion': 1,
            'revision': revision,
            'presets': <String, Object?>{
              'menus': <String, Object?>{
                'paid': <String, Object?>{'values': values},
              },
            },
          };
      await publish(owner, <Object?>[
        put('presets', 'presets', presets(const <String, Object?>{}, 1)),
        put('menu', 'gift', const <String, Object?>{'preset': 'paid'}),
      ]);
      await refuses(
        <Object?>[put('presets', 'presets', presets(menu(asServer), 1))],
        <String>['menu gift', 'presets presets'],
      );
    });

    test('a document that names a field twice', () async {
      await refuses(
        <Object?>[
          put('menu', 'twice', '{"title":"a","components":[],"title":"b"}'),
        ],
        <String>['menu twice'],
      );
    });
  });
}

Map<String, Object?> _body(FakeResponse response) =>
    response.body! as Map<String, Object?>;

Map<String, Object?> _error(FakeResponse response) =>
    _body(response)['error']! as Map<String, Object?>;

String _code(FakeResponse response) => _error(response)['code']! as String;
