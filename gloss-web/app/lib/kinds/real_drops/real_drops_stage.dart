import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';
import 'package:block_stage/block_stage.dart' hide StageFrame, TextRun;

import '../../config/showcase_flavor.dart';
import '../../l10n/hui_localizations.dart';
import '../../logic/drops/drop_event.dart';
import '../../logic/number_value.dart';
import '../../logic/real_drop_selection.dart';
import '../../logic/real_drop_stage.dart';
import '../../logic/scoreboard_selection.dart';
import '../../model/gloss_names.dart';
import '../../model/gloss_real_drop_animation.dart';
import '../../model/gloss_real_drops.dart';
import '../../model/json_codec.dart' show HuiFormatException;
import '../../property/json_path.dart';
import '../../property/part_tree.dart';
import '../../property/property_context.dart';
import '../../session/document_view.dart';
import '../../services/catalogs.dart';
import '../../stage/playback.dart';
import '../../stage/sample.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_controller.dart';
import '../../stage/world_creature.dart';
import '../../stage/world_handles.dart';
import '../../stage/world_meadow.dart';
import '../../stage/world_shot.dart';
import '../../stage/world_stage.dart';
import '../../state/editor_store.dart' show StoreOpenDocument;
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../damage_indicators/viewer_context.dart';
import '../scoreboard/game_text.dart';
import 'drop_handles.dart';
import 'drop_things.dart';
import 'real_drops_spec.dart';
import 'sample_drop.dart';

/// Somebody throws a stack, which flies, lands and rests. A press on him or on
/// it throws the next one.
class RealDropsStage extends StatefulWidget {
  const RealDropsStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<RealDropsStage> createState() => _RealDropsStageState();
}

class _RealDropsStageState extends State<RealDropsStage> {
  /// How many throws came before this one.
  int _thrown = 0;

  DropStageTimeline? _timeline;
  Object? _timelineOf;

  static const WorkspaceDocKind _kind = WorkspaceDocKind.realDrops;
  static const String _thrower = 'player', _ground = '';

  /// From the shore the stack falls a block deeper, onto the floor of the pool.
  static const double _deep = 1;

  PropertyContext get _part => widget.context;

  /// A clip about water is only seen there.
  bool get _wet =>
      _part.session.sample.extra<bool>(_kind, RealDropsSpec.water) ||
      _openClips.any(
        (GlossRealDropAnimationClip clip) => _ofWater.contains(clip.trigger),
      );

  static const Set<GlossRealDropAnimationTrigger> _ofWater =
      <GlossRealDropAnimationTrigger>{
        GlossRealDropAnimationTrigger.submerged,
        GlossRealDropAnimationTrigger.floating,
        GlossRealDropAnimationTrigger.enterFluid,
        GlossRealDropAnimationTrigger.exitFluid,
      };

  /// The clips of the profile that is open.
  List<GlossRealDropAnimationClip> get _openClips {
    final OpenPart? profile = _part.part.group == 'profiles'
        ? _part.session.parts?.find(_part.part)
        : null;
    if (profile == null) return const <GlossRealDropAnimationClip>[];
    try {
      return GlossRealDropAnimationProfile.fromJson(
        profile.context.value(JsonPath.document),
        '',
      ).clips;
    } on HuiFormatException {
      return const <GlossRealDropAnimationClip>[];
    }
  }

  /// The keyframes of the open clips, from the moment that starts them.
  List<PlayMark> _marks(DropStageTimeline flight) {
    final Set<double> seen = <double>{};
    return <PlayMark>[
      for (final GlossRealDropAnimationClip clip in _openClips)
        if (flight.begins[clip.trigger] case final int begin)
          for (final GlossRealDropAnimationTrack track in clip.tracks)
            for (final GlossRealDropAnimationKeyframe frame in track.keyframes)
              if (begin + frame.tick < flight.cycleMs / 50 &&
                  seen.add(begin + frame.tick))
                PlayMark(
                  begin + frame.tick,
                  '${huiText('Keyframe')} ${formatNumber(frame.tick)}',
                  PlayTone.event,
                ),
    ];
  }

  /// Where he stands.
  Vector3 get _feet => _wet ? MeadowPlace.shore : MeadowPlace.spawn;

  /// The floor that the stack falls to, below his feet.
  Vector3 get _floor => _wet ? _feet - const Vector3(0, _deep, 0) : _feet;

  void _throw(WorldPress _) {
    setState(() => _thrown++);
    _part.session.playback.roll();
  }

  @override
  void initState() => _part.session.playback.addListener(_rolled);

  @override
  void dispose() => _part.session.playback.removeListener(_rolled);

  /// Another roll flies for another time.
  void _rolled() {
    if (_timeline case final DropStageTimeline flight
        when mounted && flight.roll != _roll) {
      setState(() {});
    }
  }

  /// The first throw is a straight one.
  int get _roll => _part.session.playback.seed - 1;

  /// A press on the water throws into it, and one on the grass out of it.
  void _aim(WorldPress press) {
    final double x = press.at.x - MeadowPlace.pool.x;
    final double z = press.at.z - MeadowPlace.pool.z;
    final bool wet = press.at.y < -.01 && x.abs() < 4.4 && z.abs() < 3.2;
    if (wet == _wet) return;
    _part.session.sample.setExtra(_kind, RealDropsSpec.water, wet);
  }

  /// Through the items that cover every way a drop can look, and back to the
  /// ones in turn.
  void _nextItem() {
    final Sample sample = _part.session.sample;
    final String now = dropMaterialOf(
      sample.extra<String>(_kind, RealDropsSpec.item),
    );
    final int at = stageDrops.indexWhere(
      (ShowcaseDrop drop) => drop.material == now,
    );
    final int next = now.isEmpty ? 0 : at + 1;
    sample.setExtra(
      _kind,
      RealDropsSpec.item,
      next >= stageDrops.length ? '' : stageDrops[next].material,
    );
  }

  @override
  Widget build(BuildContext context) => WorldStage(
    part: _part,
    label: huiText('Real drops in game'),
    everyFrame: true,
    followsEye: true,
    home: _home,
    run: _run(),
    tools: <WorkTool>[
      WorkTool(
        huiText('Next item'),
        icon: ArcaneIcon.shuffle,
        onPressed: _nextItem,
      ),
    ],
    draw: _draw,
  );

  GlossRealDropSettingsDoc? get _doc =>
      _part.workspace.store.realDropSettingsDoc;

  DropStageTimeline _flightOf(GlossRealDropSettingsDoc doc) {
    final ShowcaseDrop drop = sampleDrop(_part.session.sample, _thrown);
    final (String? id, GlossRealDropPresentation look) = _lookOf(
      doc,
      DrawnLook.openIn(_part),
      GlossConditionContext(variables: _eventOf(drop)),
    );
    return _timelineFor(doc, id, look, drop);
  }

  Map<String, Object?> _eventOf(ShowcaseDrop drop) =>
      dropEvent(drop, world: _part.session.sample.world, isInWater: _wet);

  StageRun? _run() {
    final GlossRealDropSettingsDoc? doc = _doc;
    if (doc == null) return null;
    final DropStageTimeline flight = _flightOf(doc);
    return StageRun(
      // The next throw begins at the end, so the last moment is before it.
      (flight.cycleMs / 50).ceilToDouble() - 1,
      rolls: true,
      marks: _marks(flight),
      of: (
        _part.workspace.workspace.activeId,
        flight.drop.material,
        flight.drop.amount,
        _wet,
        _thrown,
      ),
    );
  }

  /// From the hand of the thrower to where the stack comes to rest.
  WorldHome _home(StageSituation now) => WorldHome(
    Bounds3(
      _floor + const Vector3(-.3, 0, -.6),
      _feet + const Vector3(dropStageThrowBlocks + .6, 1.9, .6),
    ),
    side: 12,
  );

  WorldShot _draw(StageSituation now) {
    final GlossRealDropSettingsDoc? doc = _doc;
    if (doc == null) return WorldShot.unreadable();
    final ShowcaseDrop drop = sampleDrop(_part.session.sample, _thrown);
    final Map<String, Object?> event = _eventOf(drop);
    final String? open = DrawnLook.openIn(_part);
    final (String? id, GlossRealDropPresentation look) = _lookOf(
      doc,
      open,
      GlossConditionContext(variables: event),
    );
    final DropStageTimeline flight = _timelineFor(doc, id, look, drop);
    final String? nothing = _nothing(doc, look, drop, event, now);
    final DropStageFrame frame = flight.frameAt((now.tick * 50).floor());
    final WorldHandles handles = nothing == null
        ? dropHandles(look, now, frame, feet: _floor, id: id)
        : WorldHandles(now, 'drop');
    return WorldShot(
      things: <StageThing>[
        creatureFigure(
          _thrower,
          'player',
          now,
          feet: _feet,
          yaw: -90,
          headPitch: 0,
        ),
        if (nothing == null)
          ...dropThings(look, now, drop, frame, feet: _floor),
        ...handles.things,
      ],
      grips: handles.grips,
      words: <String, String>{
        _thrower: _part.session.sample.name,
        'drop-0': flight.plainTypeName,
      },
      presses: <String, void Function(WorldPress press)>{
        _thrower: _throw,
        for (int model = 0; model < _mostModels; model++) 'drop-$model': _throw,
        _ground: _aim,
        if (!now.asPlayer)
          'drop-label': (WorldPress _) =>
              now.openRow(handles.placeOf(const JsonPath('labels.format'))),
      },
      caption: WorldShot.line(<String?>[
        flight.plainTypeName,
        DrawnLook(
          id ?? '',
          open: open != null,
        ).caption(any: doc.variants.isNotEmpty),
        now.gone(DistanceTier.culledBeyond),
      ]),
      nothing: nothing,
      moves: true,
    );
  }

  static const int _mostModels = 5;

  static (String?, GlossRealDropPresentation) _lookOf(
    GlossRealDropSettingsDoc doc,
    String? open,
    GlossConditionContext event,
  ) {
    final List<String> ids = <String>[
      for (final GlossRealDropVariant look in doc.variants) look.id,
    ];
    final String? id = open ?? glossResolveRealDropVariantId(doc, event);
    final int at = id == null ? -1 : DrawnLook.indexOf(ids, id);
    return at < 0
        ? (null, doc.presentation)
        : (ids[at], doc.variants[at].presentation);
  }

  /// The whole flight is worked out ahead, so it is kept until something that
  /// it is made of changes.
  DropStageTimeline _timelineFor(
    GlossRealDropSettingsDoc doc,
    String? id,
    GlossRealDropPresentation look,
    ShowcaseDrop drop,
  ) {
    final GlossNamesCatalog names = _part.workspace.store.workspaceNames;
    final Object wanted = (
      _part.workspace.store.documentRevision,
      id,
      names,
      drop.material,
      drop.amount,
      drop.displayName,
      _wet,
      _roll,
    );
    if (_timeline case final DropStageTimeline kept
        when _timelineOf == wanted) {
      return kept;
    }
    _timelineOf = wanted;
    return _timeline = DropStageTimeline(
      GlossRealDropSettingsDoc(
        revision: doc.revision,
        presentation: look,
        audience: doc.audience,
      ),
      drop,
      environment: DropStageEnvironment(water: _wet, ledge: _wet ? _deep : 0),
      names: names,
      roll: _roll,
    );
  }

  String? _nothing(
    GlossRealDropSettingsDoc doc,
    GlossRealDropPresentation look,
    ShowcaseDrop drop,
    Map<String, Object?> event,
    StageSituation now,
  ) {
    final HuiCatalogs catalogs = _part.session.catalogs;
    if (catalogs.loaded && catalogs.material(drop.material) == null) {
      return huiText('No entry is called "{name}"', <String, Object?>{
        'name': drop.material,
      });
    }
    final Sample sample = _part.session.sample;
    final GlossConditionContext viewer = eventContext(sample, event);
    if (!now.text.shows(doc.show, viewer: viewer)) {
      return WorldShot.hidden;
    }
    if (!glossConditionMatches(doc.audience.when, viewer).matches) {
      return huiText('The viewer condition does not match this sample.');
    }
    final String? filter = _has(look.filters.disabledWorlds, sample.world)
        ? 'Disabled worlds'
        : _has(look.filters.materialBlacklist, drop.material)
        ? 'Material blacklist'
        : null;
    return filter == null
        ? null
        : huiText('Hidden by "{setting}".', <String, Object?>{
            'setting': huiText(filter),
          });
  }

  static bool _has(List<String> names, String name) => names.any(
    (String one) => one.trim().toLowerCase() == name.trim().toLowerCase(),
  );
}
