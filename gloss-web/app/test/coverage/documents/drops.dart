import 'package:gloss_editor/state/workspace.dart' show WorkspaceDocKind;
import 'package:mcp_link/mcp_link.dart' show Json;

import 'common.dart';

Json _axes(String each) => <String, Object?>{'x': each, 'y': each, 'z': each};

Json _clip(String trigger, List<Json> tracks) => <String, Object?>{
  'trigger': trigger,
  'durationTicks': 40,
  'loop': true,
  'tracks': tracks,
};

Json _track(String target, List<Json> frames, [String blend = 'REPLACE']) =>
    <String, Object?>{'target': target, 'blend': blend, 'keyframes': frames};

Json _frame(double tick, double value) => <String, Object?>{
  'tick': tick,
  'value': value,
  'easing': 'LINEAR',
};

/// All the way what the material table [name] says.
List<Json> _table(String name) => <Json>[
  <String, Object?>{'tick': 0, 'materialMap': name, 'easing': 'HOLD'},
];

Json _warmth(int glow, int light) => <String, Object?>{
  for (final String item in const <String>['oak_planks', 'cobblestone'])
    'minecraft:$item': <String, Object?>{'glow': glow, 'lightLevel': light},
};

const Json _motion = <String, Object?>{
  'tumble': true,
  'speedMultiplier': 1,
  'degreesPerSecondX': 200,
  'degreesPerSecondY': 100,
  'degreesPerSecondZ': 50,
  'variance': .4,
  'changeOnBounce': true,
  'velocityInfluence': 1,
  'submergedSpinMultiplier': .4,
  'groundRollMultiplier': 1,
};

Json _landing(String mode) => <String, Object?>{
  'mode': mode,
  'tiltDegrees': 12,
  'randomYaw': true,
  'transitionTicks': 6,
  'faceAttraction': .4,
  'movingFaceAttraction': .2,
  'alignmentDegrees': 1,
  'settleDelayTicks': 4,
};

Json _labels({required bool isVertical}) => <String, Object?>{
  'enabled': true,
  'yOffset': .55,
  'format': '&7{count}x {type} {{ time.seconds }}',
  'useItemDisplayNames': true,
  'names': <String, Object?>{'OAK_PLANKS': 'Planks'},
  'bundle': <String, Object?>{
    'format': '&7Bundle {total}: {contents}',
    'entryLimit': 2,
    'vertical': isVertical,
    'headerFormat': '&eBundle {total}',
    'entryFormat': '&7- {count}x {type}',
    'moreFormat': '&8+{remaining}',
  },
  'style': style,
  'box': box,
  'show': 'true',
  'preserveCustomNames': true,
  'refresh': refresh,
};

/// What a drop can be, a few settings in each file: every one of them is
/// thrown anew for every change.
final Map<String, Json> _presentations = <String, Json>{
  'move': <String, Object?>{
    'limits': <String, Object?>{
      'updateIntervalTicks': 1,
      'settledPollIntervalTicks': 4,
      'maxVisualsPerStack': 5,
      'maxVisualsPerChunk': 64,
      'viewRange': 64,
      'spread': .3,
    },
    'scale': <String, Object?>{
      'defaultScale': .5,
      'flatItems': .5,
      'thinBlocks': .5,
    },
    'motion': _motion,
    'landing': _landing('FLAT'),
    'physics': <String, Object?>{
      'enabled': true,
      'gravityMultiplier': 1,
      'bounce': .4,
      'waterBuoyancy': .5,
      'waterDrag': .3,
    },
  },
  'tilt': <String, Object?>{'motion': _motion, 'landing': _landing('NATURAL')},
  'label': <String, Object?>{'labels': _labels(isVertical: true)},
  'line': <String, Object?>{'labels': _labels(isVertical: false)},
  'filters': <String, Object?>{
    'filters': <String, Object?>{
      'disabledWorlds': <String>['elsewhere'],
      'materialBlacklist': <String>['bedrock'],
      'onlyPlayerDrops': false,
    },
  },
  'elsewhere': <String, Object?>{
    'filters': <String, Object?>{
      'disabledWorlds': <String>['world'],
    },
  },
  'never': <String, Object?>{
    'filters': <String, Object?>{
      'materialBlacklist': <String>['cobblestone'],
    },
  },
  'script': <String, Object?>{
    'script': <String, Object?>{
      'enabled': true,
      'vars': <String, Object?>{'lift': '0.1'},
      'offset': <String, Object?>{'x': '0', 'y': 'lift', 'z': '0'},
      'rotation': _axes('0'),
      'scale': _axes('1'),
      'glow': '0',
      'visible': 'true',
    },
  },
  'clips': <String, Object?>{
    'animation': <String, Object?>{
      'enabled': true,
      'materialProperties': <String, Object?>{
        'warm': _warmth(0xFFFF8800, 12),
        'less': _warmth(0xFF0088FF, 3),
      },
      'profiles': <Object?>[
        <String, Object?>{
          'id': 'all',
          'priority': 0,
          'materials': <String>['*'],
          'clips': <Object?>[
            _clip('SPAWN', <Json>[
              _track('SCALE_X', <Json>[_frame(0, .5), _frame(10, 1)]),
              _track('SCALE_X', <Json>[_frame(0, 2)], 'MULTIPLY'),
            ]),
            _clip('AIRBORNE', <Json>[
              _track('OFFSET_Y', <Json>[_frame(0, .1), _frame(20, .4)]),
              _track('OFFSET_Y', <Json>[_frame(0, .2)], 'ADD'),
            ]),
            _clip('SETTLED', <Json>[
              _track('OFFSET_X', <Json>[_frame(0, 0), _frame(20, .4)]),
              _track('GLOW', _table('warm')),
              _track('LIGHT_LEVEL', _table('warm')),
            ]),
          ],
        },
      ],
    },
  },
  // Both are for the same items, so the higher one counts.
  'profiles': <String, Object?>{
    'animation': <String, Object?>{
      'enabled': true,
      'profiles': <Object?>[
        for (final (String id, double priority, double size)
            in const <(String, double, double)>[('b', 1, 2), ('c', 1, .5)])
          <String, Object?>{
            'id': id,
            'priority': priority,
            'materials': <String>['*'],
            'clips': <Object?>[
              _clip('SPAWN', <Json>[
                _track('SCALE_X', <Json>[_frame(0, size)]),
              ]),
            ],
          },
      ],
    },
  },
  'layers': <String, Object?>{
    'labels': <String, Object?>{
      'enabled': true,
      'format': '<particles:word>{type}</particles>',
    },
    'particleLayers': layers,
  },
};

/// Dropped items, which move by everything at once.
final List<CoverageDocument> drops = <CoverageDocument>[
  for (final MapEntry<String, Json> each in _presentations.entries)
    (
      WorkspaceDocKind.realDrops,
      'cover-${each.key}',
      <String, Object?>{
        'presentation': each.value,
        'audience': <String, Object?>{'when': 'true'},
      },
    ),
];
