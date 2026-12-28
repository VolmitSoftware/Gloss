import '../../config/showcase_flavor.dart' show ShowcaseDrop;

/// What a condition about a dropped stack can read (`RealDropConditionPlan`).
Map<String, Object?> dropEvent(
  ShowcaseDrop drop, {
  required String world,
  bool isInWater = false,
  bool isThrown = true,
}) => <String, Object?>{
  'drop.material': drop.registryName,
  'drop.amount': drop.amount.toDouble(),
  'drop.maxStackSize': drop.maxStackSize.toDouble(),
  'drop.world': world,
  'drop.onGround': false,
  'drop.inWater': isInWater,
  'drop.inLava': false,
  'drop.playerDropped': isThrown,
  'drop.customNamed': false,
  'source.present': isThrown,
  if (isThrown) 'source.type': 'player',
  'subject.world': world,
  'world.name': world,
  'event.type': 'spawn',
  'event.playerDrop': isThrown,
};
