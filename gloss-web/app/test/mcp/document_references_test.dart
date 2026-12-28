import 'package:gloss_editor/mcp/document_references.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:mcp_link/mcp_link.dart';
import 'package:test/test.dart';

NamedDocument _named(WorkspaceDocKind kind, String id, [Json? file]) =>
    (kind: kind, id: id, path: '${kind.name}/$id.json', file: file);

final NamedDocument _shop = _named(
  WorkspaceDocKind.menu,
  'shop',
  <String, Object?>{},
);
final NamedDocument _blink = _named(WorkspaceDocKind.animation, 'fx/blink');
final NamedDocument _star = _named(
  WorkspaceDocKind.emoji,
  'star',
  <String, Object?>{'trigger': '<3'},
);

List<(String, String)> _uses(NamedDocument from, List<NamedDocument> others) =>
    <(String, String)>[
      for (final ({NamedDocument named, List<Object> at}) each
          in DocumentReferences(<NamedDocument>[from, ...others]).usesOf(from))
        (pointerOf(each.at), each.named.path),
    ];

void main() {
  test('should find what an action opens', () {
    final NamedDocument main = _named(
      WorkspaceDocKind.menu,
      'main',
      <String, Object?>{
        'actions': <Object?>[
          <String, Object?>{'type': 'navigate', 'target': 'shop'},
          <String, Object?>{
            'type': 'navigate',
            'mode': 'page',
            'target': 'shop',
          },
          <String, Object?>{'type': 'surface', 'surface': 'welcome'},
          <String, Object?>{'type': 'inventory', 'id': 'shop'},
        ],
      },
    );
    expect(
      _uses(main, <NamedDocument>[
        _shop,
        _named(WorkspaceDocKind.surface, 'welcome'),
        _named(WorkspaceDocKind.inventory, 'shop'),
      ]),
      <(String, String)>[
        ('/actions/0/target', 'menu/shop.json'),
        ('/actions/2/surface', 'surface/welcome.json'),
        ('/actions/3/id', 'inventory/shop.json'),
      ],
    );
  });

  test('should find what a text shows', () {
    final NamedDocument sign = _named(
      WorkspaceDocKind.hologram,
      'sign',
      <String, Object?>{
        'lines': <Object?>[
          'Hi |animation.fx/blink| :star:',
          "{{ lang('welcome') }} {{ glyph(\"coin\") }}",
          'I <3 you, {{ leaderboard.playtime.top.1.name }}',
        ],
      },
    );
    expect(
      _uses(sign, <NamedDocument>[
        _blink,
        _star,
        _named(WorkspaceDocKind.strings, 'strings', <String, Object?>{
          'entries': <String, Object?>{'welcome': 'Hello'},
        }),
        _named(WorkspaceDocKind.glyph, 'money', <String, Object?>{
          'glyphs': <Object?>[
            <String, Object?>{'id': 'coin'},
          ],
        }),
        _named(WorkspaceDocKind.leaderboard, 'playtime'),
      ]),
      <(String, String)>[
        ('/lines/0', 'animation/fx/blink.json'),
        ('/lines/0', 'emoji/star.json'),
        ('/lines/1', 'strings/strings.json'),
        ('/lines/1', 'glyph/money.json'),
        ('/lines/2', 'leaderboard/playtime.json'),
        ('/lines/2', 'emoji/star.json'),
      ],
    );
  });

  test('should find presets, triggers and the root of a world panel', () {
    final NamedDocument presets = _named(WorkspaceDocKind.presets, 'presets');
    expect(
      _uses(
        _named(WorkspaceDocKind.behavior, 'greet', <String, Object?>{
          'preset': 'welcome',
          'on': <Object?>[
            <String, Object?>{'trigger': 'menu_open', 'menu': 'shop'},
          ],
        }),
        <NamedDocument>[presets, _shop],
      ),
      <(String, String)>[
        ('/preset', 'presets/presets.json'),
        ('/on/0/menu', 'menu/shop.json'),
      ],
    );
    expect(
      _uses(
        _named(WorkspaceDocKind.panel, 'hall', <String, Object?>{
          'rootMenuId': 'shop',
        }),
        <NamedDocument>[_shop],
      ),
      <(String, String)>[('/rootMenuId', 'menu/shop.json')],
    );
  });

  test('should tell the places that name a document', () {
    final NamedDocument main = _named(
      WorkspaceDocKind.menu,
      'main',
      <String, Object?>{
        'actions': <Object?>[
          <String, Object?>{'type': 'navigate', 'target': 'Shop'},
        ],
      },
    );
    final List<NamingPlace> users = DocumentReferences(<NamedDocument>[
      main,
      _shop,
    ]).usersOf(_shop);
    expect(users.single.document.path, 'menu/main.json');
    expect(pointerOf(users.single.at), '/actions/0/target');
  });
}
