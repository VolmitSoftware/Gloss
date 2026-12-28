import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:gloss_editor/doctype/doctype.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:mcp_link/mcp_link.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/memory_server.dart';
import '../support/screen_driver.dart';
import '../support/test_link.dart';

const String _shop = 'menus/shop/main.json';
const String _sign = 'holograms/spawn/sign.json';
const String _other = 'holograms/spawn/other.json';

List<Json> _items(Json answer, [String key = 'files']) => <Json>[
  for (final Object? each in answer[key]! as List<Object?>) each! as Json,
];

void main() {
  late ScreenDriver screen;

  Workspace workspace() => screen.session.open!.workspace;
  EditorStore store() => screen.session.open!.store;

  /// The document at [path], or null.
  WorkspaceDoc? at(String path) => workspace().docs
      .where(
        (WorkspaceDoc each) => screen.session.documents.pathOf(each) == path,
      )
      .firstOrNull;
  Json fileOf(String path) => jsonDecode(at(path)!.json) as Json;

  setUp(() async {
    screen = await screenWith(<String, (WorkspaceDocKind, Json)>{
      'shop/main': fixture(WorkspaceDocKind.menu),
      'spawn/sign': fixture(WorkspaceDocKind.hologram, <String, Object?>{
        'lines': <Object?>['Welcome', 'Fresh bread |animation.blink|'],
      }),
      'spawn/other': fixture(WorkspaceDocKind.hologram, <String, Object?>{
        'lines': <Object?>['Other'],
      }),
      'blink': fixture(WorkspaceDocKind.animation),
    }, access: Access.edit);
  });

  Future<Json> edit(List<Json> changes, {bool dryRun = false}) async =>
      screen.call('edit', <String, Object?>{
        'revision': await screen.revision(),
        'changes': changes,
        if (dryRun) 'dryRun': true,
      });

  Future<String> editRefused(List<Json> changes) async => screen.refusal(
    'edit',
    <String, Object?>{'revision': await screen.revision(), 'changes': changes},
  );

  group('edit', () {
    test('should change a document that is not open, and stay there', () async {
      final String before = await screen.revision();
      final Json answer = await screen.change(
        _sign,
        'replace',
        '/lines/0',
        value: 'Hello',
      );
      expect(fileOf(_sign)['lines'], <String>[
        'Hello',
        'Fresh bread |animation.blink|',
      ]);
      expect(answer['revision'], isNot(before));
      expect(_items(answer).single['path'], _sign);
      expect(workspace().active!.runtimeId, 'shop/main');
      expect(screen.shows('A program changed sign'), isTrue);
    });

    test('should be one step that the person can undo', () async {
      await edit(<Json>[
        <String, Object?>{
          'path': _sign,
          'op': 'replace',
          'at': '/lines/0',
          'value': 'Hello',
        },
        <String, Object?>{'path': _sign, 'op': 'remove', 'at': '/lines/1'},
        <String, Object?>{
          'path': _sign,
          'op': 'add',
          'at': '/lines/-',
          'value': 'Bye',
        },
      ]);
      expect(fileOf(_sign)['lines'], <String>['Hello', 'Bye']);
      screen.page.run(() => store().openDocument(at(_sign)!.id));
      await screen.settle();
      expect(store().undoLabel, 'change by a program');
      await screen.key('z', mod: true);
      screen.page.run(store().flushAutosave);
      expect((fileOf(_sign)['lines']! as List<Object?>).first, 'Welcome');
      expect(store().canUndo, isFalse);
    });

    test('should change several documents or none', () async {
      expect(
        await editRefused(<Json>[
          <String, Object?>{
            'path': _other,
            'op': 'replace',
            'at': '/lines/0',
            'value': 'Changed',
          },
          <String, Object?>{'path': _sign, 'op': 'replace', 'at': '/lines/9'},
        ]),
        'replace of $_sign /lines/9 needs a value.',
      );
      expect(fileOf(_other)['lines'], <String>['Other']);
      final Json answer = await edit(<Json>[
        for (final String path in <String>[_other, _sign])
          <String, Object?>{
            'path': path,
            'op': 'replace',
            'at': '/lines/0',
            'value': 'Changed',
          },
      ]);
      expect(_items(answer), hasLength(2));
      expect(screen.shows('A program changed 2 documents'), isTrue);
      await screen.press('Undo');
      expect(fileOf(_other)['lines'], <String>['Other']);
      expect((fileOf(_sign)['lines']! as List<Object?>).first, 'Welcome');
    });

    test('should change nothing with dryRun, also with Read only', () async {
      await screen.allow(Access.off);
      await screen.allow(Access.read);
      final String before = await screen.revision();
      final Json answer = await screen.change(
        _sign,
        'replace',
        '/lines/0',
        value: 'Hello',
        dryRun: true,
      );
      expect(answer, allOf(containsPair('dryRun', true)));
      expect(answer['revision'], before);
      expect(_items(answer).single['path'], _sign);
      expect((fileOf(_sign)['lines']! as List<Object?>).first, 'Welcome');
      expect(
        await editRefused(<Json>[
          <String, Object?>{'path': _sign, 'op': 'remove', 'at': '/lines/1'},
        ]),
        'Read-only session. Edit draft is disabled.',
      );
    });

    test('should refuse what gives a document a new error', () async {
      expect(
        await editRefused(<Json>[
          <String, Object?>{
            'path': _sign,
            'op': 'replace',
            'at': '/schemaVersion',
            'value': 1,
          },
        ]),
        startsWith('Not changed. $_sign /schemaVersion: '),
      );
      expect(
        await editRefused(<Json>[
          <String, Object?>{
            'path': _sign,
            'op': 'write',
            'value': <String, Object?>{'hat': true},
          },
        ]),
        startsWith('Not changed. $_sign: '),
      );
      expect((fileOf(_sign)['lines']! as List<Object?>).first, 'Welcome');
    });

    test('should let an error stay that was there before', () async {
      final WorkspaceDoc sign = at(_sign)!;
      screen.page.run(
        () => workspace().updateDocuments(<WorkspaceDocumentUpdate>[
          WorkspaceDocumentUpdate(
            documentId: sign.id,
            json: jsonEncode(<String, Object?>{
              ...fileOf(_sign),
              'schemaVersion': 1,
            }),
          ),
        ]),
      );
      final Json answer = await screen.change(
        _sign,
        'replace',
        '/lines/0',
        value: 'Hello',
      );
      expect(_items(answer).single['errors'], greaterThan(0));
    });

    test('should make a document with write', () async {
      final Json made = _items(
        await edit(<Json>[
          <String, Object?>{
            'path': 'holograms/spawn/new.json',
            'op': 'write',
            'value': fileOf(_other),
          },
        ]),
      ).single;
      expect(made, containsPair('created', true));
      expect(at('holograms/spawn/new.json')!.title, 'new');
      expect(
        await editRefused(<Json>[
          <String, Object?>{
            'path': 'holograms/no.json',
            'op': 'add',
            'at': '/lines/-',
            'value': 'x',
          },
        ]),
        'No document holograms/no.json. Use write to make it, or gloss_create.',
      );
      expect(
        await editRefused(<Json>[
          <String, Object?>{
            'path': 'things/no.json',
            'op': 'write',
            'value': <String, Object?>{},
          },
        ]),
        'things/no.json is no path of a document. gloss_list shows how paths look.',
      );
    });

    test('should refuse a stale revision', () async {
      final String before = await screen.revision();
      await screen.change(_sign, 'replace', '/lines/0', value: 'Hello');
      expect(
        await screen.refusal('edit', <String, Object?>{
          'revision': before,
          'changes': <Json>[
            <String, Object?>{'path': _sign, 'op': 'remove', 'at': '/lines/1'},
          ],
        }),
        'Stale revision. Read the project again.',
      );
    });

    test('should wait while somebody is in the middle of something', () async {
      const List<Json> change = <Json>[
        <String, Object?>{
          'path': _shop,
          'op': 'add',
          'at': '/note',
          'value': 'x',
        },
      ];
      screen.host.link.typing = true;
      expect(await editRefused(change), Refusal.busy.message);
      screen.host.link.typing = false;
      screen.page.run(
        () => screen.session.open!.drafts.park(workspace().activeId!, '{'),
      );
      expect(
        await editRefused(change),
        'Somebody has typed code of $_shop that is not used yet. Ask the person to use it or to drop it.',
      );
      screen.page.run(
        () => screen.session.open!.drafts.drop(workspace().activeId!),
      );
      await edit(change);
      expect(fileOf(_shop)['note'], 'x');
    });
  });

  group('undo and redo', () {
    test('should go back and forth, with the revisions of then', () async {
      final String first = await screen.revision();
      final Json one = await screen.change(
        _sign,
        'replace',
        '/lines/0',
        value: 'One',
      );
      final Json two = await screen.change(
        _sign,
        'replace',
        '/lines/0',
        value: 'Two',
      );
      Object? line() => (fileOf(_sign)['lines']! as List<Object?>).first;
      Future<Json> travel(String tool, Object? revision) =>
          screen.call(tool, <String, Object?>{'revision': revision});

      expect(line(), 'Two');
      final Json back = await travel('undo', two['revision']);
      expect(line(), 'One');
      expect(back['undone'], <String>[_sign]);
      expect(back['revision'], one['revision']);
      expect((await travel('undo', back['revision']))['revision'], first);
      expect(line(), 'Welcome');
      await travel('redo', first);
      expect(
        (await travel('redo', one['revision']))['revision'],
        two['revision'],
      );
      expect(line(), 'Two');
      expect(
        await screen.refusal('redo', <String, Object?>{
          'revision': two['revision'],
        }),
        'No matching edit for this revision.',
      );
    });

    test('should not go over what the person did since', () async {
      await screen.change(_sign, 'replace', '/lines/0', value: 'One');
      screen.page.run(
        () => workspace().renameDocumentTitle(at(_other)!.id, 'Mine'),
      );
      expect(
        await screen.refusal('undo', <String, Object?>{
          'revision': await screen.revision(),
        }),
        'No matching edit for this revision.',
      );
    });
  });

  group('create', () {
    Future<Json> create(Json arguments) async => screen.call(
      'create',
      <String, Object?>{'revision': await screen.revision(), ...arguments},
    );
    Future<String> refused(Json arguments) async => screen.refusal(
      'create',
      <String, Object?>{'revision': await screen.revision(), ...arguments},
    );

    test('should make a blank document and a copy', () async {
      final Json blank = await create(<String, Object?>{
        'path': 'boards/lobby.json',
        'name': 'Lobby board',
      });
      expect(_items(blank).single, containsPair('created', true));
      expect(at('boards/lobby.json')!.title, 'Lobby board');
      expect(workspace().active!.runtimeId, 'shop/main');
      await create(<String, Object?>{
        'path': 'holograms/spawn/copy.json',
        'from': _sign,
      });
      expect(fileOf('holograms/spawn/copy.json'), fileOf(_sign));
      expect(screen.shows('A program created copy'), isTrue);
      await screen.press('Undo');
      expect(at('holograms/spawn/copy.json'), isNull);
    });

    test('should start from every template', () async {
      final List<Json> templates = _items(
        await screen.call('catalog', <String, Object?>{
          'kind': 'templates',
          'limit': 500,
        }),
        'items',
      );
      int count = 0;
      for (final Json each in templates) {
        if (each['kind'] == 'panel') continue;
        final WorkspaceDocKind kind = WorkspaceDocKind.values.byName(
          each['kind']! as String,
        );
        final String? fixed = DocumentTypeRegistry.of(kind).fixedRuntimeId;
        if (fixed != null &&
            workspace().docs.any((WorkspaceDoc other) => other.kind == kind)) {
          continue;
        }
        final String path = DocumentTypeRegistry.of(kind)
            .dataPath(fixed ?? 'made/${count++}')!;
        final Json made = await create(<String, Object?>{
          'path': path,
          'template': each['id'],
        });
        expect(_items(made).single['path'], path, reason: '$each');
        expect(_items(made).single['errors'], 0, reason: '$each');
      }
    });

    test('should refuse what is taken, unknown or of another kind', () async {
      expect(
        await refused(<String, Object?>{'path': 'holograms/Spawn/sign.json'}),
        '$_sign is there already.',
      );
      expect(
        await refused(<String, Object?>{
          'path': 'holograms/x.json',
          'template': 'hat',
        }),
        'No template hat for a hologram. gloss_catalog lists them.',
      );
      expect(
        await refused(<String, Object?>{'path': 'menus/x.json', 'from': _sign}),
        '$_sign cannot be copied to menus/x.json.',
      );
      expect(
        await refused(<String, Object?>{'path': 'panels/x.json'}),
        'A flow map cannot be made here. Ask the person to make it with New.',
      );
    });
  });

  group('rename', () {
    test('should take the links to a menu along', () async {
      await edit(<Json>[
        <String, Object?>{
          'path': 'menus/hub.json',
          'op': 'write',
          'value': jsonDecode(
            jsonEncode(fileOf(_shop))
                .replaceAll(RegExp('"target":"[^"]*"'), '"target":"shop/main"'),
          ),
        },
      ]);
      final Json answer = await screen.call('rename', <String, Object?>{
        'revision': await screen.revision(),
        'path': _shop,
        'to': 'menus/shop/market.json',
      });
      final Json renamed = _items(answer)
          .singleWhere((Json each) => each['path'] == 'menus/shop/market.json');
      expect(renamed['before'], _shop);
      expect(at('menus/shop/market.json')!.title, 'market');
      expect(at('menus/hub.json')!.json, isNot(contains('shop/main')));
      await screen.press('Undo');
      expect(at(_shop)!.title, 'main');
    });

    test('should say what still has the old name', () async {
      final Json answer = await screen.call('rename', <String, Object?>{
        'revision': await screen.revision(),
        'path': 'animations/blink.json',
        'to': 'animations/fx/blink.json',
      });
      expect(answer['stillNamed'], <Json>[
        <String, Object?>{
          'path': _sign,
          'at': <String>['/lines/1'],
        },
      ]);
    });

    test('should refuse another kind and a name that is taken', () async {
      Future<String> refused(String path, String to) async =>
          screen.refusal('rename', <String, Object?>{
            'revision': await screen.revision(),
            'path': path,
            'to': to,
          });
      expect(
        await refused(_sign, 'menus/sign.json'),
        '$_sign cannot go to menus/sign.json.',
      );
      expect(
        await refused(_sign, _other),
        startsWith('Not changed. A hologram already uses'),
      );
    });
  });

  test('should delete, and undo puts it back in its place', () async {
    final List<String> order = <String>[
      for (final WorkspaceDoc each in workspace().docs) each.id,
    ];
    final Json answer = await screen.call('delete', <String, Object?>{
      'revision': await screen.revision(),
      'path': 'animations/blink.json',
    });
    expect(_items(answer).single, <String, Object?>{
      'path': 'animations/blink.json',
      'deleted': true,
    });
    expect(answer['stillNamed'], hasLength(1));
    expect(at('animations/blink.json'), isNull);
    await screen.call('undo', <String, Object?>{
      'revision': answer['revision'],
    });
    expect(<String>[
      for (final WorkspaceDoc each in workspace().docs) each.id,
    ], order);
  });

  test('should say in Simple where a new document went', () async {
    screen = await screenWith(
      <String, (WorkspaceDocKind, Json)>{
        'shop/main': fixture(WorkspaceDocKind.menu),
      },
      access: Access.edit,
      mode: EditorMode.simple,
    );
    await screen.call('create', <String, Object?>{
      'revision': await screen.revision(),
      'path': 'behaviors/greet.json',
    });
    expect(screen.session.arrival, isNotNull);
  });

  test('should change every kind of document', () async {
    screen = await ScreenDriver.open(host: await fixtureHost());
    await screen.allow(Access.edit);
    for (final Json each in _items(
      await screen.call('list', <String, Object?>{'limit': 100}),
      'items',
    )) {
      if (each['kind'] == 'panel') continue;
      // A file of presets takes no other keys.
      final bool strict = each['kind'] == 'presets';
      final Json answer = await screen.change(
        each['path']! as String,
        'add',
        strict ? '/revision' : '/note',
        value: 7,
      );
      expect(_items(answer), hasLength(1), reason: '${each['kind']}');
    }
  });

  test('should wait while a field keeps a text that it refuses', () async {
    screen = await screenWith(<String, (WorkspaceDocKind, Json)>{
      'diner': fixture(WorkspaceDocKind.marker),
    }, access: Access.edit);
    const String diner = 'markers/diner.json';
    await screen.call('open', const <String, Object?>{
      'path': diner,
      'tab': 'properties',
    });
    await screen.edit('Distance scale', '1 +');
    for (final String id in screen.session.ui.heldTexts) {
      screen.page.window.place(id, const BoxArea(0, 0, 200, 30));
    }
    const List<Json> change = <Json>[
      <String, Object?>{
        'path': diner,
        'op': 'add',
        'at': '/label',
        'value': 'Cafe',
      },
    ];
    expect(
      await editRefused(change),
      'A field of $diner holds a text that the document does not have. Ask the person to finish it.',
    );
    await screen.edit('Distance scale', '1 + 1');
    await edit(change);
    expect(fileOf(diner)['label'], 'Cafe');
  });

  test('should leave a change to wait for Publish', () async {
    final MemoryServer server = MemoryServer();
    screen = await server.open();
    await screen.allow(Access.edit);
    final Json menu = _items(
      await screen.call('list', <String, Object?>{'kind': 'menu'}),
      'items',
    ).first;
    final Json answer = await screen.change(
      menu['path']! as String,
      'add',
      '/note',
      value: 'x',
    );
    expect(_items(answer).single['path'], menu['path']);
    await screen.settle();
    expect(
      ((await screen.call('project'))['server']! as Json)['waitsForPublish'],
      1,
    );
  });
}
