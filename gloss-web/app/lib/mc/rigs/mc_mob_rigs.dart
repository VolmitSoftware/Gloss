/// Mobs with the numbers of the client: `HumanoidModel.createMesh`,
/// `SkeletonModel`, `CreeperModel`, `PigModel`, `CowModel`, `SheepModel` and
/// `SheepFurModel`.
library;

import 'package:block_stage/block_stage.dart';

import 'mc_rig.dart';

const McRigPart _head = McRigPart('head', Vector3.zero, <McBox>[
  McBox(Vector3(-4, -8, -4), Vector3(8, 8, 8), 0, 0),
]);
const McRigPart _body = McRigPart('body', Vector3.zero, <McBox>[
  McBox(Vector3(-4, 0, -2), Vector3(8, 12, 4), 16, 16),
]);

const McRig mcZombieRig = McRig(
  id: 'zombie',
  textureHeight: 64,
  heightBlocks: 1.95,
  eyeHeightBlocks: 1.74,
  parts: <McRigPart>[
    _head,
    _body,
    McRigPart('right_arm', Vector3(-5, 2, 0), <McBox>[
      McBox(Vector3(-3, -2, -2), Vector3(4, 12, 4), 40, 16),
    ]),
    McRigPart('left_arm', Vector3(5, 2, 0), <McBox>[
      McBox(Vector3(-1, -2, -2), Vector3(4, 12, 4), 40, 16, mirror: true),
    ]),
    McRigPart('right_leg', Vector3(-1.9, 12, 0), <McBox>[
      McBox(Vector3(-2, 0, -2), Vector3(4, 12, 4), 0, 16),
    ]),
    McRigPart('left_leg', Vector3(1.9, 12, 0), <McBox>[
      McBox(Vector3(-2, 0, -2), Vector3(4, 12, 4), 0, 16, mirror: true),
    ]),
  ],
);

const McRig mcSkeletonRig = McRig(
  id: 'skeleton',
  textureHeight: 32,
  heightBlocks: 1.99,
  eyeHeightBlocks: 1.74,
  parts: <McRigPart>[
    _head,
    _body,
    McRigPart('right_arm', Vector3(-5, 2, 0), <McBox>[
      McBox(Vector3(-1, -2, -1), Vector3(2, 12, 2), 40, 16),
    ]),
    McRigPart('left_arm', Vector3(5, 2, 0), <McBox>[
      McBox(Vector3(-1, -2, -1), Vector3(2, 12, 2), 40, 16, mirror: true),
    ]),
    McRigPart('right_leg', Vector3(-2, 12, 0), <McBox>[
      McBox(Vector3(-1, 0, -1), Vector3(2, 12, 2), 0, 16),
    ]),
    McRigPart('left_leg', Vector3(2, 12, 0), <McBox>[
      McBox(Vector3(-1, 0, -1), Vector3(2, 12, 2), 0, 16, mirror: true),
    ]),
  ],
);

/// Four legs at [x] to either side, the front ones at [front].
List<McRigPart> _legs(
  double length, {
  required double front,
  required double back,
  double x = 3,
  bool mirrorLeft = false,
  bool mirrorRight = false,
}) => <McRigPart>[
  for (final (String end, double z) in <(String, double)>[
    ('hind', back),
    ('front', front),
  ])
    for (final (String side, double at, bool mirror)
        in <(String, double, bool)>[
          ('right', -x, mirrorRight),
          ('left', x, mirrorLeft),
        ])
      McRigPart('${side}_${end}_leg', Vector3(at, 24 - length, z), <McBox>[
        McBox(
          const Vector3(-2, 0, -2),
          Vector3(4, length, 4),
          0,
          16,
          mirror: mirror,
        ),
      ]),
];

final McRig mcCreeperRig = McRig(
  id: 'creeper',
  textureHeight: 32,
  heightBlocks: 1.7,
  eyeHeightBlocks: 1.445,
  parts: <McRigPart>[
    const McRigPart('head', Vector3(0, 6, 0), <McBox>[
      McBox(Vector3(-4, -8, -4), Vector3(8, 8, 8), 0, 0),
    ]),
    const McRigPart('body', Vector3(0, 6, 0), <McBox>[
      McBox(Vector3(-4, 0, -2), Vector3(8, 12, 4), 16, 16),
    ]),
    ..._legs(6, front: -4, back: 4, x: 2),
  ],
);

/// The bodies of animals are boxes that stand up and lie down in place.
const Vector3 _lying = Vector3(90, 0, 0);

final McRig mcPigRig = McRig(
  id: 'pig',
  textureHeight: 64,
  heightBlocks: 0.9,
  widthBlocks: 0.9,
  eyeHeightBlocks: 0.765,
  shadow: 0.7,
  parts: <McRigPart>[
    const McRigPart('head', Vector3(0, 12, -6), <McBox>[
      McBox(Vector3(-4, -4, -8), Vector3(8, 8, 8), 0, 0),
      McBox(Vector3(-2, 0, -9), Vector3(4, 3, 1), 16, 16),
    ]),
    const McRigPart('body', Vector3(0, 11, 2), <McBox>[
      McBox(Vector3(-5, -10, -7), Vector3(10, 16, 8), 28, 8),
    ], lean: _lying),
    ..._legs(6, front: -5, back: 7, mirrorLeft: true),
  ],
);

final McRig mcCowRig = McRig(
  id: 'cow',
  textureHeight: 64,
  heightBlocks: 1.4,
  widthBlocks: 0.9,
  eyeHeightBlocks: 1.3,
  shadow: 0.7,
  parts: <McRigPart>[
    const McRigPart('head', Vector3(0, 4, -8), <McBox>[
      McBox(Vector3(-4, -4, -6), Vector3(8, 8, 6), 0, 0),
      McBox(Vector3(-3, 1, -7), Vector3(6, 3, 1), 1, 33),
      McBox(Vector3(-5, -5, -5), Vector3(1, 3, 1), 22, 0),
      McBox(Vector3(4, -5, -5), Vector3(1, 3, 1), 22, 0),
    ]),
    const McRigPart('body', Vector3(0, 5, 2), <McBox>[
      McBox(Vector3(-6, -10, -7), Vector3(12, 18, 10), 18, 4),
      McBox(Vector3(-2, 2, -8), Vector3(4, 6, 1), 52, 0),
    ], lean: _lying),
    ..._legs(12, front: -5, back: 7, x: 4, mirrorLeft: true),
  ],
);

final McRig mcSheepRig = McRig(
  id: 'sheep',
  textureHeight: 32,
  heightBlocks: 1.3,
  widthBlocks: 0.9,
  eyeHeightBlocks: 1.235,
  shadow: 0.7,
  parts: <McRigPart>[
    const McRigPart('head', Vector3(0, 6, -8), <McBox>[
      McBox(Vector3(-3, -4, -6), Vector3(6, 6, 8), 0, 0),
    ]),
    const McRigPart('body', Vector3(0, 5, 2), <McBox>[
      McBox(Vector3(-4, -10, -7), Vector3(8, 16, 6), 28, 8),
    ], lean: _lying),
    ..._legs(12, front: -5, back: 7, mirrorRight: true),
    const McRigPart('head', Vector3(0, 6, -8), <McBox>[
      McBox(Vector3(-3, -4, -4), Vector3(6, 6, 6), 0, 0, grow: 0.6),
    ], coat: true),
    const McRigPart(
      'body',
      Vector3(0, 5, 2),
      <McBox>[
        McBox(Vector3(-4, -10, -7), Vector3(8, 16, 6), 28, 8, grow: 1.75),
      ],
      lean: _lying,
      coat: true,
    ),
    for (final McRigPart leg in _legs(12, front: -5, back: 7))
      McRigPart(leg.name, leg.joint, const <McBox>[
        McBox(Vector3(-2, 0, -2), Vector3(4, 6, 4), 0, 16, grow: 0.5),
      ], coat: true),
  ],
);
