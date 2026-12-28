import 'package:gloss_editor/state/workspace.dart' show WorkspaceDocKind;
import 'package:mcp_link/mcp_link.dart' show Json;

import 'common.dart';

const List<Object?> _rows = <Object?>[
  <String, Object?>{
    'text': '&eOne <particles:word>word</particles>',
    'show': 'true',
    'scale': 1,
  },
  <String, Object?>{
    'item': <String, Object?>{'type': 'item', 'item': 'minecraft:diamond'},
    'show': 'true',
    'scale': 1,
  },
  <String, Object?>{'block': 'minecraft:stone', 'show': 'true', 'scale': 1},
  <String, Object?>{'entity': 'pig', 'show': 'true', 'scale': 1},
  <String, Object?>{'head': 'Steve', 'show': 'true', 'scale': 1},
  '{{ time.seconds }}',
];

const Json _healthBar = <String, Object?>{
  'glyph': '|',
  'emptyGlyph': '.',
  'healthyColor': '#55ff55',
  'warningColor': '#ffff55',
  'criticalColor': '#ff5555',
  'damageColor': '#ffffff',
  'emptyColor': '#444444',
  'warningThreshold': .6,
  'criticalThreshold': .3,
  'decimals': 1,
};

/// Everything that stands in the world as text, items and blocks.
final List<CoverageDocument> displays = <CoverageDocument>[
  (
    WorkspaceDocKind.hologram,
    'cover-lines',
    <String, Object?>{
      'anchor': <String, Object?>{
        'world': 'world',
        'position': <double>[0, 66, 0],
      },
      'lines': _rows,
      'style': style,
      'box': box,
      'yaw': 0,
      'pitch': 0,
      'show': 'true',
      'viewDistance': 48,
      'refreshTicks': 1,
      'refresh': refresh,
      'particleLayers': layers,
      'hitbox': <String, Object?>{'width': 1, 'height': 1, 'perLine': false},
      'actions': <Object?>[
        <String, Object?>{'type': 'message', 'message': 'Pressed'},
      ],
    },
  ),
  (
    WorkspaceDocKind.hologram,
    'cover-pages',
    <String, Object?>{
      'anchor': <String, Object?>{
        'world': 'world',
        'position': <double>[4, 66, 0],
      },
      'pages': <Object?>[
        <String, Object?>{'id': 'first', 'show': 'true', 'lines': _rows},
        for (final String id in const <String>['second', 'third'])
          <String, Object?>{
            'id': id,
            'lines': <Object?>['&b$id'],
          },
      ],
      'actions': <Object?>[
        for (final (String trigger, String target) in const <(String, String)>[
          ('shift_left_click', 'first'),
          ('left_click', 'next'),
        ])
          <String, Object?>{
            'type': 'navigate',
            'mode': 'page',
            'target': target,
            'trigger': trigger,
            'when': 'true',
            'cooldownTicks': 0,
          },
      ],
    },
  ),
  (
    WorkspaceDocKind.hologram,
    'cover-turned',
    <String, Object?>{
      'anchor': <String, Object?>{
        'world': 'world',
        'position': <double>[0, 66, 0],
      },
      'lines': <Object?>['&eOne'],
      'style': <String, Object?>{'billboard': 'fixed'},
      'yaw': 20,
      'pitch': 10,
    },
  ),
  (
    WorkspaceDocKind.marker,
    'cover',
    <String, Object?>{
      'show': 'true',
      'anchor': anchor,
      'label': '&eMarket',
      'icon': <String, Object?>{'type': 'item', 'item': 'minecraft:diamond'},
      'color': '#ffcc00',
      'distanceScale': true,
      'hideWithin': 2,
      'maxDistance': 200,
      'beam': <String, Object?>{
        'enabled': true,
        'height': 20,
        'width': .3,
        'material': 'minecraft:gold_block',
        'glowColor': '#FFFFCC00',
      },
      'edge': <String, Object?>{'enabled': true, 'margin': .8, 'arrow': '&f>'},
      'trail': <String, Object?>{
        'enabled': true,
        'particle': 'minecraft:dust',
        'spacing': .5,
        'maxPoints': 32,
        'color': '#ffcc00',
      },
      'style': style,
      'box': box,
    },
  ),
  (
    WorkspaceDocKind.bubbleStyle,
    'cover',
    <String, Object?>{
      'prefix': '&7<particles:word>says</particles> ',
      'format': '{message} {{ time.seconds }}',
      'offset': <double>[0, .4, 0],
      // The marks of a named span count too, and none may break over two rows.
      'wordWrapChars': 40,
      'maxAliveMs': 4000,
      'followPlayer': true,
      'hideOwn': false,
      'motion': <String, Object?>{
        'translation': <String, Object?>{'x': '0', 'y': '0.1', 'z': '0'},
        'scale': <String, Object?>{'x': '1', 'y': '1', 'z': '1'},
        'rotation': <String, Object?>{'x': '0', 'y': '0', 'z': '0'},
        'opacity': '1',
      },
      'shimmer': <String, Object?>{
        'spawn': true,
        'flyAway': true,
        'color': '#ffffff',
        'width': 4,
        'durationMs': 800,
        'spawnDelayMs': 100,
        'flyAwayLeadMs': 1200,
      },
      'select': select,
      'style': style,
      'box': box,
      'show': 'true',
      'particleLayers': layers,
      'stackDistance': .3,
      'maxPerSender': 2,
      'overflow': 'replace-oldest',
      'refresh': refresh,
      'blacklistWorlds': <String>['elsewhere'],
    },
  ),
  (
    WorkspaceDocKind.entityOverlays,
    'cover',
    <String, Object?>{
      'enabled': true,
      'range': 16,
      'updateIntervalTicks': 2,
      'maxEntitiesPerViewer': 8,
      'maxActiveOverlays': 32,
      'includePlayers': true,
      'overrideNametag': true,
      'verticalOffset': .5,
      'healthSegments': 10,
      'hitHighlightMs': 600,
      'blacklistWorlds': <String>['elsewhere'],
      'excludedEntityTypes': <String>['bat'],
      'show': 'true',
      'lines': <Object?>[
        <String, Object?>{
          'id': 'name',
          'type': 'insight',
          'text': '&f<particles:word>{{ entity.name }}</particles>',
          'show': 'true',
        },
        <String, Object?>{
          'id': 'bar',
          'type': 'text',
          'text': '{bar} {health} {damage} {{ time.seconds }}',
        },
        <String, Object?>{
          'id': 'off',
          'type': 'text',
          'text': 'off',
          'show': false,
        },
      ],
      'style': style,
      'box': box,
      'healthBar': _healthBar,
      'snapshotReadLimit': 64,
      'particleLayers': layers,
    },
  ),
  for (final (String name, String hides) in const <(String, String)>[
    ('cover-world', 'blacklistWorlds'),
    ('cover-type', 'excludedEntityTypes'),
  ])
    (
      WorkspaceDocKind.entityOverlays,
      name,
      <String, Object?>{
        'enabled': true,
        'show': 'true',
        'lines': <Object?>[
          <String, Object?>{'id': 'name', 'type': 'text', 'text': '{name}'},
        ],
        hides: <String>['world', 'zombie'],
      },
    ),
  (
    WorkspaceDocKind.nameplate,
    'cover',
    <String, Object?>{
      'show': 'true',
      'select': <String, Object?>{...select, 'permission': ''},
      'presentation': <String, Object?>{
        'lines': <Object?>[
          <String, Object?>{'text': '{{ subject.name }}', 'show': 'true'},
          <String, Object?>{'text': '{bar} {health}'},
        ],
        'offset': .3,
        'style': style,
        'box': box,
        'hideSneaking': true,
        'hideInvisible': true,
        'hideSpectator': true,
        'includeNpcs': false,
        'showSelf': true,
        'healthBar': _healthBar,
        'healthSegments': 10,
        'relations': <Object?>[
          <String, Object?>{'when': 'true', 'color': '#55ff55'},
        ],
      },
    },
  ),
  (
    WorkspaceDocKind.damageIndicators,
    'cover',
    <String, Object?>{
      'show': 'true',
      'limits': <String, Object?>{
        'maxPerSecond': 20,
        'lifetimeMs': 1200,
        'minimumDelta': .5,
        'decimals': 1,
        'viewRange': 32,
        'debounceMs': 0,
        'aggregationTicks': 1,
        'maxPendingSamples': 64,
      },
      for (final String kind in const <String>['damage', 'healing'])
        kind: <String, Object?>{
          'when': 'true',
          'presentation': damageNumber(
            '&c<particles:word>{amount}</particles>',
          ),
        },
      'audience': <String, Object?>{'when': 'true'},
    },
  ),
];

/// What flies up from a hit, or from a healing.
Json damageNumber(String format) => <String, Object?>{
  'format': format,
  'offset': <double>[0, .7, 0],
  'motion': <String, Object?>{
    'horizontalSpeed': .6,
    'verticalSpeed': 1.4,
    'verticalAcceleration': -2,
    'spinDegreesPerSecond': 40,
  },
  'transform': <String, Object?>{
    'startScale': 1,
    'endScale': .6,
    'fadeStartFraction': .4,
  },
  'style': style,
  'box': box,
  'refresh': refresh,
  'particleLayers': layers,
};
