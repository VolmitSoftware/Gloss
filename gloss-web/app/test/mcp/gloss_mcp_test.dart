import 'dart:convert';
import 'dart:typed_data';

import 'package:gloss_editor/host/app_files.dart';
import 'package:gloss_editor/host/page_pictures.dart';
import 'package:gloss_editor/mcp/surface.dart';
import 'package:gloss_editor/services/server/server_profiles.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:mcp_link/mcp_link.dart';
import 'package:test/test.dart';

import '../../../mcp_link/tool/build.dart';
import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/memory_server.dart';
import '../support/screen_driver.dart';
import '../support/test_link.dart';

const String _mark = 'Agent access (MCP)';

/// Every call that only reads, with each kind that it can be asked for.
List<(String, Json)> _reads(String path) => <(String, Json)>[
  for (final McpTool tool in glossSurface.tools)
    if (!tool.edits && tool.arguments.values.every((Arg each) => !each.needed))
      (tool.name, const <String, Object?>{}),
  for (final String kind in catalogKinds)
    ('catalog', <String, Object?>{'kind': kind}),
  for (final String tool in <String>[
    'read',
    'references',
    'validate',
    'render',
    'play',
  ])
    (tool, <String, Object?>{'path': path}),
  ('search', const <String, Object?>{'query': 'a'}),
  ('schema', const <String, Object?>{'kind': 'menu'}),
];

/// The files of the page, with the program that the build puts there.
final class _FilesWithProgram extends AppFiles {
  const _FilesWithProgram();

  static const DiskFiles _disk = DiskFiles();

  @override
  Future<Uint8List> read(String path) async => path == glossSurface.file
      ? Uint8List.fromList(utf8.encode(programOf(glossSurface)))
      : _disk.read(path);

  @override
  Future<String> picture(String path) => _disk.picture(path);
}

void main() {
  test('should be off after the start', () async {
    final ScreenDriver screen = await ScreenDriver.open();
    expect(screen.session.mcp.link.access, Access.off);
    expect(screen.host.link.sockets, isEmpty);
    expect(screen.host.link.key, isNull);
  });

  test(
    'should show no key, token or address in an answer, and send nothing',
    () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await server.open();
      await screen.allow(Access.edit);
      final String serverId = screen.session.open!.serverId!;
      final ServerProfile profile = screen.session.servers.server(serverId)!;
      final Json known = jsonDecode(jsonEncode(profile.toJson())) as Json;
      final List<String> secrets = <String>[
        screen.host.link.key!,
        '127.0.0.1',
        for (final MapEntry<String, Object?> each in known.entries)
          if (each.value case final String text
              when text.length > 11 && each.key != 'name')
            text,
      ];
      expect(secrets.length, greaterThan(3), reason: '${known.keys}');
      final Json menu =
          ((await screen.call('list', <String, Object?>{
                        'kind': 'menu',
                      }))['items']!
                      as List<Object?>)
                  .first!
              as Json;
      final String path = menu['path']! as String;
      screen.host.pagePictures.onPage = PagePicture(Uint8List(8), 800, 500);
      final List<Json> answers = <Json>[
        for (final (String tool, Json arguments) in _reads(path))
          await screen.call(tool, arguments),
        await screen.change(path, 'add', '/note', value: 'x'),
        await screen.call('project'),
      ];
      for (final Json each in answers) {
        final String text = jsonEncode(each);
        for (final String secret in secrets) {
          expect(text, isNot(contains(secret)));
        }
      }
      expect((answers.last['server']! as Json)['waitsForPublish'], 1);
      expect(
        screen.session.open!.sync!.pendingChangeCount,
        1,
        reason: 'The change waits in the browser.',
      );
    },
  );

  test('should end with another workspace and forget the steps', () async {
    final ScreenDriver screen = await ScreenDriver.open(
      host: await fixtureHost(
        kinds: const <WorkspaceDocKind>[WorkspaceDocKind.menu],
      ),
    );
    await screen.allow(Access.edit);
    await screen.change('menus/menu.json', 'add', '/note', value: 'x');
    final TestSocket socket = screen.host.link.sockets.last;
    screen.page.run(() => screen.session.reload());
    await screen.settle();
    expect(screen.session.mcp.link.access, Access.off);
    expect(socket.closed, isTrue);
    await screen.allow(Access.edit);
    expect(
      await screen.refusal('undo', <String, Object?>{
        'revision': await screen.revision(),
      }),
      'No matching edit for this revision.',
    );
  });

  test('should end when the person goes back to Start', () async {
    final ScreenDriver screen = await ScreenDriver.open(
      host: await fixtureHost(
        kinds: const <WorkspaceDocKind>[WorkspaceDocKind.menu],
      ),
    );
    await screen.allow(Access.read);
    screen.page.run(() => screen.session.go('#/'));
    await screen.settle();
    expect(screen.session.mcp.link.access, Access.off);
  });

  test('should stay through edits and news of the server', () async {
    final MemoryServer server = MemoryServer();
    final ScreenDriver screen = await server.open();
    await screen.allow(Access.read);
    server.edit(
      'hologram',
      'news',
      jsonDecode(fixtureText(WorkspaceDocKind.hologram)),
    );
    await screen.until(
      () => screen.session.open!.workspace.docs.any(
        (WorkspaceDoc each) => each.runtimeId == 'news',
      ),
    );
    expect(screen.session.mcp.link.access, Access.read);
  });

  test('should have no mark without a workspace', () async {
    final ScreenDriver screen = await ScreenDriver.open(address: '#/');
    expect(screen.control(_mark), isNull);
  });

  for (final double width in <double>[1600, 390]) {
    test('should open the panel at $width', () async {
      final ScreenDriver screen = await ScreenDriver.open(
        width: width,
        touch: width < 600,
      );
      await screen.press(_mark);
      expect(screen.shows('Edit draft'), isTrue);
      await screen.press('Read only');
      expect(screen.session.mcp.link.access, Access.read);
      expect(screen.shows('Waiting for gloss-mcp.mjs'), isTrue);
    });
  }

  test('should save the program with the key and copy the command', () async {
    final ScreenDriver screen = await ScreenDriver.open(
      host: MemoryHost(files: const _FilesWithProgram()),
    );
    await screen.press(_mark);
    await screen.press('Download gloss-mcp.mjs');
    expect(screen.page.desk.saved.single.name, 'gloss-mcp.mjs');
    final String program = utf8.decode(
      await screen.page.desk.saved.single.bytes(),
    );
    expect(
      program,
      allOf(contains(screen.host.link.key!), contains('https://gloss.test')),
    );
    await screen.press('Copy command');
    expect(screen.page.window.clipboard, 'node ~/Downloads/gloss-mcp.mjs');
  });

  test('should say when the program does not load', () async {
    final ScreenDriver screen = await ScreenDriver.open();
    await screen.press(_mark);
    await screen.press('Download gloss-mcp.mjs');
    await screen.until(() => screen.shows('Could not download gloss-mcp.mjs'));
    expect(screen.page.desk.saved, isEmpty);
  });
}
