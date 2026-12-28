import 'dart:convert';

import 'package:gloss_editor/mcp/surface.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:mcp_link/mcp_link.dart';
import 'package:test/test.dart';

import 'editor_fixture.dart';
import 'memory_host.dart';
import 'screen_driver.dart';

/// The browser behind the page's side of MCP. Its sockets lead to the test.
final class TestLink implements LinkHost {
  String? key;
  Permission allowed = Permission.granted;
  final List<TestSocket> sockets = <TestSocket>[];

  @override
  String origin = 'https://gloss.test';
  @override
  bool reaches = true;
  @override
  bool windows = false;
  @override
  bool typing = false;

  @override
  String? readKey() => key;
  @override
  void writeKey(String value) => key = value;

  @override
  LinkSocket dial(Uri address, SocketEvents events) {
    final TestSocket socket = TestSocket(events);
    sockets.add(socket);
    return socket;
  }

  @override
  Future<Permission> permission() async => allowed;

  @override
  void watch({
    required void Function() permission,
    required void Function() returned,
  }) {}

  @override
  void dispose() {}
}

final class TestSocket implements LinkSocket {
  TestSocket(this._events);

  final SocketEvents _events;
  final List<Json> sent = <Json>[];
  bool closed = false;

  @override
  void send(String text) => sent.add(jsonDecode(text) as Json);

  @override
  void close() => end(1000);

  void end([int code = 1006]) {
    if (closed) return;
    closed = true;
    _events.closed(code);
  }

  void say(Json message) => _events.heard(jsonEncode(message));

  /// The program's half of the handshake.
  void shake(String key) {
    final String nonce = newSecret();
    _events.opened();
    say(<String, Object?>{'type': 'challenge', 'nonce': nonce});
    say(<String, Object?>{
      'type': 'welcome',
      'proof': proofOf(
        key: key,
        editor: glossSurface.id,
        role: 'hub',
        theirs: sent.first['nonce']! as String,
        own: nonce,
      ),
      'surface': glossSurface.mark,
      'version': glossSurface.version,
    });
  }
}

/// A program that calls the tools, over the handshake and the real desk.
extension Program on ScreenDriver {
  Future<void> allow(Access access) async {
    page.run(() => session.mcp.link.choose(access));
    // The page leaves a pause between two connections.
    await wait(const Duration(seconds: 3));
    if (access == Access.off || session.mcp.link.state == LinkState.connected) {
      return;
    }
    page.run(() => host.link.sockets.last.shake(host.link.key!));
    await settle();
    expect(session.mcp.link.state, LinkState.connected);
  }

  Future<Json> _ask(String tool, Json arguments) async {
    final TestSocket socket = host.link.sockets.last;
    final int id = socket.sent.length;
    page.run(
      () => socket.say(<String, Object?>{
        'type': 'call',
        'id': id,
        'tool': 'gloss_$tool',
        'arguments': arguments,
      }),
    );
    late Json answer;
    await until(() {
      for (final Json message in socket.sent) {
        if (message['type'] == 'answer' && message['id'] == id) {
          answer = message;
          return true;
        }
      }
      return false;
    }, orElse: 'gloss_$tool gave no answer.');
    return answer;
  }

  /// What the tool answers.
  Future<Json> call(
    String tool, [
    Json arguments = const <String, Object?>{},
  ]) async {
    final Json answer = await _ask(tool, arguments);
    expect(answer['error'], isNull, reason: 'gloss_$tool $arguments');
    return answer['data']! as Json;
  }

  /// Why the tool does nothing.
  Future<String> refusal(
    String tool, [
    Json arguments = const <String, Object?>{},
  ]) async {
    final Json answer = await _ask(tool, arguments);
    expect(answer['error'], isA<String>(), reason: 'gloss_$tool $answer');
    return answer['error']! as String;
  }

  Future<String> revision() async =>
      (await call('project'))['revision']! as String;

  /// One change of `gloss_edit`.
  Future<Json> change(
    String path,
    String op,
    String at, {
    Object? value,
    bool dryRun = false,
  }) async => call('edit', <String, Object?>{
    'revision': await revision(),
    'changes': <Json>[
      <String, Object?>{
        'path': path,
        'op': op,
        if (at.isNotEmpty) 'at': at,
        if (op != 'remove') 'value': value,
      },
    ],
    if (dryRun) 'dryRun': true,
  });
}

/// Documents by their id.
typedef TestDocuments = Map<String, (WorkspaceDocKind, Json)>;

/// The fixture of [kind] with [changes].
(WorkspaceDocKind, Json) fixture(
  WorkspaceDocKind kind, [
  Json changes = const <String, Object?>{},
]) => (
  kind,
  <String, Object?>{...jsonDecode(fixtureText(kind)) as Json, ...changes},
);

/// The editor with [documents], the first one open, and a program that has
/// [access].
Future<ScreenDriver> screenWith(
  TestDocuments documents, {
  Access access = Access.read,
  EditorMode mode = EditorMode.advanced,
}) async {
  final MemoryHost host = MemoryHost();
  final Workspace workspace = await Workspace.open(
    repository: host.openWorkspaces(),
  );
  for (final MapEntry<String, (WorkspaceDocKind, Json)> each
      in documents.entries.toList().reversed) {
    workspace.create(
      title: each.key.split('/').last,
      runtimeId: each.key,
      kind: each.value.$1,
      json: jsonEncode(each.value.$2),
    );
  }
  await workspace.writesSettled;
  workspace.dispose();
  final ScreenDriver screen = await ScreenDriver.open(host: host, mode: mode);
  await screen.allow(access);
  return screen;
}
