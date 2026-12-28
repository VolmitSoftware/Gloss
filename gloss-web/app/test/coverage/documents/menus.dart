import 'package:gloss_editor/state/workspace.dart' show WorkspaceDocKind;
import 'package:mcp_link/mcp_link.dart' show Json;

import 'common.dart';

const Json _message = <String, Object?>{
  'type': 'message',
  'message': 'Pressed',
};

const Map<String, Json> _icons = <String, Json>{
  'text': <String, Object?>{
    'type': 'text',
    'text': '&eText <particles:word>{{ time.seconds }}</particles>\nand a row that is too long for its width',
    'refreshTicks': 1,
    'box': box,
    'style': style,
  },
  'item': <String, Object?>{
    'type': 'item',
    'item': 'minecraft:diamond',
    'count': 3,
    'customModelValue': 1,
    'name': '&bGem',
    'lore': <String>['&7First'],
    'countFormat': '&f{count}',
    'style': style,
  },
  'block': <String, Object?>{
    'type': 'block',
    'block': 'minecraft:stone',
    'name': '&7Rock',
    'lore': <String>['&7First'],
    'style': style,
  },
  'custom': <String, Object?>{
    'type': 'customItem',
    'provider': 'nexo',
    'item': 'ruby',
    'count': 3,
    'name': '&cRuby',
    'lore': <String>['&7First'],
    'countFormat': '&f{count}',
    'style': style,
  },
  'entity': <String, Object?>{
    'type': 'entity',
    'entity': 'minecraft:pig',
    'width': 1,
    'height': 1,
  },
  'head': <String, Object?>{
    'type': 'playerHead',
    'player': 'Steve',
    'refreshTicks': 1,
    'name': '&fSteve',
    'lore': <String>['&7First'],
    'style': style,
  },
  'image': <String, Object?>{
    'type': 'textImage',
    'path': 'coin.png',
    'style': style,
  },
  'film': <String, Object?>{
    'type': 'animatedTextImage',
    'source': 'coin.png',
    'speed': 4,
  },
  'moving': <String, Object?>{
    'type': 'animatedTextImage',
    'source': <String>['coin.png', 'frame.png'],
    'speed': 4,
    'style': style,
  },
};

Json _button(Json icon) => <String, Object?>{
  'type': 'button',
  'highlightModifier': .5,
  'hoverDurationTicks': 5,
  'hoverEasing': 'ease_out_cubic',
  'actions': <Object?>[_says("'pressed'")],
  'icon': icon,
  'hitbox': <String, Object?>{
    'width': .6,
    'height': .3,
    'offset': <double>[0, 0, 0],
    'anchor': 'button',
  },
  'tooltip': <String, Object?>{
    'delayTicks': 2,
    'lines': <String>['&eHint', '&7that needs more than one row of its width'],
    'style': style,
    'box': box,
  },
};

Json _says(String word) => <String, Object?>{
  'type': 'setSession',
  'var': 'said',
  'value': word,
};

final Json _toggle = <String, Object?>{
  'type': 'toggle',
  'highlightModifier': .5,
  'hoverDurationTicks': 5,
  'hoverEasing': 'ease_out_cubic',
  'condition': '{{ player.name }}',
  'expectedValue': 'Steve',
  'trueActions': <Object?>[_says("'on'")],
  'falseActions': <Object?>[_says("'off'")],
  'trueIcon': _icons['text'],
  'falseIcon': _icons['item'],
  'hitbox': <String, Object?>{'width': .5, 'height': .3},
};

final Json _list = <String, Object?>{
  'type': 'list',
  'var': 'entry',
  'source': "['one', 'two', 'three', 'four']",
  'pageSize': 3,
  'flow': <String, Object?>{
    'columns': 2,
    'spacingX': .6,
    'spacingY': .3,
    'x': .1,
    'y': .1,
  },
  'template': <String, Object?>{
    'type': 'decoration',
    'icon': <String, Object?>{'type': 'text', 'text': '{{ entry }}'},
  },
};

final Map<String, Json> _parts = <String, Json>{
  for (final MapEntry<String, Json> each in _icons.entries)
    each.key: _button(each.value),
  'plain': <String, Object?>{'type': 'decoration', 'icon': _icons['text']},
  'toggle': _toggle,
  'on': <String, Object?>{..._toggle, 'expectedValue': 'Builder'},
  'list': _list,
  'slider': <String, Object?>{
    'type': 'slider',
    'var': 'amount',
    'min': 0,
    'max': 10,
    'step': 1,
    'width': 1.5,
    'label': 'Amount {{ value }}',
    'style': style,
  },
  'field': <String, Object?>{
    'type': 'field',
    'var': 'fresh',
    'prompt': 'anvil',
    'label': 'Word: {{ value }}',
    'initial': 'start',
    'style': style,
  },
  'tabs': <String, Object?>{
    'type': 'tabs',
    'var': 'tab',
    'tabs': <Object?>[
      <String, Object?>{'id': 'one', 'label': 'One'},
      <String, Object?>{'id': 'two', 'label': 'Two'},
    ],
    'spacing': .5,
    'style': style,
  },
};

Json _component(String id, double x) => <String, Object?>{
  'id': id,
  'offset': <double>[x, 0, 0],
  'data': _parts[id],
  'show': 'true',
  'motion': <String, Object?>{
    'x': 0,
    'y': '0.1 * time.seconds',
    'z': 0,
    'scale': '1',
    'ticks': 4,
  },
};

/// Tells what the presses changed.
const Json _told = <String, Object?>{
  'id': 'told',
  'offset': <double>[0, 1, 0],
  'data': <String, Object?>{
    'type': 'decoration',
    'icon': <String, Object?>{
      'type': 'text',
      'text':
          '{{ session.word }} {{ session.amount }} {{ session.tab }} '
          '{{ session.said }} {{ session.less }}',
      'refreshTicks': 1,
    },
  },
};

Iterable<List<T>> _inFours<T>(List<T> all) sync* {
  for (int from = 0; from < all.length; from += 4) {
    yield all.skip(from).take(4).toList();
  }
}

Json _menu(List<Object?> components, [List<Json> layers = const <Json>[]]) =>
    <String, Object?>{
      'offset': <double>[0, 0, 3],
      'lockPosition': false,
      'followPlayer': false,
      'maxDistance': 8,
      'closeOnDeath': true,
      'closeOnTeleport': true,
      'show': 'true',
      'vars': <String, Object?>{
        'word': "'yes'",
        'amount': '2',
        'tab': "'two'",
        'said': "'nothing'",
        'less': "'less'",
      },
      'actions': <String, Object?>{
        'named': <Object?>[_message],
      },
      'components': components,
      'particleLayers': layers,
    };

final List<Json> _menuLayers = <Json>[
  ...layers,
  layer('part', scope('component', <String, Object?>{'component': 'item'})),
  for (final (String id, String from, String to)
      in const <(String, String, String)>[
        ('there', 'viewer', 'subject'),
        ('back', 'subject', 'viewer'),
      ]) ...<Json>[
    layer(id, scope('world'))
      ..['geometry'] = <String, Object?>{
        'type': 'line',
        'from': from,
        'to': to,
        'spacing': .3,
      },
    layer('$id-far', scope('world'))
      ..['geometry'] = <String, Object?>{
        'type': 'polyline',
        'points': <Object?>[from, to],
        'spacing': .3,
      },
  ],
];

/// Where a panel stands and who gets it, as the server keeps it.
const Json panel = <String, Object?>{
  'rootMenuId': 'cover',
  'transform': <String, Object?>{
    'worldKey': 'minecraft:overworld',
    'worldUuid': '00000000-0000-0000-0000-000000000000',
    'x': 2,
    'y': 70,
    'z': 3,
    'yaw': 20,
    'pitch': 0,
    'roll': 0,
    'scale': 1,
  },
  'follow': <String, Object?>{
    'mode': 'none',
    'targetPlayerUuid': null,
    'rotation': 'fixed',
  },
  'visibility': <String, Object?>{
    'mode': 'public',
    'viewPermission': null,
    'interactPermission': null,
    'viewRange': 48,
    'interactionRange': 12,
  },
  'show': true,
};

/// The document of the editor around [file].
Json panelDocument(Json file) => <String, Object?>{
  'schemaVersion': 2,
  'view': 'canvas',
  'runtimeBoardId': 'cover',
  'runtimeBoard': <String, Object?>{
    'schemaVersion': 3,
    'id': 'cover',
    'uuid': '6f6c1f0e-3f0a-4c55-9d6e-0f5a2f1c7b12',
    'revision': 1,
    ...file,
  },
};

/// Menus, windows of the server, cards and world panels.
final List<CoverageDocument> menus = <CoverageDocument>[
  (WorkspaceDocKind.panel, 'cover', panelDocument(panel)),
  (
    WorkspaceDocKind.panel,
    'cover-follow',
    panelDocument(<String, Object?>{
      ...panel,
      'transform': <String, Object?>{
        ...panel['transform']! as Json,
        'x': 0,
        'y': 1,
      },
      'follow': <String, Object?>{
        'mode': 'player',
        'targetPlayerUuid': '6f6c1f0e-3f0a-4c55-9d6e-0f5a2f1c7b13',
        'rotation': 'yaw',
      },
    }),
  ),
  // Small ones, because each try draws the whole document. `situations.dart`
  // points at the first part and presses it.
  for (final String part in _parts.keys)
    (
      WorkspaceDocKind.menu,
      part == _parts.keys.first ? 'cover' : 'cover-$part',
      _menu(<Object?>[_component(part, 0), _told]),
    ),
  for (final (int index, List<Json> some) in _inFours(_menuLayers).indexed)
    (
      WorkspaceDocKind.menu,
      'cover-layers-$index',
      _menu(<Object?>[_component('text', -1), _component('item', 1)], some),
    ),
  (
    WorkspaceDocKind.inventory,
    'cover',
    <String, Object?>{
      'title': '&eWindow {{ time.seconds }}',
      'resolution': '9x3',
      'refresh': <String, Object?>{
        'mode': 'dynamic',
        'titleTicks': 1,
        'slotsTicks': 1,
        'conditionsTicks': 1,
        'listTicks': 1,
      },
      'mask': <String>['abc......', 'defghijkl', 'mmmmmmmmm'],
      'keys': <String, Object?>{
        for (final (int index, Json each) in _parts.values.take(10).indexed)
          'abdefghijk'[index]: each,
        'c': _toggle,
        'l': <String, Object?>{'type': 'decoration', 'icon': _icons['block']},
      },
      'slots': <String, Object?>{'8': _button(_icons['head']!)},
      'list': <String, Object?>{
        'area': 'm',
        'var': 'entry',
        'source': "['one', 'two', 'three', 'four']",
        'pageSize': 3,
        'refreshTicks': 1,
        'template': _button(<String, Object?>{
          'type': 'item',
          'item': 'minecraft:paper',
          'name': '{{ entry }}',
        }),
      },
      'closeOnTeleport': true,
      'show': 'true',
      'select': select,
      'actions': <String, Object?>{
        'named': <Object?>[_message],
      },
    },
  ),
  (
    WorkspaceDocKind.inventory,
    'cover-sizes',
    <String, Object?>{
      'title': '&eWindow',
      'resolution': '9x2',
      'slots': <String, Object?>{'0': _button(_icons['item']!)},
    },
  ),
  (
    WorkspaceDocKind.containerPreview,
    'cover',
    <String, Object?>{
      'show': 'true',
      'match': <String, Object?>{
        'blocks': <String>['FURNACE'],
        'entities': <String>['CHEST_MINECART'],
        'priority': 1,
        'vars': <String, Object?>{'word': "'word'", 'end': "'.'"},
      },
      'card': <String, Object?>{
        'show': true,
        'framed': true,
        'title': "'Furnace'",
        'accent': "'#ffcc00'",
        'minHalfWidth': 40,
        'padding': 7,
        'borderWidth': 3,
        'trayPadding': 4,
        'titleHeight': 17,
        'titleGap': 6,
        'backgroundArgb': '#F21B1B22',
        'trayArgb': '#FF33333E',
        'borderArgb': '#FFAAAAAA',
        'titleArgb': '#FFFFFFFF',
      },
      'elements': <Object?>[
        for (final (int index, String type) in const <String>[
          'panel',
          'cell',
          'slot',
          'label',
        ].indexed)
          <String, Object?>{
            'type': type,
            'x': index * 14 - 24,
            'y': 4,
            'z': .1,
            'width': 12,
            'height': 12,
            'size': 12,
            'color': 0xFF55FF55,
            'wellColor': 0xFF222222,
            'index': 0,
            'text': 'vars.word + vars.end',
            'background': 0x80112233,
            'visible': 'i != 1',
            'show': true,
            'repeat': <String, Object?>{'count': 3, 'var': 'i'},
            'style': style,
            'box': box,
          },
      ],
      'textStyle': style,
      'itemStyle': style,
      'scale': .65,
      'viewDistance': 10,
      'contentRefreshTicks': 1,
      'accessCheckTicks': 10,
      'particleLayers': layers,
      'variants': <Object?>[
        <String, Object?>{
          'blocks': <String>['FURNACE'],
          'entities': <String>['CHEST_MINECART'],
          'vars': <String, Object?>{'word': "'other'"},
        },
      ],
    },
  ),
];
