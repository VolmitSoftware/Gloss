import 'package:gloss_editor/state/workspace.dart';
import 'package:mcp_link/mcp_link.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/memory_server.dart';
import '../support/screen_driver.dart';
import '../support/test_link.dart';

List<Json> _items(Json answer, [String key = 'items']) => <Json>[
  for (final Object? each in answer[key]! as List<Object?>) each! as Json,
];

List<Object?> _paths(Json answer, [String key = 'items']) => <Object?>[
  for (final Json each in _items(answer, key)) each['path'],
];

void main() {
  group('a workspace of this browser', () {
    late ScreenDriver screen;

    setUp(() async {
      screen = await screenWith(<String, (WorkspaceDocKind, Json)>{
        'shop/main': fixture(WorkspaceDocKind.menu),
        'spawn/sign': fixture(WorkspaceDocKind.hologram, <String, Object?>{
          'lines': <Object?>['Welcome', 'Fresh bread |animation.blink|'],
        }),
        'spawn/bad': fixture(WorkspaceDocKind.hologram, <String, Object?>{
          'schemaVersion': 1,
        }),
        'blink': fixture(WorkspaceDocKind.animation),
      });
    });

    test('should tell what is open and what may be done', () async {
      final Json project = await screen.call('project');
      expect(project, containsPair('workspace', 'This browser'));
      expect(project, containsPair('access', 'read'));
      expect(project, containsPair('open', 'menus/shop/main.json'));
      expect(project['documents'], containsPair('hologram', 2));
      expect(project, isNot(contains('server')));
    });

    test('should list by kind, by folder and in pages', () async {
      expect(
        _paths(await screen.call('list', <String, Object?>{'kind': 'menu'})),
        <String>['menus/shop/main.json'],
      );
      expect(
        _paths(
          await screen.call('list', <String, Object?>{
            'folder': 'holograms/spawn/',
          }),
        ),
        unorderedEquals(<String>[
          'holograms/spawn/sign.json',
          'holograms/spawn/bad.json',
        ]),
      );
      final Json first = await screen.call('list', <String, Object?>{
        'limit': 3,
      });
      expect(first, allOf(containsPair('next', 3), containsPair('total', 4)));
      expect(
        _items(await screen.call('list', <String, Object?>{'offset': 3})),
        hasLength(1),
      );
    });

    test('should find text in values, keys and names', () async {
      final Json found = _items(
        await screen.call('search', <String, Object?>{'query': 'FRESH bread'}),
      ).single;
      expect(found['path'], 'holograms/spawn/sign.json');
      expect(_items(found, 'matches').single['at'], '/lines/1');
      final Json keys = _items(
        await screen.call('search', <String, Object?>{
          'query': 'frames',
          'kind': 'animation',
        }),
      ).single;
      expect(_items(keys, 'matches').first['at'], '/frames');
      expect(
        _paths(
          await screen.call('search', <String, Object?>{'query': 'shop/m'}),
        ),
        <String>['menus/shop/main.json'],
      );
    });

    test('should read a file, a part of it and a list in pages', () async {
      final Json whole = await screen.call('read', <String, Object?>{
        'path': 'holograms/spawn/sign.json',
      });
      expect((whole['value']! as Json)['lines'], hasLength(2));
      final Json part = await screen.call('read', <String, Object?>{
        'path': 'holograms/spawn/sign.json',
        'at': '/lines/0',
      });
      expect(part['value'], 'Welcome');
      final Json rows = await screen.call('read', <String, Object?>{
        'path': 'holograms/spawn/sign.json',
        'at': '/lines',
        'limit': 1,
      });
      expect(rows['items'], <String>['Welcome']);
      expect(rows['next'], 1);
    });

    test('should say which document or place is not there', () async {
      expect(
        await screen.refusal('read', <String, Object?>{
          'path': 'menus/no.json',
        }),
        'No document menus/no.json. gloss_list has all paths.',
      );
      expect(
        await screen.refusal('read', <String, Object?>{
          'path': 'holograms/spawn/sign.json',
          'at': '/hat',
        }),
        'Missing field hat.',
      );
    });

    test('should tell the problems that the person sees', () async {
      final Json all = await screen.call('validate');
      expect(_paths(all), contains('holograms/spawn/bad.json'));
      final Json bad = await screen.call('validate', <String, Object?>{
        'path': 'holograms/spawn/bad.json',
      });
      expect(bad['errors'], greaterThan(0));
      expect(_items(bad, 'problems').first['at'], '/schemaVersion');
      expect(
        (await screen.call('list', <String, Object?>{
          'folder': 'holograms/spawn/bad',
        }))['items'],
        contains(containsPair('errors', bad['errors'])),
      );
    });

    test('should tell of code that is typed and not used', () async {
      final Workspace workspace = screen.session.open!.workspace;
      screen.page.run(
        () => screen.session.open!.drafts.park(workspace.activeId!, '{'),
      );
      expect((await screen.call('validate'))['codeNotUsed'], <String>[
        'menus/shop/main.json',
      ]);
    });

    test('should tell both ways of a reference', () async {
      final Json answer = await screen.call('references', <String, Object?>{
        'path': 'animations/blink.json',
      });
      expect(answer['uses'], isEmpty);
      expect(_items(answer, 'usedBy').single, <String, Object?>{
        'path': 'holograms/spawn/sign.json',
        'at': <String>['/lines/1'],
      });
      expect(
        _paths(
          await screen.call('references', <String, Object?>{
            'path': 'holograms/spawn/sign.json',
          }),
          'uses',
        ),
        <String>['animations/blink.json'],
      );
    });
  });

  test('should show the parts of a file that is too long', () async {
    final ScreenDriver screen = await screenWith(
      <String, (WorkspaceDocKind, Json)>{
        'long': fixture(WorkspaceDocKind.strings, <String, Object?>{
          'entries': <String, Object?>{
            for (int at = 0; at < 4000; at++) 'key.$at': 'A text $at',
          },
        }),
      },
    );
    final String path = _paths(await screen.call('list')).single! as String;
    final Json whole = await screen.call('read', <String, Object?>{
      'path': path,
    });
    expect(whole, isNot(contains('value')));
    expect(<Object?>[
      for (final Json each in _items(whole, 'parts')) each['at'],
    ], contains('/entries'));
  });

  test('should answer for every kind of document', () async {
    final ScreenDriver screen = await ScreenDriver.open(
      host: await fixtureHost(),
    );
    await screen.allow(Access.read);
    for (final Json each in _items(
      await screen.call('list', <String, Object?>{'limit': 100}),
    )) {
      final Json asked = <String, Object?>{'path': each['path']};
      await screen.call('validate', asked);
      await screen.call('references', asked);
      if (each['kind'] == 'panel') {
        expect(await screen.refusal('read', asked), contains('has no file'));
      } else {
        await screen.call('read', asked);
      }
    }
  });

  test('should tell the state of a server and what waits', () async {
    final MemoryServer server = MemoryServer();
    final ScreenDriver screen = await server.open();
    await screen.allow(Access.read);
    final Json project = await screen.call('project');
    expect(project['workspace'], 'Twin Peaks');
    expect(project['server'], <String, Object?>{
      'name': 'Twin Peaks',
      'state': 'connected',
      'online': true,
      'waitsForPublish': 0,
    });
    final Workspace workspace = screen.session.open!.workspace;
    final WorkspaceDoc menu = workspace.docs.firstWhere(
      (WorkspaceDoc each) => each.kind == WorkspaceDocKind.menu,
    );
    screen.page.run(
      () => workspace.updateDocuments(<WorkspaceDocumentUpdate>[
        WorkspaceDocumentUpdate(
          documentId: menu.id,
          runtimeId: menu.runtimeId,
          json: menu.json.replaceFirst('{', '{"note":"x",'),
        ),
      ]),
    );
    // The editor counts a change a moment later than this.
    final List<Json> menus = _items(
      await screen.call('list', <String, Object?>{'kind': 'menu'}),
    );
    expect(
      menus.where((Json each) => each['waits'] == 'changed'),
      hasLength(1),
    );
    screen.page.run(
      () => workspace.updateDocuments(<WorkspaceDocumentUpdate>[
        WorkspaceDocumentUpdate(
          documentId: menu.id,
          runtimeId: menu.runtimeId,
          json: menu.json.replaceFirst('{', '{"note":"y",'),
        ),
      ]),
    );
    expect(
      ((await screen.call('project'))['server']! as Json)['waitsForPublish'],
      1,
    );
  });
}
