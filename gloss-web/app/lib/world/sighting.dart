import 'package:block_stage/block_stage.dart' show Vector3;

import '../l10n/hui_localizations.dart';
import '../logic/number_value.dart';
import '../property/json_path.dart';
import '../state/document_reading.dart';
import 'sample_change.dart';

enum SightState {
  /// To be seen now, or as soon as somebody looks there.
  shown,

  /// Comes by something that has not happened.
  waits,

  /// Kept away by a rule.
  hidden,
}

/// What a press does that is not a change of a value.
enum WorldAct { open, join, say, hit, write, tab, run }

/// The one press that brings a document into the picture.
sealed class SightRemedy {
  const SightRemedy();

  String get label;
}

final class SampleRemedy extends SightRemedy {
  const SampleRemedy(this.change);

  final SampleChange change;

  @override
  String get label => change.words;
}

/// A value that the file itself keeps away.
final class DocumentRemedy extends SightRemedy {
  const DocumentRemedy(this.path);

  final JsonPath path;

  @override
  String get label => huiText('Show');
}

final class TravelRemedy extends SightRemedy {
  const TravelRemedy();

  @override
  String get label => huiText('Go there');
}

final class ActRemedy extends SightRemedy {
  const ActRemedy(this.act);

  final WorldAct act;

  @override
  String get label => switch (act) {
    WorldAct.open || WorldAct.tab => huiTextKey('action.open', 'Open'),
    WorldAct.join => huiText('Join'),
    WorldAct.say => huiText('Say something'),
    WorldAct.hit => huiText('Hit'),
    WorldAct.write => huiText('Write here'),
    WorldAct.run => huiText('Run'),
  };
}

/// What became of one document in the world.
final class Sighting {
  const Sighting(
    this.reading,
    this.state,
    this.reason, {
    this.remedy,
    this.place,
  });

  Sighting.shown(this.reading, {this.place, this.remedy, String? reason})
    : state = SightState.shown,
      reason = reason ?? huiText('Shown');

  final DocumentReading reading;
  final SightState state;

  /// Why it is so, in a few words.
  final String reason;
  final SightRemedy? remedy;

  /// Where it stands in the meadow. Null for what is on the screen.
  final Vector3? place;

  static String away(double blocks) => huiText(
    '{blocks} blocks away',
    <String, Object?>{'blocks': formatNumber(blocks.roundToDouble())},
  );
}
