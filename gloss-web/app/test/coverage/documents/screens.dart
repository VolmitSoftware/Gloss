import 'package:gloss_editor/state/workspace.dart' show WorkspaceDocKind;
import 'package:mcp_link/mcp_link.dart' show Json;

import 'common.dart';

const List<Object?> _lines = <Object?>[
  'plain',
  <String, Object?>{
    'text': 'Online {{ server.online }}',
    'value': '7',
    'format': 'number',
    'id': 'online',
    'show': 'true',
  },
  <String, Object?>{'text': 'fixed', 'value': '&aup', 'format': 'fixed'},
  <String, Object?>{'section': 'more'},
];

const Json _score = <String, Object?>{
  'title': 'Points',
  'value': '12',
  'renderType': 'integer',
  'format': 'fixed',
  'valueText': '&a12',
  'show': 'true',
  'subjects': 'true',
  'refreshTicks': 1,
  'conflict': 'yield',
};

const Json _face = <String, Object?>{'value': 'e30=', 'signature': 'e30='};

const Json _cells = <String, Object?>{
  'entries': 60,
  'slots': <Object?>[
    <String, Object?>{
      'column': 0,
      'row': 0,
      'text': '&eTop',
      'skin': 'Steve',
      'ping': 40,
      'hat': true,
    },
  ],
  'sections': <Object?>[
    <String, Object?>{
      'id': 'all',
      'column': 1,
      'row': 1,
      'columns': 1,
      'rows': 2,
      'filter': 'true',
      'format': '{{ subject.name }}',
      'sort': <Object?>[
        <String, Object?>{
          'expression': 'subject.ping',
          'type': 'number',
          'direction': 'ascending',
        },
      ],
      'overflow': 'count',
      'overflowFormat': '&7+{count}',
      'includeNpcs': false,
      'skin': 'own',
      'hat': true,
    },
  ],
  'skins': <String, Object?>{'own': _face},
};

const Json _links = <String, Object?>{
  'links': <Object?>[
    <String, Object?>{'type': 'website', 'url': 'https://example.com'},
    <String, Object?>{'label': 'Shop', 'url': 'https://example.com/shop'},
  ],
};

/// Everything on the player's screen.
final List<CoverageDocument> screens = <CoverageDocument>[
  (
    WorkspaceDocKind.scoreboard,
    'cover',
    <String, Object?>{
      'show': 'true',
      'select': select,
      'presentation': <String, Object?>{
        'title': '&eTitle {{ time.seconds }}',
        'lines': _lines,
        'hideNumbers': false,
        'layout': <String, Object?>{
          'sections': <String, Object?>{
            'more': <Object?>[
              'inside',
              <String, Object?>{
                'text': 'two',
                'value': '{{ time.seconds }}',
                'format': 'fixed',
              },
              <String, Object?>{'section': 'deep'},
            ],
            'less': <Object?>['other'],
            'deep': <Object?>['below'],
          },
          'refresh': <String, Object?>{
            'titleTicks': 1,
            'textTicks': 1,
            'valueTicks': 1,
          },
        },
      },
      'objectives': <String, Object?>{
        'playerList': _score,
        'belowName': _score,
      },
    },
  ),
  (
    WorkspaceDocKind.scoreboard,
    'cover-long',
    <String, Object?>{
      'select': select,
      'presentation': <String, Object?>{
        'title': '&eTitle',
        'lines': <Object?>[
          for (int line = 0; line < 12; line++) 'Line $line',
          <String, Object?>{'section': 'more'},
        ],
        'layout': <String, Object?>{
          'sections': <String, Object?>{
            'more': <Object?>[
              for (int line = 0; line < 6; line++) 'More $line',
            ],
          },
          'overflow': 'truncate',
        },
      },
    },
  ),
  (
    WorkspaceDocKind.scoreboard,
    'cover-pages',
    <String, Object?>{
      'select': select,
      'presentation': <String, Object?>{
        'title': '&eTitle',
        'hideNumbers': false,
        'layout': <String, Object?>{
          'pages': <Object?>[
            <String, Object?>{
              'id': 'first',
              'title': 'First',
              'lines': _lines,
              'show': 'true',
              'durationTicks': 20,
            },
            <String, Object?>{
              'id': 'second',
              'lines': <Object?>['second'],
              'durationTicks': 20,
            },
          ],
          'sections': <String, Object?>{
            'more': <Object?>['inside'],
            'less': <Object?>['other'],
          },
        },
      },
    },
  ),
  (
    WorkspaceDocKind.surface,
    'cover-bar',
    <String, Object?>{
      'surface': 'bossbar',
      'show': 'true',
      'select': select,
      'presentation': _bar,
      'group': 'main',
      'automatic': true,
      'delivery': _delivery,
    },
  ),
  (
    WorkspaceDocKind.surface,
    'cover-title',
    <String, Object?>{
      'surface': 'title',
      'select': select,
      'presentation': <String, Object?>{
        'title': '&eTitle',
        'subtitle': '&7Under it',
        'priority': 'status',
        'fadeInTicks': 5,
        'stayTicks': 20,
        'fadeOutTicks': 5,
        'trigger': 'repeat',
        'repeatTicks': 40,
      },
      'group': 'main',
      'automatic': true,
      'delivery': _delivery,
      'on': <Object?>[
        <String, Object?>{
          'trigger': 'interval',
          'everyTicks': 30,
          'delayTicks': 2,
          'when': 'true',
        },
        <String, Object?>{'trigger': 'join', 'delayTicks': 2, 'when': 'true'},
      ],
    },
  ),
  (
    WorkspaceDocKind.surface,
    'cover-line',
    <String, Object?>{
      'surface': 'actionbar',
      'select': select,
      'presentation': <String, Object?>{
        'text': '&eLine {{ time.seconds }}',
        // Of the other surfaces, so that it can become one of them.
        'title': '&eBar',
        'progress': '0.5',
        'slots': <String>['left'],
        'priority': 'status',
        'ttlTicks': 30,
      },
      'group': 'main',
      'automatic': false,
      'on': <Object?>[
        <String, Object?>{'trigger': 'join', 'delayTicks': 2, 'when': 'true'},
      ],
      'delivery': _delivery,
    },
  ),
  (
    WorkspaceDocKind.surface,
    'cover-timed',
    <String, Object?>{
      'surface': 'actionbar',
      'select': select,
      'presentation': <String, Object?>{'text': '&eLine', 'ttlTicks': 30},
      'automatic': false,
      'on': <Object?>[
        <String, Object?>{'trigger': 'interval', 'everyTicks': 30},
      ],
    },
  ),
  (
    WorkspaceDocKind.tablist,
    'cover',
    <String, Object?>{
      'show': 'true',
      'headerFooter': <String, Object?>{
        'enabled': true,
        'show': 'true',
        'presentation': <String, Object?>{'header': 'Up', 'footer': 'Down'},
      },
      'listNames': <String, Object?>{
        'enabled': true,
        'show': 'true',
        'presentation': <String, Object?>{'format': '{{ subject.name }}'},
      },
      'layout': <String, Object?>{..._cells, 'enabled': true, 'show': 'true'},
    },
  ),
  (
    WorkspaceDocKind.tablist,
    'cover-names',
    <String, Object?>{
      'headerFooter': <String, Object?>{
        'enabled': false,
        'presentation': <String, Object?>{'header': '', 'footer': ''},
      },
      'listNames': <String, Object?>{
        'enabled': true,
        'presentation': <String, Object?>{'format': '{{ subject.name }}'},
      },
      'sort': <String, Object?>{'enabled': true, 'weight': 'subject.ping'},
      'layout': <String, Object?>{..._cells, 'enabled': false},
    },
  ),
  (
    WorkspaceDocKind.motd,
    'cover',
    <String, Object?>{
      'show': 'true',
      'favicon': 'coin.png',
      'icons': <String>['coin.png', 'frame.png'],
      'state': 'normal',
      'rotation': <String, Object?>{'mode': 'weighted', 'intervalSeconds': 1},
      'entries': <Object?>[
        <String, Object?>{
          'lines': <String>['&eFirst', '&7line'],
          'favicon': 'coin.png',
          'icons': <String>['coin.png'],
          'sample': <String>['One', 'Two'],
          'sampleMode': 'replace',
          'version': 'Gloss 26',
          'online': '12',
          'max': '100',
          'show': 'true',
          'weight': 1,
          'select': <String, Object?>{
            'hostnames': <String>['play.example.org'],
            'minProtocol': 0,
            'maxProtocol': 100000,
            'zone': 'UTC',
            'startTime': '08:00',
            'endTime': '18:00',
            'days': <int>[1, 2, 3, 4, 5, 6, 7],
            'states': <String>['normal'],
            'minOnline': 0,
            'maxOnline': 1000,
          },
          'counts': <String, Object?>{
            'onlineMode': 'fixed',
            'onlineValue': 4,
            'maximumMode': 'fixed',
            'maximumValue': 50,
            'hide': false,
          },
        },
        <String, Object?>{
          'lines': <String>['&bSecond'],
          'weight': 5,
        },
      ],
      ..._links,
    },
  ),
  (
    WorkspaceDocKind.motd,
    'cover-turns',
    <String, Object?>{
      'icons': <String>['coin.png', 'frame.png'],
      'rotation': <String, Object?>{'mode': 'time', 'intervalSeconds': 1},
      'entries': <Object?>[
        for (final String each in const <String>['One', 'Two', 'Three'])
          <String, Object?>{
            'lines': <String>[each],
          },
      ],
      'serverLinks': <String, Object?>{'enabled': true, ..._links},
    },
  ),
  (
    WorkspaceDocKind.connections,
    'cover',
    <String, Object?>{
      'show': 'true',
      for (final String each in const <String>[
        'join',
        'leave',
        'firstJoin',
        'switch',
      ])
        each: <String, Object?>{
          'enabled': true,
          'show': 'true',
          'audience': 'server',
          'presentation': <String, Object?>{
            'text': '&e{{ player.name }} $each',
          },
        },
    },
  ),
  (
    WorkspaceDocKind.channel,
    'cover',
    <String, Object?>{
      'show': 'true',
      'channel': <String, Object?>{
        'name': 'cover',
        'aliases': <String>['c'],
        'default': true,
        'scope': 'radius',
        'radius': 32,
        'permission': '',
        'priority': 5,
        'cooldownTicks': 20,
      },
      ...channelMessage,
    },
  ),
];

const Json _delivery = <String, Object?>{
  'mode': 'queue',
  'preempt': 'higher',
  'maxPending': 4,
  'overflow': 'reject',
  'cooldownTicks': 0,
  'deduplicate': 'none',
  'expireTicks': 100,
};

const Json _bar = <String, Object?>{
  'title': '&eBar {{ time.seconds }}',
  'progress': '0.5',
  'color': 'blue',
  'style': 'segmented_10',
  'priority': 'status',
  'flags': <String>['darken_sky', 'create_fog'],
};
