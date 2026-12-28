import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart';
import 'package:block_stage/block_stage.dart' hide StageFrame;

import '../../l10n/hui_localizations.dart';
import '../../logic/damage_gates.dart';
import '../../logic/damage_indicator_preview.dart';
import '../../logic/scoreboard_selection.dart';
import '../../logic/world_choice.dart';
import '../../model/gloss_damage_indicators.dart';
import '../../property/property_context.dart';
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
import '../entity_overlays/target.dart';
import '../scoreboard/game_text.dart';
import 'damage_handles.dart';
import 'damage_indicators_spec.dart';
import 'damage_things.dart';
import 'viewer_context.dart';

/// A creature is hit, and the number flies off it. A press hits it again, the
/// second button heals it.
class DamageIndicatorsStage extends StatefulWidget {
  const DamageIndicatorsStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<DamageIndicatorsStage> createState() => _DamageIndicatorsStageState();
}

/// What the first number of a run is made of. Another one starts it again.
typedef _Subject = ({
  bool heals,
  String? look,
  double amount,
  bool isCritical,
  String target,
  String? document,
});

/// A change of health, with the tick of the run it happened in.
typedef _Hit = ({int tick, bool heals, double amount, bool isCritical});

class _DamageIndicatorsStageState extends State<DamageIndicatorsStage> {
  _Subject? _subject;
  List<_Hit> _hits = <_Hit>[];
  int _runs = 0;

  static const WorkspaceDocKind _kind = WorkspaceDocKind.damageIndicators;
  static const String _target = 'target';

  /// The first roll flies past the shoulder and not through the head.
  static const int _clear = 4;

  PropertyContext get _part => widget.context;
  Playback get _playback => _part.session.playback;
  GlossDamageIndicatorsDoc? get _doc =>
      _part.workspace.store.damageIndicatorsDoc;

  @override
  Widget build(BuildContext context) {
    _follow();
    return WorldStage(
      part: _part,
      label: huiText('Damage indicators in game'),
      everyFrame: true,
      followsEye: true,
      home: _home,
      run: _run(),
      draw: _draw,
    );
  }

  void _follow() {
    final Sample sample = _part.session.sample;
    final bool heals = DrawnLook.openIn(_part, 'events') == 'healing';
    final _Subject subject = (
      heals: heals,
      look: DrawnLook.openIn(_part),
      amount: sample.extra<double>(_kind, DamageIndicatorsSpec.amount),
      isCritical:
          !heals && sample.extra<bool>(_kind, DamageIndicatorsSpec.critical),
      target: sample.extra<String>(_kind, targetRow),
      document: _part.workspace.workspace.activeId,
    );
    if (subject == _subject) return;
    _subject = subject;
    _start(heals);
  }

  void _start(bool heals) {
    _runs++;
    _hits = <_Hit>[_hitOf(heals, 0)];
  }

  _Hit _hitOf(bool heals, int tick) => (
    tick: tick,
    heals: heals,
    amount: _subject!.amount,
    isCritical: !heals && _subject!.isCritical,
  );

  /// Joins the run while it goes on, or starts another one.
  void _press(WorldPress press) {
    final double? length = _playback.length;
    final bool goesOn =
        _playback.playing && length != null && _playback.tick < length;
    setState(() {
      if (goesOn) {
        _hits = <_Hit>[..._hits, _hitOf(press.second, _playback.tick.floor())];
      } else {
        _start(press.second);
      }
    });
    if (!goesOn) _playback.roll();
  }

  /// The numbers that come out of the hits, by the gates of the plugin.
  List<DamageShown> _shown(GlossDamageIndicatorsDoc doc) {
    final DamageGates gates = DamageGates(doc.limits);
    final List<DamageShown> shown = <DamageShown>[];
    int next = 0;
    final int last = _hits.last.tick + doc.limits.aggregationTicks;
    for (int tick = 0; tick <= last; tick++) {
      shown.addAll(gates.advance(tick));
      for (; next < _hits.length && _hits[next].tick <= tick; next++) {
        final _Hit hit = _hits[next];
        gates.hit(_target, hit.heals ? hit.amount : -hit.amount, tick);
      }
    }
    return shown;
  }

  StageRun? _run() {
    final GlossDamageIndicatorsDoc? doc = _doc;
    if (doc == null) return null;
    final List<DamageShown> shown = _shown(doc);
    final double life = doc.limits.lifetimeMs / 50;
    return StageRun(
      (shown.lastOrNull?.tick ?? 0) + life,
      // High up, and still as bright as at first.
      best: (shown.firstOrNull?.tick ?? 0) + life * .35,
      of: (_subject, _runs),
      rolls: true,
    );
  }

  /// A creature and the room around it that numbers fly through, with the way
  /// that is there to pull at.
  WorldHome _home(StageSituation now) {
    const Vector3 feet = MeadowPlace.spawn;
    final Bounds3 room = Bounds3(
      feet + const Vector3(-1.6, 0, -.5),
      feet + Vector3(1.6, math.max(2.6, creatureHeight(_subject!.target)), .5),
    );
    final GlossDamageIndicatorsDoc? doc = _doc;
    final List<DamageShown> shown = doc == null || !hasDamageWay(now)
        ? const <DamageShown>[]
        : _shown(doc);
    if (shown.isEmpty) return WorldHome(room);
    return WorldHome(
      Bounds3.around(<Vector3>[
        room.min,
        room.max,
        for (final Vector3 at in damageWay(doc!, _numberOf(doc, shown, 0, now)))
          if ((at - feet).length < _furthest) at,
      ]),
    );
  }

  /// What flies further away than this would make the creature too small.
  static const double _furthest = 8;

  DamageNumber _numberOf(
    GlossDamageIndicatorsDoc doc,
    List<DamageShown> shown,
    int at,
    StageSituation now,
  ) => DamageNumber(
    tick: shown[at].tick.toDouble(),
    amount: shown[at].amount,
    look: _lookOf(doc, shown[at], _subject!),
    feet: MeadowPlace.spawn,
    seed: now.seed + _clear + at,
  );

  WorldShot _draw(StageSituation now) {
    final GlossDamageIndicatorsDoc? doc = _doc;
    if (doc == null) return WorldShot.unreadable();
    final _Subject subject = _subject!;
    final GlossDamageIndicatorStyle style = _styleOf(doc, subject.heals);
    final GlossDamageIndicatorVariant? look = switch (subject.look) {
      final String open => _named(style.variants, open),
      null => _lookThatIs(
        style,
        damagePresentation(style, _event(_hits.first)),
      ),
    };
    final String? nothing = _nothing(doc, style, now);
    final List<DamageShown> shown = _shown(doc);
    final double since = now.tick;
    final WorldHandles? handles = nothing != null || shown.isEmpty
        ? null
        : damageHandles(
            doc,
            now,
            _numberOf(doc, shown, 0, now),
            event: subject.heals ? 'healing' : 'damage',
            look: look?.id,
          );
    return WorldShot(
      things: <StageThing>[
        creatureFigure(
          _target,
          subject.target,
          now,
          feet: MeadowPlace.spawn,
          hurt: _hits.any(
            (_Hit hit) =>
                !hit.heals && since >= hit.tick && since < hit.tick + hurtTicks,
          ),
        ),
        for (final (int at, _Hit hit) in _hits.indexed)
          if (hit.isCritical || hit.heals)
            now.memory.keep('spark-$at', (
              hit,
              subject.target,
              now.seed,
            ), () => _sparks('spark-$at', hit, subject)),
        if (nothing == null)
          for (int at = 0; at < shown.length; at++)
            ...damageThings(
              doc,
              now,
              _numberOf(doc, shown, at, now),
              key: 'number-$at',
            ),
        ...?handles?.things,
      ],
      grips: handles?.grips ?? const <String, WorldGrip>{},
      words: <String, String>{_target: targetName(subject.target)},
      presses: <String, void Function(WorldPress press)>{_target: _press},
      caption: WorldShot.line(<String?>[
        DamageIndicatorsSpec.kinds[subject.heals ? 'healing' : 'damage']!.text,
        DrawnLook(
          look?.id ?? '',
          open: subject.look != null,
        ).caption(any: style.variants.isNotEmpty),
        if (shown.isEmpty)
          huiText('Hidden by "{setting}".', <String, Object?>{
            'setting': huiText('Minimum health change'),
          }),
        now.gone(doc.limits.viewRange),
      ]),
      nothing: nothing,
      moves: true,
    );
  }

  static GlossDamageIndicatorStyle _styleOf(
    GlossDamageIndicatorsDoc doc,
    bool heals,
  ) => heals ? doc.healing : doc.damage;

  /// The open look belongs to the event it was opened for.
  GlossDamageIndicatorPresentation _lookOf(
    GlossDamageIndicatorsDoc doc,
    DamageShown number,
    _Subject subject,
  ) {
    final bool heals = !number.damage;
    final GlossDamageIndicatorStyle style = _styleOf(doc, heals);
    if (subject.look != null && heals == subject.heals) {
      return _named(style.variants, subject.look!)?.presentation ??
          style.presentation;
    }
    return damagePresentation(
          style,
          _event((
            tick: number.tick,
            heals: heals,
            amount: number.amount,
            isCritical: !heals && subject.isCritical,
          )),
        ) ??
        style.presentation;
  }

  /// The stars of a critical hit, or the hearts of a potion.
  static ParticleSource _sparks(String key, _Hit hit, _Subject subject) {
    final double height = creatureHeight(subject.target);
    final double width = creatureWidth(subject.target);
    // `Player.crit` starts sixteen stars in each of three ticks.
    final int ticks = hit.heals ? 1 : 3;
    return ParticleSource(
      key,
      type: hit.heals ? 'heart' : 'crit',
      seed: hit.tick,
      until: (hit.tick + ticks).toDouble(),
      births: (int tick) {
        if (tick < hit.tick || tick >= hit.tick + ticks) {
          return const <ParticleBirth>[];
        }
        final math.Random random = math.Random(tick * 31 + hit.tick);
        double side() => random.nextDouble() * 2 - 1;
        return <ParticleBirth>[
          for (int one = 0; one < (hit.heals ? 5 : 16); one++)
            if ((side(), side(), side())
                case (final double x, final double y, final double z)
                when hit.heals || x * x + y * y + z * z <= 1)
              ParticleBirth(
                MeadowPlace.spawn +
                    Vector3(
                      x * width / (hit.heals ? 1 : 4),
                      height * (.5 + y / (hit.heals ? 2 : 4)),
                      z * width / (hit.heals ? 1 : 4),
                    ),
                hit.heals ? Vector3.zero : Vector3(x, y + .2, z),
              ),
        ];
      },
    );
  }

  /// What conditions see: the hit, and with [viewer] the sample player who
  /// looks on. Every player may see indicators unless a server says otherwise.
  GlossConditionContext _event(_Hit hit, {bool viewer = false}) {
    final GlossConditionContext event =
        buildDamageIndicatorPreviewConditionContext(
          kind: hit.heals
              ? DamageIndicatorPreviewKind.healing
              : DamageIndicatorPreviewKind.damage,
          amount: hit.amount,
          critical: hit.isCritical,
          includeViewer: viewer,
        );
    return viewer
        ? eventContext(
            _part.session.sample,
            event.variables,
            permission: 'gloss.indicators.show',
            metrics: event.metrics,
          )
        : event;
  }

  String? _nothing(
    GlossDamageIndicatorsDoc doc,
    GlossDamageIndicatorStyle style,
    StageSituation now,
  ) {
    final GlossConditionContext viewer = _event(_hits.first, viewer: true);
    if (!now.text.shows(doc.extras['show'], viewer: viewer)) {
      return WorldShot.hidden;
    }
    if (!glossConditionMatches(doc.audience.when, viewer).matches) {
      return huiText('The viewer condition does not match this sample.');
    }
    return _subject!.look != null ||
            glossConditionMatches(style.when, _event(_hits.first)).matches
        ? null
        : huiText('The event condition does not match this sample.');
  }

  static GlossDamageIndicatorVariant? _lookThatIs(
    GlossDamageIndicatorStyle style,
    GlossDamageIndicatorPresentation? shown,
  ) => style.variants
      .where(
        (GlossDamageIndicatorVariant look) =>
            identical(look.presentation, shown),
      )
      .firstOrNull;

  static GlossDamageIndicatorVariant? _named(
    List<GlossDamageIndicatorVariant> looks,
    String key,
  ) {
    final int at = DrawnLook.indexOf(<String>[
      for (final GlossDamageIndicatorVariant look in looks) look.id,
    ], key);
    return at < 0 ? null : looks[at];
  }
}
