/// Containers that the client builds from boxes, with its numbers:
/// `ChestModel`, `ShulkerModel`, `DecoratedPotRenderer` and `MinecartModel`.
library;

import 'package:block_stage/block_stage.dart';

import 'mc_rig.dart';

const McRig _chest = McRig(
  id: 'chest',
  textureHeight: 64,
  heightBlocks: .875,
  widthBlocks: .875,
  eyeHeightBlocks: .5,
  shadow: 0,
  upright: true,
  parts: <McRigPart>[
    McRigPart('bottom', Vector3.zero, <McBox>[
      McBox(Vector3(1, 0, 1), Vector3(14, 10, 14), 0, 19),
    ]),
    McRigPart('lid', Vector3(0, 9, 1), <McBox>[
      McBox(Vector3(1, 0, 0), Vector3(14, 5, 14), 0, 0),
    ]),
    McRigPart('lock', Vector3(0, 9, 1), <McBox>[
      McBox(Vector3(7, -2, 14), Vector3(2, 4, 1), 0, 0),
    ]),
  ],
);

const McRig _shulkerBox = McRig(
  id: 'shulker_box',
  textureHeight: 64,
  heightBlocks: 1,
  widthBlocks: 1,
  eyeHeightBlocks: .5,
  shadow: 0,
  scale: .9995,
  parts: <McRigPart>[
    McRigPart('base', Vector3(0, 24, 0), <McBox>[
      McBox(Vector3(-8, -8, -8), Vector3(16, 8, 16), 0, 28),
    ]),
    McRigPart('lid', Vector3(0, 24, 0), <McBox>[
      McBox(Vector3(-8, -16, -8), Vector3(16, 12, 16), 0, 0),
    ]),
  ],
);

const McBox _potPlane = McBox(Vector3.zero, Vector3(14, 0, 14), -14, 13);

const McRig _pot = McRig(
  id: 'decorated_pot',
  textureWidth: 32,
  textureHeight: 32,
  heightBlocks: 1,
  widthBlocks: .875,
  eyeHeightBlocks: .5,
  shadow: 0,
  upright: true,
  parts: <McRigPart>[
    McRigPart('neck', Vector3(0, 37, 16), <McBox>[
      McBox(Vector3(4, 17, 4), Vector3(8, 3, 8), 0, 0, grow: -.1),
      McBox(Vector3(5, 20, 5), Vector3(6, 1, 6), 0, 5, grow: .2),
    ], lean: Vector3(180, 0, 0)),
    McRigPart('top', Vector3(1, 16, 1), <McBox>[_potPlane]),
    McRigPart('bottom', Vector3(1, 0, 1), <McBox>[_potPlane]),
  ],
);

const McBox _potSide = McBox(Vector3.zero, Vector3(14, 16, 0), 1, 0);

const McRig _potSides = McRig(
  id: 'decorated_pot_sides',
  textureWidth: 16,
  textureHeight: 16,
  heightBlocks: 1,
  widthBlocks: .875,
  eyeHeightBlocks: .5,
  shadow: 0,
  upright: true,
  parts: <McRigPart>[
    McRigPart('back', Vector3(15, 16, 1), <McBox>[
      _potSide,
    ], lean: Vector3(0, 0, 180)),
    McRigPart('left', Vector3(1, 16, 1), <McBox>[
      _potSide,
    ], lean: Vector3(0, -90, 180)),
    McRigPart('right', Vector3(15, 16, 15), <McBox>[
      _potSide,
    ], lean: Vector3(0, 90, 180)),
    McRigPart('front', Vector3(1, 16, 15), <McBox>[
      _potSide,
    ], lean: Vector3(180, 0, 0)),
  ],
);

const McBox _cartSide = McBox(Vector3(-8, -9, -1), Vector3(16, 8, 2), 0, 0);

/// Its place is 6 pixels over the rails, and 0.7 blocks of it are hit.
const McRig mcMinecartRig = McRig(
  id: 'minecart',
  textureHeight: 32,
  heightBlocks: .7,
  widthBlocks: .98,
  eyeHeightBlocks: .5,
  shadow: .7,
  turn: 270,
  parts: <McRigPart>[
    McRigPart('bottom', Vector3(0, 22, 0), <McBox>[
      McBox(Vector3(-10, -8, -1), Vector3(20, 16, 2), 0, 10),
    ], lean: Vector3(90, 0, 0)),
    McRigPart('front', Vector3(-9, 22, 0), <McBox>[
      _cartSide,
    ], lean: Vector3(0, 270, 0)),
    McRigPart('back', Vector3(9, 22, 0), <McBox>[
      _cartSide,
    ], lean: Vector3(0, 90, 0)),
    McRigPart('left', Vector3(0, 22, -7), <McBox>[
      _cartSide,
    ], lean: Vector3(0, 180, 0)),
    McRigPart('right', Vector3(0, 22, 7), <McBox>[_cartSide]),
  ],
);

/// What a container is built from.
final class McContainer {
  const McContainer(this.pieces, {this.carries, this.offset = 6});

  /// Rigs with the sheet that each of them wears.
  final List<(McRig, String)> pieces;

  /// The block in a minecart.
  final String? carries;

  /// How high it stands in there, in pixels: `getDefaultDisplayOffset`.
  final int offset;
}

const List<(McRig, String)> _cart = <(McRig, String)>[
  (mcMinecartRig, 'minecart/minecart'),
];

const Map<String, String> _chests = <String, String>{
  'chest': 'normal',
  'trapped_chest': 'trapped',
  'ender_chest': 'ender',
  'copper_chest': 'copper',
  'exposed_copper_chest': 'copper_exposed',
  'weathered_copper_chest': 'copper_weathered',
  'oxidized_copper_chest': 'copper_oxidized',
};

const List<String> _dyes = <String>[
  'white',
  'orange',
  'magenta',
  'light_blue',
  'yellow',
  'lime',
  'pink',
  'gray',
  'light_gray',
  'cyan',
  'purple',
  'blue',
  'brown',
  'green',
  'red',
  'black',
];

/// By the id of the block or of the entity.
final Map<String, McContainer> _containers = <String, McContainer>{
  for (final MapEntry<String, String> chest in _chests.entries)
    chest.key: McContainer(<(McRig, String)>[(_chest, 'chest/${chest.value}')]),
  'shulker_box': const McContainer(<(McRig, String)>[
    (_shulkerBox, 'shulker/shulker'),
  ]),
  for (final String dye in _dyes)
    '${dye}_shulker_box': McContainer(<(McRig, String)>[
      (_shulkerBox, 'shulker/shulker_$dye'),
    ]),
  'decorated_pot': const McContainer(<(McRig, String)>[
    (_pot, 'decorated_pot/decorated_pot_base'),
    (_potSides, 'decorated_pot/decorated_pot_side'),
  ]),
  'minecart': const McContainer(_cart),
  'chest_minecart': const McContainer(_cart, carries: 'chest', offset: 8),
  'hopper_minecart': const McContainer(_cart, carries: 'hopper', offset: 1),
  'furnace_minecart': const McContainer(_cart, carries: 'furnace'),
};

McContainer? mcContainerOf(String id) =>
    _containers[id.replaceFirst('waxed_', '')];

/// The sheets of all of them, as [mcContainerSheet] takes them.
final Set<String> mcContainerSheets = <String>{
  for (final McContainer container in _containers.values)
    for (final (McRig _, String sheet) in container.pieces) sheet,
};

/// The file of a sheet, in the client's `textures` and in the pack.
String mcContainerSheet(String sheet) => 'entity/$sheet.png';

/// The first container that wears the file [path].
String? mcContainerWith(String path) => _containers.entries
    .where(
      (MapEntry<String, McContainer> it) => it.value.pieces.any(
        ((McRig, String) piece) => path.endsWith(mcContainerSheet(piece.$2)),
      ),
    )
    .firstOrNull
    ?.key;

/// A lid that is up by [open], which grows by a tenth in each tick. The one of
/// a chest gets slower (`ChestRenderer`), the one of a shulker box turns.
McRigPose mcLidPose(McRig rig, double open) {
  if (open <= 0) return McRigPose.rest;
  if (identical(rig, _shulkerBox)) {
    return McRigPose(
      turns: <String, Vector3>{'lid': Vector3(0, 270 * open, 0)},
      shifts: <String, Vector3>{'lid': Vector3(0, -8 * open, 0)},
    );
  }
  final double left = 1 - open;
  final Vector3 turn = Vector3(-90 * (1 - left * left * left), 0, 0);
  return McRigPose(turns: <String, Vector3>{'lid': turn, 'lock': turn});
}
