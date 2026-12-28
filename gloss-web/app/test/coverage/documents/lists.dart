import 'package:gloss_editor/state/workspace.dart' show WorkspaceDocKind;
import 'package:mcp_link/mcp_link.dart' show Json;

import 'common.dart';

Json _pixels(String id, Json more) => <String, Object?>{
  'id': id,
  'image': 'coin.png',
  'height': 8,
  'ascent': 7,
  ...more,
};

/// Words, pictures and lists, and what stands on the locator bar.
final List<CoverageDocument> lists = <CoverageDocument>[
  (
    WorkspaceDocKind.animation,
    'cover',
    <String, Object?>{
      'show': 'true',
      'mode': 'ascend',
      'frameIntervalMs': 200,
      'frames': <String>['&eOne', '&bTwo', '&aThree'],
    },
  ),
  (
    WorkspaceDocKind.behavior,
    'cover',
    <String, Object?>{
      'enabled': true,
      'on': <Object?>[
        <String, Object?>{
          'trigger': 'region_enter',
          'region': 'spawn',
          'do': <Object?>[
            <String, Object?>{'type': 'message', 'message': 'Inside'},
          ],
        },
      ],
    },
  ),
  (
    WorkspaceDocKind.emoji,
    'cover',
    <String, Object?>{
      'show': 'true',
      'trigger': ':cover:',
      'emoji': 'U+2764;',
      'enabled': true,
    },
  ),
  // A glyph takes the place of the other one.
  (
    WorkspaceDocKind.emoji,
    'cover-letter',
    <String, Object?>{'trigger': ':letter:', 'emoji': 'U+2764;'},
  ),
  (
    WorkspaceDocKind.glyph,
    'cover',
    <String, Object?>{
      'namespace': 'gloss',
      'font': 'glyphs',
      'glyphs': <Object?>[
        _pixels('coin', const <String, Object?>{
          'emoji': 'cover',
          'fallback': 'C',
          'width': 9,
          'frames': 1,
        }),
      ],
      'overlays': <Object?>[
        for (final String each in const <String>['top', 'center', 'bottom'])
          _pixels(each, <String, Object?>{'anchor': each}),
      ],
      'space': <String, Object?>{
        'enabled': true,
        'range': <int>[-16, 32],
      },
      'waypointStyles': <Object?>[
        <String, Object?>{
          'id': 'quest',
          'nearDistance': 8,
          'farDistance': 80,
          'sprites': <Object?>[
            <String, Object?>{'id': 'near', 'image': 'coin.png'},
            <String, Object?>{'id': 'far', 'image': 'frame.png'},
          ],
        },
      ],
    },
  ),
  (
    WorkspaceDocKind.leaderboard,
    'cover',
    <String, Object?>{
      'source': <String, Object?>{
        'type': 'statistic',
        'statistic': 'MINE_BLOCK',
        'material': 'minecraft:stone',
        'entity': 'minecraft:pig',
        'placeholder': '%level%',
        'key': 'points',
      },
      'size': 5,
      'order': 'desc',
      'reset': 'daily',
      'includeOffline': true,
      'format': <String, Object?>{
        'value': '&e{{ value }}',
        'name': '&7{{ name }}',
      },
      'sample': <String, Object?>{'playersPerTick': 8},
    },
  ),
  (
    WorkspaceDocKind.strings,
    'cover',
    <String, Object?>{
      'locale': 'de_DE',
      'fallback': 'en_US',
      'entries': <String, Object?>{'cover.hello': 'Hallo'},
    },
  ),
  (
    WorkspaceDocKind.names,
    'cover',
    <String, Object?>{
      'materials': <String, Object?>{'minecraft:diamond': 'Gem'},
      'entities': <String, Object?>{'minecraft:pig': 'Oink'},
      'worlds': <String, Object?>{'world': 'Home'},
      'gameModes': <String, Object?>{'survival': 'Living'},
      'dimensions': <String, Object?>{'minecraft:overworld': 'Above'},
      'damageCauses': <String, Object?>{'fall': 'Gravity'},
      'effects': <String, Object?>{'minecraft:speed': 'Quick'},
      'groups': <String, Object?>{'default': 'Guest'},
    },
  ),
  (
    WorkspaceDocKind.waypoint,
    'cover',
    <String, Object?>{
      'show': 'true',
      'anchor': anchor,
      'color': '#ffcc00',
      'style': 'bowtie',
      'range': 200,
      'audience': <String, Object?>{'when': 'true'},
    },
  ),
  // Only a style that no pack has gives way to the fallback.
  (
    WorkspaceDocKind.waypoint,
    'cover-lost',
    <String, Object?>{
      'anchor': anchor,
      'style': 'gloss:lost',
      'fallbackStyle': 'default',
    },
  ),
];
