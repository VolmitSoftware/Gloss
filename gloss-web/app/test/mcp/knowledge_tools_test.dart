import 'package:gloss_editor/mcp/surface.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:mcp_link/mcp_link.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/screen_driver.dart';
import '../support/test_link.dart';

List<Json> _items(Json answer, [String key = 'items']) => <Json>[
  for (final Object? each in answer[key]! as List<Object?>) each! as Json,
];

Json _field(Json answer, String key) =>
    _items(answer, 'fields').singleWhere((Json each) => each['key'] == key);

void main() {
  late ScreenDriver screen;

  setUp(() async {
    screen = await ScreenDriver.open(
      host: await fixtureHost(
        kinds: const <WorkspaceDocKind>[
          WorkspaceDocKind.menu,
          WorkspaceDocKind.hologram,
          WorkspaceDocKind.animation,
          WorkspaceDocKind.behavior,
          WorkspaceDocKind.emoji,
        ],
      ),
    );
    await screen.allow(Access.read);
  });

  Future<Json> schema(Json arguments) => screen.call('schema', arguments);
  Future<Json> catalog(String kind, [String? query, String? of]) => screen.call(
    'catalog',
    <String, Object?>{'kind': kind, 'query': ?query, 'for': ?of},
  );

  test('should describe the file of every kind', () async {
    for (final String kind in kindNames) {
      final Json answer = await schema(<String, Object?>{'kind': kind});
      expect(answer['fields'], isNotEmpty, reason: kind);
    }
  });

  test('should tell type, choices, default and meaning of a field', () async {
    final Json answer = await schema(<String, Object?>{'kind': 'animation'});
    final Json mode = _field(answer, 'mode');
    expect(mode['type'], 'string');
    expect(mode['choices'], isNotEmpty);
    expect(mode['about'], isNotEmpty);
    expect(_field(answer, 'revision')['default'], 1);
  });

  test('should go down one level and into a list', () async {
    final Json anchor = await schema(<String, Object?>{
      'kind': 'hologram',
      'at': '/anchor',
    });
    expect(_field(anchor, 'world')['type'], 'string');
    final Json position = await schema(<String, Object?>{
      'kind': 'hologram',
      'at': '/anchor/position',
    });
    expect(position['length'], 3);
    expect((position['items']! as Json)['type'], 'number');
  });

  test('should tell the variants, and take one from a document', () async {
    final Json component = await schema(<String, Object?>{
      'kind': 'menu',
      'at': '/components/0/data',
    });
    expect(component['variants'], contains('button'));
    expect(component['variant'], isNull);
    final Json button = await schema(<String, Object?>{
      'kind': 'menu',
      'at': '/components/0/data',
      'type': 'button',
    });
    expect(
      _items(button, 'fields').length,
      greaterThan(_items(component, 'fields').length),
    );
    expect(
      await screen.refusal('schema', <String, Object?>{
        'kind': 'menu',
        'at': '/components/0/data',
        'type': 'hat',
      }),
      startsWith('No type hat here. There are: '),
    );
    final Json used = await schema(<String, Object?>{
      'kind': 'menu',
      'path': 'menus/menu.json',
      'at': '/components/0/data',
    });
    expect(used['variant'], isIn(component['variants']! as List<Object?>));
  });

  test('should say when a place or a document does not fit', () async {
    expect(
      await screen.refusal('schema', <String, Object?>{
        'kind': 'hologram',
        'at': '/hat/size',
      }),
      startsWith('No field at /hat/size.'),
    );
    expect(
      await screen.refusal('schema', <String, Object?>{
        'kind': 'hologram',
        'path': 'menus/menu.json',
      }),
      'menus/menu.json is no hologram but a menu.',
    );
  });

  test('should have every list', () async {
    for (final String kind in catalogKinds) {
      final Json answer = await catalog(kind);
      if (kind == 'images' || kind == 'customItems') continue;
      expect(answer['items'], isNotEmpty, reason: kind);
      expect(_items(answer).first['id'], isA<String>(), reason: kind);
    }
  });

  test('should find items and say how the file writes them', () async {
    final Json items = await catalog('items', 'diamond sword');
    expect(_items(items).first['id'], 'diamond_sword');
    final Json blocks = await catalog('blocks', 'oak_planks');
    expect(_items(blocks).first['id'], 'minecraft:oak_planks');
    final Json page = await screen.call('catalog', <String, Object?>{
      'kind': 'sounds',
      'limit': 5,
    });
    expect(page['next'], 5);
    expect(page['total'], greaterThan(500));
  });

  test('should tell the variables of a kind of document', () async {
    List<Object?> idsOf(Json answer) => <Object?>[
      for (final Json each in _items(answer)) each['id'],
    ];
    expect(idsOf(await catalog('variables', 'sender.name')), isEmpty);
    expect(
      idsOf(await catalog('variables', 'sender.name', 'channel')),
      contains('sender.name'),
    );
    expect(
      idsOf(await catalog('variables', 'inventory.size', 'containerPreview')),
      contains('inventory.size'),
    );
    expect(
      _items(await catalog('functions', 'clamp')).single['call'],
      'clamp(value, min, max)',
    );
  });

  test('should tell triggers, templates and what a text can hold', () async {
    expect(
      _items(await catalog('triggers', 'menu_click')).single,
      <String, Object?>{
        'id': 'menu_click',
        'name': 'Click in a menu',
        'fields': <String>['menu', 'component'],
        'variables': <String>['args.menu', 'args.component'],
      },
    );
    final List<Json> templates = _items(await catalog('templates'));
    expect(templates.first.keys, containsAll(<String>['id', 'kind', 'name']));
    final Set<(Object?, Object?)> names = <(Object?, Object?)>{
      for (final Json each in templates) (each['kind'], each['id']),
    };
    expect(names, hasLength(templates.length));
    expect(
      <Object?>[
        for (final Json each in _items(await catalog('text'))) each['id'],
      ],
      containsAll(<String>[
        '<bold>text</bold>',
        '|animation.animation|',
        '%player_name%',
      ]),
    );
  });

  test('should say where custom items come from', () async {
    expect(
      (await catalog('customItems'))['note'],
      contains('/gloss item export'),
    );
  });
}
