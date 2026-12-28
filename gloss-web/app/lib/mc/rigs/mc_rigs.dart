/// Rigs by id and by the plugin's spelling of entity types.
library;

import 'mc_container_rigs.dart';
import 'mc_mob_rigs.dart';
import 'mc_player_rig.dart';
import 'mc_rig.dart';

const List<String> mcRiggedEntityTypes = <String>[
  'player',
  'zombie',
  'skeleton',
  'creeper',
  'pig',
  'cow',
  'sheep',
];

const List<String> mcMinecartTypes = <String>[
  'minecart',
  'chest_minecart',
  'hopper_minecart',
  'furnace_minecart',
];

McRig? mcRigById(String id, {required bool slim}) => switch (id) {
  mcRigPlayer => mcPlayerRig(slim: slim),
  mcRigPlayerHead => mcHeadRig,
  'cape' => mcCapeRig,
  'zombie' => mcZombieRig,
  'skeleton' => mcSkeletonRig,
  'creeper' => mcCreeperRig,
  'pig' => mcPigRig,
  'cow' => mcCowRig,
  'sheep' => mcSheepRig,
  _ when mcMinecartTypes.contains(id) => mcMinecartRig,
  _ => null,
};

/// `ZOMBIE`, `minecraft:zombie` and `zombie` are the same; null when nobody
/// has drawn the type yet.
String? mcRigForEntityType(String entityType) {
  final String id = entityType.trim().toLowerCase().replaceFirst(
    'minecraft:',
    '',
  );
  return mcRiggedEntityTypes.contains(id) || mcMinecartTypes.contains(id)
      ? id
      : null;
}
