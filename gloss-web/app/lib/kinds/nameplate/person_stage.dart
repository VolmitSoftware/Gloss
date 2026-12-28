import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart';
import 'package:block_stage/block_stage.dart' hide StageFrame;

import '../../l10n/hui_localizations.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../stage/sample.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_controller.dart';
import '../../stage/world_creature.dart';
import '../../stage/world_handles.dart';
import '../../stage/world_life.dart';
import '../../stage/world_meadow.dart';
import '../../stage/world_shot.dart';
import '../../stage/world_stage.dart';
import 'shown_name.dart';

/// The player under a name at one moment.
final class PersonNow {
  const PersonNow(
    this.situation,
    this.life, {
    required this.sneaks,
    this.feet = MeadowPlace.spawn,
    this.who,
    this.key,
  });

  final StageSituation situation;
  final CreatureState life;
  final bool sneaks;
  final Vector3 feet;

  /// Somebody else than the person of the sample, who looks on then.
  final Sample? who;

  /// What the things over the head are called, for more than one player in the
  /// same world.
  final String? key;

  Sample get person => who ?? situation.viewer;

  /// Whether what is over the head takes presses and has handles: on its own
  /// stage while nobody plays.
  bool get isEdited => key == null && !situation.asPlayer;

  /// Where the name hangs from.
  Vector3 get head => feet + Vector3(0, sneaks ? 1.5 : 1.8, 0);
}

/// What stands over the head of a player, or why nothing does.
final class OverHead {
  const OverHead({
    this.things = const <StageThing>[],
    this.top = 0,
    this.width = 0,
    this.words = '',
    this.caption,
    this.refusal,
    this.isInvisible = false,
    this.moves = false,
    this.handles,
    this.rowAt,
  });

  /// The key of the text that [rowAt] is for.
  static const String text = 'over';

  final WorldHandles? handles;

  /// Where in the document the row of the text comes from, and all of it for
  /// null.
  final JsonPath Function(int? row)? rowAt;

  final List<StageThing> things;

  /// How far it reaches over the head, and how wide it is, in blocks.
  final double top, width;
  final String words;
  final String? caption;
  final NameRefusal? refusal;

  /// Whether the player himself is not drawn.
  final bool isInvisible;
  final bool moves;
}

/// The sample player with something over the head. A press makes him sneak for
/// a while, the second button hits him.
class PersonStage extends StatefulWidget {
  const PersonStage({
    required this.part,
    required this.label,
    required this.asks,
    required this.draw,
    super.key,
  });

  final PropertyContext part;
  final String label;

  /// The permission that the document asks a player for.
  final String asks;

  /// Null for a file that cannot be read.
  final OverHead? Function(PersonNow now) draw;

  @override
  State<PersonStage> createState() => _PersonStageState();
}

class _PersonStageState extends State<PersonStage> {
  final CreatureLife _life = CreatureLife();

  static const String _figure = 'player';

  PropertyContext get _part => widget.part;
  Sample get _sample => _part.session.sample;

  @override
  Widget build(BuildContext context) {
    PageWindow.of(context).afterBuild(() {
      if (mounted) _sample.begin(widget.asks);
    });
    return WorldStage(
      part: _part,
      label: widget.label,
      followsEye: true,
      hasPlayer: true,
      home: _home,
      draw: _draw,
    );
  }

  PersonNow _now(StageSituation now) => PersonNow(
    now,
    _life.at(_sample.health, now.ms, plays: now.plays),
    sneaks: _sample.sneaks || _life.sneaks(now.ms),
  );

  void _press(WorldPress press) {
    if (press.second) {
      setState(() => _life.hit(_sample.health, _part.session.playback.ms));
    } else if (_part.session.playback.playing) {
      setState(() => _life.sneak(_part.session.playback.ms));
    } else {
      _sample.sneaks = !_sample.sneaks;
    }
  }

  /// Near enough to read: from the hips to what stands over the head.
  WorldHome _home(StageSituation now) {
    final OverHead? over = widget.draw(
      PersonNow(now, CreatureLife().at(_sample.health, now.ms), sneaks: false),
    );
    final double half = math.max(.6, (over?.width ?? 0) / 2);
    return WorldHome(
      Bounds3(
        MeadowPlace.spawn + Vector3(-half, .9, -.3),
        MeadowPlace.spawn +
            Vector3(half, 1.8 + math.max(.4, over?.top ?? 0), .3),
      ),
    );
  }

  WorldShot _draw(StageSituation now) {
    final PersonNow person = _now(now);
    final OverHead? over = widget.draw(person);
    if (over == null) return WorldShot.unreadable();
    final NameRefusal? refusal = over.refusal;
    final String? permission = refusal?.permission;
    // A pose hides it for a moment, everything else for good.
    final bool blocks =
        refusal != null && (!refusal.isPose || over.isInvisible);
    final bool isThere = refusal == null && person.life.dying == null;
    final JsonPath Function(int? row)? rowAt = isThere && person.isEdited
        ? over.rowAt
        : null;
    return WorldShot(
      things: <StageThing>[
        if (!over.isInvisible)
          creatureFigure(
            _figure,
            'player',
            now,
            feet: MeadowPlace.spawn,
            sneaks: person.sneaks,
            hurt: person.life.isHurt,
            dying: person.life.dying,
          ),
        if (isThere) ...<StageThing>[...over.things, ...?over.handles?.things],
      ],
      grips: isThere
          ? over.handles?.grips ?? const <String, WorldGrip>{}
          : const <String, WorldGrip>{},
      words: <String, String>{
        if (!over.isInvisible) _figure: _sample.name,
        if (isThere) OverHead.text: over.words,
      },
      presses: <String, void Function(WorldPress press)>{
        _figure: _press,
        if (rowAt != null)
          OverHead.text: (WorldPress press) => now.openRow(rowAt(press.row)),
      },
      caption: WorldShot.line(<String?>[
        over.caption,
        if (!blocks) refusal?.text,
      ]),
      nothing: blocks ? refusal.text : null,
      remedy: permission == null
          ? null
          : (
              label: huiText('Add permission'),
              run: () => refusal!.give(_part.session),
            ),
      moves:
          over.moves || person.life.moves || _life.sneaks(now.ms) && now.plays,
    );
  }
}
