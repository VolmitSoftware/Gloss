import 'package:gloss_editor/state/workspace.dart' show WorkspaceDocKind;
import 'package:mcp_link/mcp_link.dart' show Json;

/// A file for the coverage: its kind, its name and what is in it.
typedef CoverageDocument = (WorkspaceDocKind kind, String name, Json file);

/// The values that a display can have, none of them the default.
const Json style = <String, Object?>{
  'billboard': 'center',
  'shadow': true,
  'seeThrough': false,
  'textAlignment': 'center',
  'backgroundArgb': '#50000000',
  'textOpacity': 200,
  'lineWidth': 90,
  'blockLight': 7,
  'skyLight': 7,
  'viewRange': 1,
  'shadowRadius': .5,
  'shadowStrength': 1,
  'cullingWidth': 0,
  'cullingHeight': 0,
  'glowColor': '#FFFFCC00',
  'scaleX': 1,
  'scaleY': 1,
  'scaleZ': 1,
};

const Json box = <String, Object?>{
  'enabled': true,
  'padding': 4,
  'borderWidth': 2,
  'backgroundArgb': '#B31B1B22',
  'borderArgb': '#FFAAAAAA',
};

const Json refresh = <String, Object?>{
  'contentTicks': 1,
  'visibilityTicks': 1,
  'motionTicks': 1,
};

/// Particles around all of a thing, with every number set.
Json layer(
  String id,
  Json target, {
  String geometry = 'outline',
  Json particle = const <String, Object?>{'key': 'minecraft:end_rod'},
}) => <String, Object?>{
  'id': id,
  'target': target,
  'geometry': <String, Object?>{
    'type': geometry,
    ...switch (geometry) {
      'line' => const <String, Object?>{
        'from': <double>[0, 0, 0],
        'to': <double>[1, .5, 0],
      },
      'polyline' => const <String, Object?>{
        'points': <Object?>[
          <double>[0, 0, 0],
          <double>[.5, .5, 0],
          <double>[1, 0, 0],
        ],
      },
      'cuboid' => const <String, Object?>{'width': 1, 'height': 1, 'depth': .4},
      _ => const <String, Object?>{},
    },
    'padding': .1,
    'spacing': .2,
  },
  'placement': <String, Object?>{
    'layer': 'behind',
    'depth': .04,
    'offset': <double>[0, 0, 0],
  },
  'particle': <String, Object?>{
    'count': 1,
    'speed': .02,
    'spread': <double>[.05, .05, .05],
    ...particle,
  },
  'emission': <String, Object?>{
    'intervalTicks': 2,
    'pattern': 'chase',
    'periodTicks': 20,
    'seed': 3,
  },
  'priority': 0,
  'viewDistance': 48,
  'show': 'true',
};

const Json dust = <String, Object?>{
  'key': 'minecraft:dust',
  'color': '#ffcc00',
  'size': 1,
};
const Json trail = <String, Object?>{
  'key': 'minecraft:trail',
  'color': '#ffcc00',
  'travel': <double>[0, 1, 0],
  'durationTicks': 20,
};

Json scope(String name, [Json more = const <String, Object?>{}]) =>
    <String, Object?>{'scope': name, ...more};

/// One layer for each target that a text can have.
final List<Json> layers = <Json>[
  layer('all', scope('text')),
  layer('dust', scope('text'), particle: dust),
  layer('trail', scope('text'), geometry: 'line', particle: trail),
  layer('way', scope('local'), geometry: 'polyline'),
  layer('plate', scope('text'), geometry: 'filledPlane'),
  layer('room', scope('text'), geometry: 'cuboid'),
  layer('point', scope('projection'), geometry: 'point'),
  layer('line', scope('line', <String, Object?>{'line': 1})),
  layer('span', scope('span', <String, Object?>{'name': 'word'})),
  layer('letters', scope('text'), geometry: 'glyphFill'),
  layer('box', scope('local'), geometry: 'cuboid'),
  // Together more than one tick lets through, so that the first one wins.
  _crowd('crowd', dust),
  _crowd('others', const <String, Object?>{'key': 'minecraft:end_rod'}),
];

Json _crowd(String id, Json particle) =>
    layer(id, scope('text'), geometry: 'filledPlane', particle: particle)
      ..['emission'] = <String, Object?>{'pattern': 'steady'}
      ..['geometry'] = <String, Object?>{'type': 'filledPlane', 'spacing': .05};

/// Two looks that both hold. The first one shows, until its condition, its
/// priority or its name gives way to the second, which looks as the document.
List<Json> looks(Json presentation, {Json other = const <String, Object?>{}}) =>
    <Json>[
      for (final (String id, Json each) in <(String, Json)>[
        ('b', presentation),
        ('c', other),
      ])
        <String, Object?>{
          'id': id,
          'priority': 1,
          'when': 'true',
          'presentation': each,
        },
    ];

const Json select = <String, Object?>{'priority': 0, 'when': 'true'};

const Json anchor = <String, Object?>{
  'world': 'world',
  'x': 0,
  'y': 66,
  'z': 0,
};

/// All that a channel does with a message, which a look can change as a whole.
const Json channelMessage = <String, Object?>{
  'format': '{{ channel.name }} {{ sender.name }}{{ card }}: {{ message }}',
  'card': <String>['&eCard {{ sender.name }}'],
  'mentions': <String, Object?>{
    'enabled': true,
    'pattern': '@{name}',
    'render': '&6@{{ mention.name }}',
    'messageFormat': '&e{{ sender.name }}: {{ message }}',
    'sound': 'minecraft:block.note_block.bell',
    'permission': '',
  },
  'items': <String, Object?>{
    'enabled': true,
    'token': '[item]',
    'permission': '',
    'render': '&b{{ item.name }}',
  },
  'links': <String, Object?>{'enabled': true, 'render': '&9{{ link.host }}'},
  'filters': <Object?>[
    <String, Object?>{'match': 'garden', 'replace': 'park'},
  ],
  'throttle': <String, Object?>{
    'repeatWindowTicks': 100,
    'maxRepeats': 1,
    'minIntervalTicks': 10,
  },
  'filtering': <String, Object?>{
    'maxInputCharacters': 4096,
    'maxOutputCharacters': 16384,
    'maxPatternCharacters': 1024,
    'maxReplacementCharacters': 4096,
    'maxFilters': 64,
    'maxMatches': 4096,
    'maxProgramSize': 16384,
    'maxNestingDepth': 32,
    'maxWorkUnits': 2000000,
    'budgetMicros': 2000,
    'onLimit': 'drop',
  },
};
