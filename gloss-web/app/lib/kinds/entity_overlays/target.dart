import '../../property/specs.dart';

/// The creature on the stage, for the kinds that show something at one.
const SampleChoice targetRow = SampleChoice(
  'target',
  Words('Target'),
  'zombie',
  <(String, Words)>[
    ('player', Words('Player')),
    ('zombie', Words('Zombie')),
    ('skeleton', Words('Skeleton')),
    ('creeper', Words('Creeper')),
    ('pig', Words('Pig')),
    ('cow', Words('Cow')),
    ('sheep', Words('Sheep')),
  ],
);

/// The name of the creature [type] in the choice of the sample.
String targetName(String type) => targetRow.options
    .firstWhere(
      ((String, Words) option) => option.$1 == type,
      orElse: () => targetRow.options.first,
    )
    .$2
    .text;
