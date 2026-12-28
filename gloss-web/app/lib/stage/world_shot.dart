import 'package:arcane_ui/arcane_ui.dart' show VoidCallback;
import 'package:block_stage/block_stage.dart';

import '../l10n/hui_localizations.dart';
import 'playback.dart';
import 'slots.dart' show StageCursor;
import 'world_grip.dart';

export 'world_grip.dart' show WorldGrip;

/// A press on something in the world.
final class WorldPress {
  const WorldPress(
    this.at, {
    this.second = false,
    this.shift = false,
    this.row,
  });

  /// Where it was hit. As far away as the subject when nothing was.
  final Vector3 at;

  /// The right button, or a long press of a finger.
  final bool second;
  final bool shift;

  /// The row of a text.
  final int? row;
}

/// What stands in the world of a stage at one moment.
final class WorldShot {
  const WorldShot({
    this.things = const <StageThing>[],
    this.words = const <String, String>{},
    this.presses = const <String, void Function(WorldPress press)>{},
    this.onPress,
    this.meets,
    this.cursor,
    this.grips = const <String, WorldGrip>{},
    this.caption,
    this.nothing,
    this.remedy,
    this.moves = false,
    this.holds = false,
  }) : inFile = false;

  /// The document has another shape than its kind.
  WorldShot.unreadable()
    : things = const <StageThing>[],
      words = const <String, String>{},
      presses = const <String, void Function(WorldPress press)>{},
      onPress = null,
      meets = null,
      cursor = null,
      grips = const <String, WorldGrip>{},
      caption = null,
      nothing = huiText('This file cannot be read'),
      remedy = null,
      moves = false,
      holds = false,
      inFile = true;

  /// Handed over again unchanged, a thing costs nothing.
  final List<StageThing> things;

  /// What a screen reader says of a thing, by its key.
  final Map<String, String> words;

  /// What a press on a thing does, by its key. The ground has an empty one.
  final Map<String, void Function(WorldPress press)> presses;

  /// Hears of every other press, also of one on the sky. The keyboard only
  /// reaches things with an entry in [presses].
  final void Function(Ray3 ray, WorldPress press)? onPress;

  /// Whether [onPress] takes a press along this ray. One that it leaves makes
  /// the player walk there, as without [onPress]. Null takes them all.
  final bool Function(Ray3 ray)? meets;

  /// The shape of the pointer where neither [presses] nor [grips] have one,
  /// for a stage that follows the aim.
  final StageCursor? cursor;

  /// What is dragged, by the key of its thing. The camera turns with every
  /// other drag. Each value needs a field in Properties too.
  final Map<String, WorldGrip> grips;
  final String? caption;

  /// Why nothing is drawn, when the sample is the reason.
  final String? nothing;

  /// The one change of the sample that would draw it, when there is one.
  final ({String label, VoidCallback run})? remedy;

  /// Whether [nothing] is about the file instead.
  final bool inFile;

  /// Whether other things stand there a moment later. What moves by itself,
  /// as particles and scrambled letters do, does not count.
  final bool moves;

  /// Whether the player stays where he stands. He can still look around.
  final bool holds;

  /// Whether a clock is needed.
  bool get lives => moves || things.any(_drifts);

  static bool _drifts(StageThing thing) => switch (thing) {
    ParticleSource() => true,
    WorldText(:final List<List<TextRun>> rows) => rows.any(
      (List<TextRun> row) => row.any((TextRun run) => run.obfuscated),
    ),
    Figure(:final List<FigurePart> parts, :final Object? flames) =>
      flames != null ||
          parts.any((FigurePart part) => part.glint != Glint.none),
    _ => false,
  };

  bool framedLike(WorldShot other) =>
      caption == other.caption &&
      lives == other.lives &&
      nothing == other.nothing &&
      remedy?.label == other.remedy?.label;

  /// Several notes for the bar on one line.
  static String? line(Iterable<String?> notes) {
    final String line = notes.nonNulls.join(' · ');
    return line.isEmpty ? null : line;
  }

  static String get hidden =>
      huiText('The show condition is false for this sample.');
}

/// What happens once on a stage from its start to its end.
final class StageRun {
  const StageRun(
    this.length, {
    this.best,
    this.of,
    this.rolls = false,
    this.loops = false,
    this.marks = const <PlayMark>[],
  });

  /// In ticks.
  final double length;

  /// The moment that is shown while it stands: the last one for null.
  final double? best;

  /// What happens in it. Something else starts the run again.
  final Object? of;

  /// Whether something in it is random.
  final bool rolls;
  final bool loops;
  final List<PlayMark> marks;

  @override
  bool operator ==(Object other) =>
      other is StageRun &&
      other.length == length &&
      other.best == best &&
      other.of == of &&
      other.rolls == rolls &&
      other.loops == loops &&
      other.marks.length == marks.length &&
      other.marks.indexed.every(((int, PlayMark) it) {
        final PlayMark mine = marks[it.$1];
        return it.$2.tick == mine.tick &&
            it.$2.words == mine.words &&
            it.$2.tone == mine.tone;
      });

  @override
  int get hashCode => Object.hash(length, best, of, rolls, loops, marks.length);
}
