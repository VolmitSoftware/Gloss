import '../../logic/scoreboard_selection.dart';
import '../../stage/sample.dart';

/// What a condition about an event sees, when the sample player looks on.
/// [values] are the ones of the event. [permission] is one that everybody has
/// unless a server takes it away.
GlossConditionContext eventContext(
  Sample sample,
  Map<String, Object?> values, {
  String? permission,
  Map<String, double> metrics = const <String, double>{},
}) => GlossConditionContext(
  variables: <String, Object?>{
    ...values,
    for (final MapEntry<String, Object> value in sample.variables.entries)
      if (value.key.startsWith('viewer.')) ...<String, Object?>{
        value.key: value.value,
        'player.${value.key.substring('viewer.'.length)}': value.value,
      },
    'world.name': sample.world,
    'world.time': sample.time.toDouble(),
  },
  permissions: <String>{...sample.permissions, ?permission},
  groups: sample.groups,
  metrics: metrics,
);
