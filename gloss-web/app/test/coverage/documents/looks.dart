import 'package:gloss_editor/state/workspace.dart' show WorkspaceDocKind;
import 'package:mcp_link/mcp_link.dart' show Json;

import 'common.dart';
import 'displays.dart' show damageNumber;

const Json _words = <String, Object?>{
  'type': 'decoration',
  'icon': <String, Object?>{'type': 'text', 'text': 'Word'},
};

const Json _gem = <String, Object?>{
  'type': 'decoration',
  'icon': <String, Object?>{'type': 'item', 'item': 'minecraft:diamond'},
};

Json _component(Json data) => <String, Object?>{
  'id': 'only',
  'offset': <double>[0, 0, 0],
  'data': data,
};

/// A small document of every kind that can look another way for a player.
final List<CoverageDocument> lookDocuments = <CoverageDocument>[
  for (final (int index, (WorkspaceDocKind kind, Json file)) in _files.indexed)
    (kind, 'cover-looks-$index', file),
];

final List<(WorkspaceDocKind, Json)> _files = <(WorkspaceDocKind, Json)>[
  (
    WorkspaceDocKind.hologram,
    <String, Object?>{
      'anchor': <String, Object?>{
        'world': 'world',
        'position': <double>[0, 66, 0],
      },
      'lines': <Object?>['Usual'],
      'variants': looks(const <String, Object?>{
        'lines': <Object?>['&6Other'],
      }),
    },
  ),
  (
    WorkspaceDocKind.entityOverlays,
    <String, Object?>{
      'enabled': true,
      'healthSegments': 10,
      'lines': <Object?>[
        <String, Object?>{'id': 'a', 'type': 'text', 'text': 'Usual {bar}'},
      ],
      'variants': looks(const <String, Object?>{
        'lines': <Object?>[
          <String, Object?>{'id': 'b', 'type': 'text', 'text': '&6{bar}'},
        ],
        'verticalOffset': .9,
        'healthSegments': 6,
      }),
    },
  ),
  (
    WorkspaceDocKind.nameplate,
    <String, Object?>{
      'select': select,
      'presentation': <String, Object?>{
        'lines': <Object?>[
          <String, Object?>{'text': '{{ subject.name }}'},
        ],
      },
      'variants': looks(const <String, Object?>{
        'lines': <Object?>[
          <String, Object?>{'text': '&6{{ subject.name }}'},
        ],
      }),
    },
  ),
  (
    WorkspaceDocKind.nametag,
    <String, Object?>{
      'select': select,
      'presentation': <String, Object?>{'prefix': 'Usual '},
      'variants': looks(const <String, Object?>{'prefix': '&6Other '}),
    },
  ),
  (
    WorkspaceDocKind.damageIndicators,
    <String, Object?>{
      for (final String each in const <String>['damage', 'healing'])
        each: <String, Object?>{
          'when': 'true',
          'presentation': damageNumber('{amount}'),
          'variants': looks(
            damageNumber('&6{amount}!'),
            other: damageNumber('{amount}'),
          ),
        },
      'audience': <String, Object?>{'when': 'true'},
    },
  ),
  (
    WorkspaceDocKind.realDrops,
    <String, Object?>{
      'presentation': <String, Object?>{
        'labels': <String, Object?>{'enabled': true, 'format': '{type}'},
      },
      'audience': <String, Object?>{'when': 'true'},
      'variants': looks(const <String, Object?>{
        'labels': <String, Object?>{'format': '&6{type}'},
        'scale': <String, Object?>{'defaultScale': 1},
      }),
    },
  ),
  (
    WorkspaceDocKind.scoreboard,
    <String, Object?>{
      'select': select,
      'presentation': <String, Object?>{
        'title': 'Usual',
        'lines': <Object?>['line'],
      },
      'variants': looks(const <String, Object?>{'title': '&6Other'}),
    },
  ),
  (
    WorkspaceDocKind.surface,
    <String, Object?>{
      'surface': 'actionbar',
      'select': select,
      'presentation': <String, Object?>{'text': 'Usual'},
      'variants': looks(
        const <String, Object?>{'text': '&6Other'},
        other: const <String, Object?>{'text': 'Usual'},
      ),
    },
  ),
  (
    WorkspaceDocKind.tablist,
    <String, Object?>{
      'headerFooter': <String, Object?>{
        'enabled': true,
        'presentation': <String, Object?>{'header': 'Up', 'footer': 'Down'},
        'variants': looks(const <String, Object?>{'header': '&6Up'}),
      },
      'listNames': <String, Object?>{
        'enabled': true,
        'presentation': <String, Object?>{'format': '{{ subject.name }}'},
        'variants': looks(const <String, Object?>{
          'format': '&6{{ subject.name }}',
        }),
      },
    },
  ),
  (
    WorkspaceDocKind.tablist,
    <String, Object?>{
      'headerFooter': <String, Object?>{
        'enabled': false,
        'presentation': <String, Object?>{'header': '', 'footer': ''},
      },
      'listNames': <String, Object?>{
        'enabled': false,
        'presentation': <String, Object?>{'format': ''},
      },
      'layout': <String, Object?>{
        'enabled': true,
        ..._cell('Usual'),
        'variants': looks(_cell('&6Other'), other: _cell('Usual')),
      },
    },
  ),
  (
    WorkspaceDocKind.connections,
    <String, Object?>{
      'join': <String, Object?>{
        'enabled': true,
        'presentation': <String, Object?>{'text': 'Usual'},
        'variants': <Object?>[
          for (final String each in const <String>['Other', 'Third'])
            <String, Object?>{
              'priority': 1,
              'when': 'true',
              'presentation': <String, Object?>{'text': '&6$each'},
            },
        ],
      },
    },
  ),
  (
    WorkspaceDocKind.channel,
    <String, Object?>{
      'channel': <String, Object?>{'name': 'looks'},
      'format': '{{ sender.name }}: {{ message }}',
      'variants': <Object?>[
        for (final (String id, Json each) in <(String, Json)>[
          ('b', channelMessage),
          ('c', const <String, Object?>{}),
        ])
          <String, Object?>{'id': id, 'priority': 1, 'when': 'true', ...each},
      ],
    },
  ),
  (
    WorkspaceDocKind.inventory,
    <String, Object?>{
      'title': 'Usual',
      'resolution': '9x1',
      'mask': <String>['a........'],
      'keys': <String, Object?>{'a': _gem},
      'select': select,
      'variants': looks(const <String, Object?>{'title': '&6Other'}),
    },
  ),
  (
    WorkspaceDocKind.menu,
    <String, Object?>{
      'offset': <double>[0, 0, 3],
      'components': <Object?>[_component(_gem)],
      'variants': <Object?>[
        for (final (String id, Json each) in <(String, Json)>[
          ('b', _words),
          ('c', _gem),
        ])
          <String, Object?>{
            'id': id,
            'priority': 1,
            'when': 'true',
            'components': <Object?>[_component(each)],
            'particleLayers': <Object?>[layer('all', scope('projection'))],
          },
      ],
    },
  ),
];

Json _cell(String text) => <String, Object?>{
  'entries': 20,
  'slots': <Object?>[
    <String, Object?>{'column': 0, 'row': 0, 'text': text},
  ],
};
