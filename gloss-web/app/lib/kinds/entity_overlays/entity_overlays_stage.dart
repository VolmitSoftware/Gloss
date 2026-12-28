import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart';
import 'package:block_stage/block_stage.dart' hide StageFrame;

import '../../l10n/hui_localizations.dart';
import '../../logic/entity_overlay_preview.dart';
import '../../logic/gloss_text.dart';
import '../../model/gloss_entity_overlays.dart';
import '../../model/gloss_presentation_variant.dart';
import '../../property/property_context.dart';
import '../../stage/sample.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_controller.dart';
import '../../stage/world_creature.dart';
import '../../stage/world_life.dart';
import '../../stage/world_meadow.dart';
import '../../stage/world_shot.dart';
import '../../stage/world_stage.dart';
import '../../state/editor_store.dart' show StoreOpenDocument;
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../scoreboard/game_text.dart';
import 'entity_overlays_spec.dart';
import 'overlay_sample.dart';
import 'overlay_things.dart';
import 'target.dart';

/// A creature with the overlay over its head. A press hits it, until it falls
/// over and another one comes.
class EntityOverlaysStage extends StatefulWidget {
  const EntityOverlaysStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<EntityOverlaysStage> createState() => _EntityOverlaysStageState();
}

class _EntityOverlaysStageState extends State<EntityOverlaysStage> {
  final CreatureLife _life = CreatureLife();

  static const WorkspaceDocKind _kind = WorkspaceDocKind.entityOverlays;
  static const String _target = 'target';
  static const int _longAgo = 1 << 30;

  PropertyContext get _part => widget.context;
  Sample get _sample => _part.session.sample;

  /// Of the creature when it came.
  double get _whole => math.min(
    _sample.extra<double>(_kind, EntityOverlaysSpec.health),
    _sample.extra<double>(_kind, EntityOverlaysSpec.maxHealth),
  );

  void _hit(WorldPress press) =>
      setState(() => _life.hit(_whole, _part.session.playback.ms));

  @override
  Widget build(BuildContext context) => WorldStage(
    part: _part,
    label: huiText('Entity overlay sample in game'),
    followsEye: true,
    home: _home,
    draw: _draw,
  );

  GlossEntityOverlaysDoc? get _doc => _part.workspace.store.entityOverlaysDoc;

  WorldHome _home(StageSituation now) {
    final GlossEntityOverlaysDoc? doc = _doc;
    return doc == null
        ? WorldHome.empty
        : WorldHome(
            _pictureOf(doc, now, overlaySample(_sample, health: _whole)).bounds,
          );
  }

  OverlayPicture _pictureOf(
    GlossEntityOverlaysDoc doc,
    StageSituation now,
    EntityOverlaySample target,
  ) => OverlayPicture.of(
    doc,
    now,
    target,
    feet: MeadowPlace.spawn,
    open: DrawnLook.openIn(_part),
    isEdited: !now.asPlayer,
  );

  WorldShot _draw(StageSituation now) {
    final GlossEntityOverlaysDoc? written = _doc;
    if (written == null) return WorldShot.unreadable();
    final CreatureState life = _life.at(_whole, now.ms, plays: now.plays);
    final EntityOverlaySample target = overlaySample(
      _sample,
      health: life.health,
      damage: life.damage,
      sinceHitMs: life.sinceHit.isFinite
          ? (life.sinceHit * 50).round()
          : _longAgo,
    );
    final OverlayPicture picture = _pictureOf(written, now, target);
    final bool dies = life.dying != null;
    return WorldShot(
      things: <StageThing>[
        creatureFigure(
          _target,
          _sample.extra<String>(_kind, targetRow),
          now,
          feet: MeadowPlace.spawn,
          hurt: life.isHurt,
          dying: life.dying,
        ),
        ...picture.things,
        ...picture.handles.things,
      ],
      grips: picture.handles.grips,
      words: <String, String>{
        _target: targetName(_sample.extra<String>(_kind, targetRow)),
        if (picture.preview.visible)
          picture.key: picture.preview.lines.join(' '),
      },
      presses: <String, void Function(WorldPress press)>{
        _target: _hit,
        if (picture.isEdited && picture.preview.visible)
          picture.key: (WorldPress press) =>
              now.openRow(picture.rowAt(press.row)),
      },
      caption: WorldShot.line(<String?>[
        DrawnLook(
          picture.look?.id ?? '',
          open: DrawnLook.openIn(_part) != null,
        ).caption(any: written.variants.isNotEmpty),
        // The reason why a dead one has none is seen.
        if (!dies) picture.preview.hiddenReason,
      ]),
      moves:
          life.moves ||
          life.sinceHit * 50 < picture.doc.hitHighlightMs.clamp(0, 10000) ||
          _moves(written, picture.doc),
    );
  }

  /// Whether the overlay looks different a moment later without a hit.
  static bool _moves(
    GlossEntityOverlaysDoc written,
    GlossEntityOverlaysDoc doc,
  ) {
    bool timed(Object? condition) => '$condition'.contains('time.');
    return timed(doc.show) ||
        written.variants.any(
          (GlossPresentationVariant look) => timed(look.when),
        ) ||
        doc.lines.any(
          (GlossEntityOverlayLine line) =>
              glossTextRequiresFastRefresh(line.text) || timed(line.show),
        );
  }
}
