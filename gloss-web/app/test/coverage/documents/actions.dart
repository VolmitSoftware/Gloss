import 'package:mcp_link/mcp_link.dart' show Json;

Json _says(String message) => <String, Object?>{
  'type': 'message',
  'message': message,
};
List<Object?> _runs(String message) => <Object?>[_says(message)];

const Json _icon = <String, Object?>{
  'type': 'item',
  'item': 'minecraft:diamond',
  'name': '&bGem',
};

/// An action, and what runs before it so that there is something it works on.
typedef TriedAction = (List<Json> before, Json action);

final List<TriedAction> actions = <TriedAction>[
  for (final Json each in _alone) (const <Json>[], each),
  for (final String type in const <String>['addState', 'clearState'])
    (
      const <Json>[
        <String, Object?>{'type': 'setState', 'key': 'coins', 'value': '2'},
      ],
      <String, Object?>{'type': type, 'key': 'coins', 'value': '3'},
    ),
  // One that shows already gives way to the same or a higher priority.
  (
    const <Json>[
      <String, Object?>{
        'type': 'title',
        'title': 'Before',
        'priority': 'status',
      },
    ],
    <String, Object?>{'type': 'title', 'title': 'Now', 'priority': 'progress'},
  ),
  (
    const <Json>[
      <String, Object?>{'type': 'surface', 'surface': 'cover-line'},
    ],
    <String, Object?>{
      'type': 'actionbar',
      'text': 'Beside it',
      'slots': <String>['left'],
      'priority': 'pinned',
    },
  ),
  (
    const <Json>[
      <String, Object?>{'type': 'surface', 'surface': 'cover-line'},
    ],
    <String, Object?>{
      'type': 'actionbar',
      'text': 'Before it',
      'slots': <String>['center'],
      'priority': 'pinned',
    },
  ),
  (
    const <Json>[
      <String, Object?>{'type': 'bossbar', 'id': 'bar', 'title': 'Before'},
    ],
    <String, Object?>{'type': 'bossbar', 'id': 'bar', 'title': 'Now'},
  ),
  (
    <Json>[
      for (final String id in const <String>['one', 'two', 'three'])
        <String, Object?>{'type': 'bossbar', 'id': id, 'title': id},
    ],
    <String, Object?>{
      'type': 'bossbar',
      'id': 'bar',
      'title': 'Fourth',
      'priority': 'ambient',
    },
  ),
  (
    const <Json>[
      <String, Object?>{'type': 'cooldown', 'key': 'gift', 'ticks': 40},
    ],
    <String, Object?>{
      'type': 'cooldown',
      'key': 'gift',
      'ticks': 40,
      'then': _runs('Ready'),
      'else': _runs('Wait'),
    },
  ),
  (
    const <Json>[
      <String, Object?>{
        'type': 'glow',
        'color': '#00ff00',
        'purpose': 'mark',
        'priority': 1,
      },
    ],
    <String, Object?>{
      'type': 'glow',
      'color': '#ffcc00',
      'purpose': 'other',
      'priority': 1,
    },
  ),
];

/// One of every action, with every field that has a value of its own.
final List<Json> _alone = <Json>[
  <String, Object?>{
    ..._says('&eHello'),
    'trigger': 'any',
    'when': 'true',
    'cooldownTicks': 0,
  },
  <String, Object?>{'type': 'command', 'command': 'spawn', 'source': 'server'},
  <String, Object?>{
    'type': 'sound',
    'sound': 'minecraft:block.note_block.bell',
    'source': 'master',
    'volume': 1,
    'pitch': 1,
  },
  <String, Object?>{
    'type': 'teleport',
    'world': 'minecraft:overworld',
    'x': 4,
    'y': 70,
    'z': 5,
    'yaw': 90,
    'pitch': 10,
  },
  <String, Object?>{'type': 'connect', 'server': 'lobby'},
  <String, Object?>{
    'type': 'navigate',
    'mode': 'push',
    'target': 'cover-looks',
  },
  <String, Object?>{
    'type': 'title',
    'title': '&eTitle',
    'subtitle': '&7Under it',
    'fadeInTicks': 4,
    'stayTicks': 20,
    'fadeOutTicks': 6,
    'priority': 'notice',
  },
  <String, Object?>{
    'type': 'actionbar',
    'text': '&eLine',
    'ticks': 20,
    'slots': <String>['left'],
    'priority': 'notice',
  },
  <String, Object?>{
    'type': 'bossbar',
    'id': 'bar',
    'title': '&eBar',
    'progress': '0.5',
    'color': 'blue',
    'style': 'segmented_10',
    'ticks': 20,
    'priority': 'notice',
  },
  <String, Object?>{'type': 'close'},
  <String, Object?>{
    'type': 'inventory',
    'id': 'cover-looks',
    'args': <String, Object?>{'page': '2'},
  },
  <String, Object?>{'type': 'setSession', 'var': 'word', 'value': 'other'},
  <String, Object?>{
    'type': 'prompt',
    'kind': 'anvil',
    'var': 'word',
    'label': 'Word',
    'initial': 'start',
    'timeoutTicks': 40,
    'then': _runs('Answered {{ session.word }}'),
  },
  <String, Object?>{
    'type': 'book',
    'title': 'Rules',
    'author': 'Gloss',
    'pages': <String>['&0First', 'Second'],
  },
  <String, Object?>{
    'type': 'give',
    'item': _icon,
    'amount': '3',
    'dropIfFull': true,
  },
  <String, Object?>{
    'type': 'take',
    'item': _icon,
    'amount': '3',
    'denyMessage': '&cNot enough',
  },
  <String, Object?>{
    'type': 'take',
    'item': _icon,
    'amount': '64',
    'denyMessage': '&cNot enough',
  },
  <String, Object?>{
    'type': 'economy',
    'op': 'withdraw',
    'amount': '50',
    'denyMessage': '&cNot enough',
  },
  <String, Object?>{'type': 'delay', 'ticks': 10},
  <String, Object?>{
    'type': 'sequence',
    'steps': <Object?>[
      <String, Object?>{'atTicks': 0, ..._says('First')},
      <String, Object?>{'atTicks': 10, ..._says('Second')},
    ],
    'skippable': true,
    'once': 'seen.intro',
    'onSkip': _runs('Skipped'),
  },
  <String, Object?>{
    'type': 'parallel',
    'branches': <Object?>[_runs('One'), _runs('Two')],
  },
  <String, Object?>{
    'type': 'repeat',
    'times': 3,
    'everyTicks': 4,
    'steps': _runs('Again'),
    'while': 'true',
  },
  <String, Object?>{
    'type': 'if',
    'when': 'true',
    'then': _runs('Yes'),
    'else': _runs('No'),
  },
  <String, Object?>{
    'type': 'if',
    'when': 'false',
    'then': _runs('Yes'),
    'else': _runs('No'),
  },
  <String, Object?>{
    'type': 'switch',
    'on': 'viewer.name',
    'cases': <String, Object?>{'Builder': _runs('Case')},
    'default': _runs('Usual'),
  },
  <String, Object?>{
    'type': 'switch',
    'on': 'viewer.name',
    'cases': <String, Object?>{'Nobody': _runs('Case')},
    'default': _runs('Usual'),
  },
  <String, Object?>{
    'type': 'chance',
    'percent': 100,
    'then': _runs('Luck'),
    'else': _runs('None'),
  },
  <String, Object?>{
    'type': 'chance',
    'percent': 0,
    'then': _runs('Luck'),
    'else': _runs('None'),
  },
  <String, Object?>{
    'type': 'cooldown',
    'key': 'gift',
    'ticks': 40,
    'then': _runs('Ready'),
    'else': _runs('Wait'),
  },
  <String, Object?>{
    'type': 'emit',
    'name': 'opened',
    'args': <String, Object?>{'door': 'north'},
  },
  <String, Object?>{
    'type': 'broadcast',
    'message': '&eAll',
    'scope': 'radius',
    'radius': 8,
    'permission': 'gloss.staff',
  },
  <String, Object?>{
    'type': 'effect',
    'effect': 'minecraft:speed',
    'ticks': 40,
    'amplifier': 1,
    'target': 'viewer',
  },
  <String, Object?>{
    'type': 'particle',
    'particle': 'minecraft:flame',
    'count': 5,
    'offset': .5,
    'at': 'viewer',
  },
  <String, Object?>{'type': 'stop'},
  <String, Object?>{
    'type': 'setState',
    'key': 'coins',
    'value': '5',
    'target': 'viewer',
  },
  <String, Object?>{
    'type': 'sky',
    'purpose': 'night',
    'time': 18000,
    'weather': 'rain',
    'border': <String, Object?>{
      'centerX': 0,
      'centerZ': 0,
      'size': 12,
      'warningBlocks': 3,
    },
    'fadeTicks': 20,
  },
  <String, Object?>{
    'type': 'camera',
    'path': <Object?>[
      <String, Object?>{
        'x': 2,
        'y': 70,
        'z': 3,
        'yaw': 20,
        'pitch': 10,
        'durationTicks': 10,
      },
      <String, Object?>{
        'x': 4,
        'y': 72,
        'z': 5,
        'yaw': 40,
        'pitch': 20,
        'durationTicks': 20,
      },
    ],
    'skippable': true,
    'letterbox': true,
  },
  <String, Object?>{
    'type': 'glow',
    'target': 'viewer',
    'color': '#ffcc00',
    'ticks': 40,
    'purpose': 'mark',
    'priority': 1,
  },
  _dialog('notice', buttons: const <String>['Yes']),
  _dialog('confirmation', buttons: const <String>['Yes', 'No']),
  _dialog(
    'multi_action',
    buttons: const <String>['Yes', 'No', 'Later'],
    canLeave: true,
  ),
  <String, Object?>{
    'type': 'surface',
    'surface': 'cover-line',
    'audience': <String, Object?>{
      'scope': 'viewer',
      'radius': 8,
      'when': 'true',
    },
  },
  <String, Object?>{'type': 'call', 'action': 'named'},
];

Json _dialog(
  String kind, {
  required List<String> buttons,
  bool canLeave = false,
}) => <String, Object?>{
  'type': 'dialog',
  'title': '&eAsk',
  'kind': kind,
  'body': <Object?>[
    <String, Object?>{'text': '&7Read this', 'width': 200},
  ],
  'inputs': <Object?>[
    <String, Object?>{
      'key': 'word',
      'type': 'text',
      'label': 'Word',
      'width': 200,
      'labelVisible': true,
      'initial': 'start',
      'maxLength': 32,
      'maxLines': 4,
      'height': 60,
    },
    <String, Object?>{
      'key': 'sure',
      'type': 'boolean',
      'label': 'Sure',
      'initial': true,
    },
    <String, Object?>{
      'key': 'size',
      'type': 'single_option',
      'label': 'Size',
      'width': 200,
      'options': <Object?>[
        <String, Object?>{'id': 'small', 'label': 'Small'},
        <String, Object?>{'id': 'large', 'label': 'Large'},
      ],
    },
    <String, Object?>{
      'key': 'amount',
      'type': 'number_range',
      'label': 'Amount',
      'width': 200,
      'start': 1,
      'end': 10,
      'step': 1,
      'initial': 4,
      'labelFormat': '%s: %s',
    },
  ],
  'buttons': <Object?>[
    for (final String each in buttons)
      <String, Object?>{
        'label': each,
        'tooltip': 'Hint',
        'width': 150,
        'actions': _runs(
          '$each {{ input.word }} {{ input.size }} {{ input.amount }}',
        ),
      },
  ],
  if (canLeave)
    'exitButton': <String, Object?>{
      'label': 'Leave',
      'tooltip': 'Hint',
      'width': 150,
      'actions': _runs('Left'),
    },
  'escape': true,
  'columns': 2,
  'timeoutTicks': 60,
  'unsupported': _runs('Too old'),
  'onTimeout': _runs('Late'),
};
