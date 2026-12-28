/// The player with both widths of arm, a head alone, and the cape. Numbers of
/// the client's `PlayerModel` and `PlayerCapeModel`.
library;

import 'package:block_stage/block_stage.dart';

import 'mc_rig.dart';

const String mcRigPlayer = 'player';
const String mcRigPlayerHead = 'player_head';

McRigPart _limb(
  String name,
  Vector3 joint,
  Vector3 from,
  double width,
  (int, int) skin,
  (int, int) cloth,
) => McRigPart(name, joint, <McBox>[
  McBox(from, Vector3(width, 12, 4), skin.$1, skin.$2),
  McBox(from, Vector3(width, 12, 4), cloth.$1, cloth.$2, grow: 0.25),
]);

const McRigPart _head = McRigPart('head', Vector3.zero, <McBox>[
  McBox(Vector3(-4, -8, -4), Vector3(8, 8, 8), 0, 0),
  McBox(Vector3(-4, -8, -4), Vector3(8, 8, 8), 32, 0, grow: 0.5),
]);

/// The file of a skin that the client has, such as `slim/alex`, in the
/// client's `textures` and in the pack.
String mcSkinSheet(String skin) => '$mcSkins$skin.png';
const String mcSkins = 'entity/player/';

bool mcSkinIsSlim(String skin) => skin.startsWith('slim/');

McRig mcPlayerRig({required bool slim}) {
  final double arm = slim ? 3 : 4;
  return McRig(
    id: mcRigPlayer,
    textureHeight: 64,
    scale: 0.9375,
    heightBlocks: 1.8,
    eyeHeightBlocks: 1.62,
    parts: <McRigPart>[
      _head,
      _limb(
        'body',
        Vector3.zero,
        const Vector3(-4, 0, -2),
        8,
        (16, 16),
        (16, 32),
      ),
      _limb(
        'right_arm',
        const Vector3(-5, 2, 0),
        Vector3(slim ? -2 : -3, -2, -2),
        arm,
        (40, 16),
        (40, 32),
      ),
      _limb(
        'left_arm',
        const Vector3(5, 2, 0),
        const Vector3(-1, -2, -2),
        arm,
        (32, 48),
        (48, 48),
      ),
      _limb(
        'right_leg',
        const Vector3(-1.9, 12, 0),
        const Vector3(-2, 0, -2),
        4,
        (0, 16),
        (0, 32),
      ),
      _limb(
        'left_leg',
        const Vector3(1.9, 12, 0),
        const Vector3(-2, 0, -2),
        4,
        (16, 48),
        (0, 48),
      ),
    ],
  );
}

/// The head of a player as an icon, its chin on the ground.
const McRig mcHeadRig = McRig(
  id: mcRigPlayerHead,
  textureHeight: 64,
  scale: 0.9375,
  heightBlocks: 0.5,
  eyeHeightBlocks: 0.25,
  shadow: 0,
  parts: <McRigPart>[
    McRigPart('head', Vector3(0, 24, 0), <McBox>[
      McBox(Vector3(-4, -8, -4), Vector3(8, 8, 8), 0, 0),
      McBox(Vector3(-4, -8, -4), Vector3(8, 8, 8), 32, 0, grow: 0.5),
    ]),
  ],
);

/// Hangs down the back and stands off by 6 degrees.
const McRig mcCapeRig = McRig(
  id: 'cape',
  textureHeight: 32,
  scale: 0.9375,
  heightBlocks: 1.8,
  eyeHeightBlocks: 1.62,
  shadow: 0,
  parts: <McRigPart>[
    McRigPart('cape', Vector3(0, 0, 2), <McBox>[
      McBox(Vector3(-5, 0, -1), Vector3(10, 16, 1), 0, 0),
    ], lean: Vector3(-6, 180, 0)),
  ],
);
