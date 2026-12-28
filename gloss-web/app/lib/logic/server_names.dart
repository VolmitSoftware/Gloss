/// The names that a text and a condition can read on the server, each with a
/// value of its type. The checks run a text against them, so that a name which
/// only the sample does not know is no fault. `GlossConditionScope` answers
/// the same ones.
library;

import 'gloss_text.dart';

/// A person who stands on the ground in the daytime.
const Map<String, Object> serverPerson = <String, Object>{
  'name': 'Builder',
  'displayName': 'Builder',
  'username': 'Builder',
  'uuid': '00000000-0000-0000-0000-000000000000',
  'type': 'player',
  'world': 'world',
  'dead': false,
  'onGround': true,
  'inWater': false,
  'fireTicks': 0.0,
  'freezeTicks': 0.0,
  'ticksLived': 1200.0,
  'x': 0.0,
  'y': 64.0,
  'z': 0.0,
  'blockX': 0.0,
  'blockY': 64.0,
  'blockZ': 0.0,
  'yaw': 0.0,
  'pitch': 0.0,
  'health': 18.0,
  'maxHealth': 20.0,
  'healthPercent': 90.0,
  'absorption': 0.0,
  'ai': true,
  'gliding': false,
  'swimming': false,
  'invisible': false,
  'op': false,
  'online': true,
  'food': 20.0,
  'saturation': 5.0,
  'level': 27.0,
  'experience': .5,
  'totalExperience': 1200.0,
  'ping': 42.0,
  'clientViewDistance': 12.0,
  'gameMode': 'survival',
  'group': 'default',
  'locale': 'en_us',
  'bedrock': false,
  'sneaking': false,
  'sprinting': false,
  'flying': false,
  'allowFlight': false,
};

const Map<String, Object> serverWorld = <String, Object>{
  'name': 'world',
  'environment': 'normal',
  'uuid': '00000000-0000-0000-0000-000000000000',
  'difficulty': 'normal',
  'time': 6000.0,
  'fullTime': 6000.0,
  'storm': false,
  'thundering': false,
  'pvp': true,
  'players': 12.0,
};

/// What the names document writes for the values above.
const Map<String, Object> _personNames = <String, Object>{
  'typeName': 'Player',
  'worldName': 'World',
  'dimensionName': 'Overworld',
  'gameModeName': 'Survival',
  'groupName': 'Default',
};

const Map<String, Object> _worldNames = <String, Object>{
  'displayName': 'World',
  'environmentName': 'Overworld',
  'dimensionName': 'Overworld',
};

const Map<String, Object> _clock = <String, Object>{
  'epochMs': 0.0,
  'hour': 12.0,
  'minute': 30.0,
  'second': 0.0,
  'dayOfWeek': 1.0,
  'dayOfMonth': 1.0,
  'month': 1.0,
};

/// Everybody a text can be about.
const List<String> _roles = <String>['viewer', 'player', 'subject', 'source'];

final GlossTextExpressionSamples glossServerNames = GlossTextExpressionSamples(
  values: <String, Object>{
    for (final String role in _roles) ...<String, Object>{
      ..._under(role, serverPerson),
      ..._under(role, _personNames),
    },
    ..._under('world', serverWorld),
    ..._under('world', _worldNames),
    ..._under('time', _clock),
  },
);

Map<String, Object> _under(String owner, Map<String, Object> values) =>
    <String, Object>{
      for (final MapEntry<String, Object> value in values.entries)
        '$owner.${value.key}': value.value,
    };
