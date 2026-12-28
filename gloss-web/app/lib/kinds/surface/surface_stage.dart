import 'dart:convert';
import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../logic/surface_line.dart';
import '../../logic/surface_queue.dart';
import '../../logic/surface_run.dart';
import '../../logic/surface_selection.dart';
import '../../logic/world/boss_sky.dart';
import '../../model/gloss_surface.dart';
import '../../model/gloss_surface_subscription.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../stage/hud/draft.dart';
import '../../stage/hud/hud_mark.dart';
import '../../stage/hud/hud_stage.dart';
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/hud_text.dart';
import '../../stage/hud/hud_view.dart';
import '../../stage/hud/hud_world.dart';
import '../../stage/hud/live_hud.dart';
import '../../stage/hud/parts/boss_bars.dart';
import '../../stage/hud/parts/hotbar.dart';
import '../../stage/hud/parts/messages.dart';
import '../../stage/hud/stage_run.dart';
import '../../stage/playback.dart';
import '../../stage/world_controller.dart';
import '../../state/editor_store.dart' show StoreOpenDocument;
import '../../state/notifier.dart';
import '../scoreboard/game_text.dart';
import 'surface_shot.dart';
import 'surface_spec.dart';

/// An action bar, a boss bar or a title on the player's screen.
///
/// A title comes and goes. What only an event brings up comes with a press, and
/// a second press while it shows goes through its delivery.
class SurfaceStage extends StatefulWidget {
  const SurfaceStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<SurfaceStage> createState() => _SurfaceStageState();
}

/// What decides how long the picture runs.
typedef _Timing = ({
  String surface,
  bool automatic,
  int fadeIn,
  int stay,
  int fadeOut,
  int shows,
  String trigger,
  int repeats,
  String delivery,
  int priority,
  int delay,
  bool darkens,
});

class _SurfaceStageState extends State<SurfaceStage> {
  static const String _surface = 'surface';

  PropertyContext get _part => widget.context;
  Playback get _playback => _part.session.playback;
  final _Bar _bar = _Bar();
  late final StageRun _clock = StageRun(_playback);

  /// A time that somebody drags on the time line, and the look it belongs to.
  final Draft _draft = Draft();
  JsonPath _holder = _presentation;
  static const JsonPath _presentation = JsonPath('presentation');

  late PageWindow _window;
  _Timing? _timing;
  bool _asked = false;
  SurfaceRun? _run;

  /// The world behind the bar, whose sky is its own.
  final WorldController _world = HudWorld.own();

  /// What the flags of the bar do to it, null while there is no bar.
  ({bool dark, bool fog})? _flags;
  final BossSky _sky = BossSky();

  /// Whether the clock played when the stage let it stand.
  bool _played = false;

  /// Whether the picture stands complete, as it does before the first press.
  bool _stands = false;

  @override
  void initState() {
    _playback.addListener(_moved);
  }

  @override
  void dispose() {
    _playback.removeListener(_moved);
    _bar.dispose();
    _draft.dispose();
    _clock.end();
    _world.dispose();
    if (_played && _stands) _playback.play();
  }

  void _moved() {
    if (_playback.playing) _stands = false;
    _shade();
  }

  // --- the sky ------------------------------------------------------------------

  /// Takes the [flags] of the bar that is drawn. One that is always there has
  /// its sky from the start, and an edit changes it as the game does.
  void _light(({bool dark, bool fog})? flags) {
    final ({bool dark, bool fog})? before = _flags;
    if (flags == null || _runs(_timing)) {
      _sky.clear();
    } else {
      _sky.follow(
        flags.dark,
        _playback.ticks,
        moves: _playback.playing && before != null,
      );
    }
    if (flags == before) return;
    _flags = flags;
    // The world tells the boxes that are just being built.
    _window.afterBuild(() {
      if (mounted) _shade();
    });
  }

  void _shade() {
    final ({bool dark, bool fog})? flags = _flags;
    final SurfaceRun? run = _run;
    final double tick = _playback.tick;
    _world.sky = _world.sky.copyWith(
      darkened: run == null
          ? _sky.darkAt(_playback.ticks)
          : !(flags?.dark ?? false)
          ? 0
          : _ended(run, tick)
          ? 1
          : run.darkAt(tick),
      nearFog: (flags?.fog ?? false) && _since(tick) != null,
    );
  }

  // --- the run ------------------------------------------------------------------

  /// Takes what the document says about time, null while it shows nothing. It
  /// is asked with every tick.
  void _follow(_Timing? timing) {
    final _Timing? before = _timing;
    if (_asked && timing == before) return;
    _timing = timing;
    final bool first = !_asked;
    _asked = true;
    // The clock tells the boxes that are just being built.
    _window.afterBuild(() {
      if (mounted && _timing == timing) _begin(timing, before, first: first);
    });
  }

  static bool _runs(_Timing? timing) =>
      timing != null &&
      (!timing.automatic || timing.surface == glossSurfaceKindTitle);

  void _begin(_Timing? timing, _Timing? before, {required bool first}) {
    if (timing == null || !_runs(timing)) {
      _run = null;
      if (first || _runs(before)) _clock.begin();
      if (_stands && _played) _playback.play();
      _stands = false;
      return;
    }
    final SurfaceRun run = _run = _newRun(timing)..send(timing.delay);
    if (before != null &&
        before.surface == timing.surface &&
        before.automatic == timing.automatic) {
      _refit(run, timing);
      if (_stands) _playback.seek(_whole(timing));
      return;
    }
    _clock.begin(
      length: _length(run, timing).toDouble(),
      loops: _loops(timing),
      marks: _marks(run, timing),
    );
    _played = _playback.playing;
    _playback.seek(_whole(timing));
    _stands = true;
  }

  void _refit(SurfaceRun run, _Timing timing) => _clock.refit(
    length: _length(run, timing).toDouble(),
    loops: _loops(timing),
    marks: _marks(run, timing),
  );

  static SurfaceRun _newRun(_Timing timing) => SurfaceRun(
    ticks: timing.shows,
    policy: SurfacePolicy.fromJson(jsonDecode(timing.delivery)),
    priority: timing.priority,
  );

  static bool _loops(_Timing timing) =>
      timing.automatic && timing.trigger != 'once';

  static int _length(SurfaceRun run, _Timing timing) =>
      timing.automatic && timing.trigger == 'repeat'
      ? timing.repeats
      : run.length + (timing.darkens ? BossSky.lightens - SurfaceRun.pause : 0);

  /// The moment at which everything is on the screen.
  static double _whole(_Timing timing) =>
      timing.delay +
      (timing.surface == glossSurfaceKindTitle
          ? timing.fadeIn + timing.stay / 2
          : timing.darkens
          ? math.min(BossSky.darkens, math.max(0, timing.shows - 1)).toDouble()
          : 0);

  List<PlayMark> _marks(SurfaceRun run, _Timing timing) => <PlayMark>[
    if (timing.surface == glossSurfaceKindTitle) ..._edges(timing),
    if (!timing.automatic)
      for (final ({int tick, SurfaceOutcome outcome}) answer in run.answers)
        PlayMark(
          answer.tick.toDouble(),
          switch (answer.outcome) {
            SurfaceOutcome.started => huiText('Shown'),
            SurfaceOutcome.queued => huiText('Waits'),
            SurfaceOutcome.rejected => huiText('Refused'),
            SurfaceOutcome.cooldown => huiText('Refused, cooldown'),
            SurfaceOutcome.duplicate => huiText('Refused, duplicate'),
          },
          answer.outcome == SurfaceOutcome.started
              ? PlayTone.event
              : PlayTone.wait,
        ),
  ];

  /// Where the parts of a title end. Each can be dragged.
  List<PlayMark> _edges(_Timing timing) {
    final int start = timing.automatic ? 0 : timing.delay;
    final int stays = start + timing.fadeIn, fades = stays + timing.stay;
    final int ends = fades + timing.fadeOut;
    final bool repeats = timing.automatic && timing.trigger == 'repeat';
    final int last = repeats ? timing.repeats : ends + 1;
    const int most = glossSurfaceMaxFadeTicks;
    return <PlayMark>[
      if (stays < last)
        _edge(
          'fadeInTicks',
          huiText('Fade in'),
          huiText('Stay'),
          start,
          stays,
          0,
          most,
        ),
      if (fades < last)
        _edge(
          'stayTicks',
          huiText('Stay'),
          huiText('Fade out'),
          stays,
          fades,
          0,
          most,
        ),
      if (ends < last)
        _edge(
          'fadeOutTicks',
          huiText('Fade out'),
          huiText('End'),
          fades,
          ends,
          0,
          most,
        ),
      if (repeats)
        _edge(
          'repeatTicks',
          huiText('Repeat every'),
          huiText('Repeat'),
          0,
          last,
          math.max(glossSurfaceMinRepeatTicks, timing.stay),
          glossSurfaceMaxRepeatTicks,
        ),
    ];
  }

  /// The end of [name], which began at [from] and now is at [to]. [label] is
  /// what Properties calls it.
  PlayMark _edge(
    String name,
    String label,
    String words,
    int from,
    int to,
    int least,
    int most,
  ) {
    final JsonPath path = _holder.key(name);
    return PlayMark(
      to.toDouble(),
      words,
      PlayTone.wait,
      onMove: _part.locked
          ? null
          : (double tick) {
              final int ticks = (tick.round() - from).clamp(least, most);
              _draft.values = <JsonPath, Object?>{
                if (ticks != to - from) path: ticks,
              };
            },
      onDone: (bool counts) =>
          _draft.settle(_part, step: 'change $label', counts: counts),
    );
  }

  /// Sends it again: from the start, or through the queue while one shows.
  void _send() {
    final _Timing? timing = _timing;
    SurfaceRun? run = _run;
    if (timing == null || run == null) return;
    if (timing.automatic || !_playback.playing) {
      if (!timing.automatic) {
        run = _run = _newRun(timing)..send(timing.delay);
        _refit(run, timing);
      }
      _playback.again();
      return;
    }
    run.send(_playback.tick.floor() + timing.delay);
    _refit(run, timing);
  }

  void _press(HudPress press) {
    if (press.id == _Bar.id) {
      final HudSpot bar = press.spot!;
      _bar.go(
        (press.x - bar.x) / bar.width,
        _playback.ticks,
        moves: _playback.playing,
      );
    } else {
      _send();
    }
  }

  // --- the picture --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    _window = PageWindow.of(context);
    return HudStage(
      part: _part,
      world: _world,
      label: huiText('Surface in game'),
      draw: _draw,
      on: <Listenable>[_bar, _draft],
      onPress: _press,
      onDrag: (HudPress press) {
        if (press.id == _Bar.id) _press(press);
      },
    );
  }

  HudDrawing _draw(GameText text) {
    final GlossSurfaceDoc? written = text.store.surfaceDoc;
    if (written == null) return _nothing(HudDrawing.unreadable);
    final GlossSurfaceDoc document = _draft.values.isEmpty
        ? written
        : GlossSurfaceDoc.fromJson(_draft.over(written.toJson()));
    if (!text.shows(document.extras['show'])) {
      return _nothing(HudDrawing.notShown);
    }
    final String? open = DrawnLook.openIn(_part);
    final bool automatic = document.extras['automatic'] != false;
    final HudDrawing? silent = open == null && automatic
        ? _silence(document, text)
        : null;
    if (silent != null) return _nothing(silent);

    final String? id =
        open ?? glossResolveSurfaceVariantId(document, context: text.person);
    final int at = id == null
        ? -1
        : DrawnLook.indexOf(<String>[
            for (final GlossSurfaceVariant look in document.variants) look.id,
          ], id);
    _holder = at < 0
        ? _presentation
        : const JsonPath('variants').at(at).join(_presentation);
    final DrawnLook look = DrawnLook(
      at < 0 ? LookSpec.defaultKey : id!,
      open: open != null,
    );
    final GlossSurfacePresentation shown = open == null
        ? surfaceShown(document, text)
        : glossSurfaceEffective(
            document.resolvedSurface,
            at < 0 ? document.presentation : document.variants[at].presentation,
          );
    final List<GlossSurfaceSubscription> events =
        document.on ?? const <GlossSurfaceSubscription>[];
    final bool isBar = document.resolvedSurface == glossSurfaceKindBossbar;
    final List<String> flags = shown.flags ?? const <String>[];
    _follow((
      surface: document.resolvedSurface,
      automatic: automatic,
      fadeIn: shown.fadeInTicks ?? 0,
      stay: shown.stayTicks ?? 0,
      fadeOut: shown.fadeOutTicks ?? 0,
      shows: SurfaceRun.showTicks(document.resolvedSurface, shown),
      trigger: shown.trigger ?? 'select',
      repeats: math.max(1, SurfaceRun.repeatEvery(shown)),
      delivery: jsonEncode(document.extras['delivery']),
      priority: surfacePriorities[shown.priority] ?? 40,
      delay: automatic || events.isEmpty ? 0 : events.first.delayTicks ?? 0,
      darkens: isBar && flags.contains(BossSky.darkFlag),
    ));
    _light(
      isBar
          ? (
              dark: flags.contains(BossSky.darkFlag),
              fog: flags.contains(BossSky.fogFlag),
            )
          : null,
    );
    final HudHotbar? hotbar = HudHotbar.of(_part.session.sample);
    return HudDrawing(
      switch (document.resolvedSurface) {
        glossSurfaceKindBossbar => _bossBar(hotbar, shown, text),
        glossSurfaceKindTitle => _title(hotbar, shown, text),
        _ => _actionBar(hotbar, shown, text),
      },
      caption: <String?>[
        look.caption(any: document.variants.isNotEmpty),
        if (!automatic) _cause(events),
        if (flags.contains('play_boss_music')) huiText('Boss music'),
      ],
    );
  }

  HudDrawing _nothing(HudDrawing drawing) {
    _follow(null);
    _light(null);
    return drawing;
  }

  static String _cause(List<GlossSurfaceSubscription> events) => events.isEmpty
      ? huiText('By a surface action')
      : <String>{
          for (final GlossSurfaceSubscription event in events)
            SurfaceSpec.eventNames[event.trigger]?.text ?? event.trigger ?? '',
        }.join(', ');

  /// Why this surface does not come up by itself. A look that is open in
  /// Properties is drawn all the same.
  HudDrawing? _silence(GlossSurfaceDoc document, GameText text) =>
      switch (glossSurfaceSilence(
        document,
        context: text.person,
        nowMs: text.ms,
      )) {
        null || GlossSurfaceSilence.eventOnly => null,
        GlossSurfaceSilence.documentHidden => HudDrawing.notShown,
        GlossSurfaceSilence.notSelected => HudDrawing.hidden(
          huiText(
            'The selection condition is false for this viewer, so nothing is drawn.',
          ),
        ),
        GlossSurfaceSilence.brokenCondition => HudDrawing.none(
          huiText(
            'The selection condition does not compile, and a broken condition '
            'fails closed, so nothing is drawn.',
          ),
        ),
      };

  /// When the showing at [tick] began, or null for none. Complete while it
  /// stands.
  double? _since(double tick) {
    final SurfaceRun? run = _run;
    if (run == null) return tick;
    return _ended(run, tick) ? tick - _whole(_timing!) : run.shownSince(tick);
  }

  bool _ended(SurfaceRun run, double tick) =>
      !_playback.playing &&
      !_playback.loops &&
      _timing != null &&
      tick >= _length(run, _timing!);

  HudState Function(double tick) _title(
    HudHotbar? hotbar,
    GlossSurfacePresentation shown,
    GameText text,
  ) {
    final HudTitle whole = titleText(shown, text, id: _surface);
    return (double tick) => HudState(
      hotbar: hotbar,
      title: switch (_since(tick)) {
        null => null,
        final double since => titleAt(whole, shown, tick - since),
      },
    );
  }

  HudState Function(double tick) _actionBar(
    HudHotbar? hotbar,
    GlossSurfacePresentation shown,
    GameText text,
  ) {
    final HudActionBar? whole = LiveHud.composeActionBar(
      <SurfaceSegment<HudLine>>[
        actionBarOf(shown, text, id: _surface),
        // The order in the line only shows beside another text.
        if (DrawnLook.openIn(_part) != null &&
            (_part.session.ui.groupOpen('surface/looks/placement') ?? false))
          SurfaceSegment<HudLine>(
            HudLine.plain(huiText('Other plugin'), color: 0xAAAAAA),
            letters: 1,
            owner: 'other',
          ),
      ],
    );
    return (double tick) => HudState(
      hotbar: hotbar,
      actionBar: _since(tick) == null ? null : whole,
    );
  }

  HudState Function(double tick) _bossBar(
    HudHotbar? hotbar,
    GlossSurfacePresentation shown,
    GameText text,
  ) {
    final HudBossBar whole = bossBarOf(shown, text, id: _Bar.id);
    _bar.follow(
      whole.progress,
      _playback.ticks,
      moves: _playback.playing,
      steps: text.moves,
    );
    text.settles =
        _bar.movesAt(_playback.ticks) ||
        // One tick more, so that a frame falls behind the end.
        _sky.movesAt(_playback.ticks - 1);
    return (double tick) => HudState(
      hotbar: hotbar,
      bossBars: <HudBossBar>[
        if (_since(tick) != null)
          HudBossBar(
            whole.name,
            _bar.at(_playback.ticks),
            goal: _bar.goal,
            color: whole.color,
            notches: whole.notches,
            id: whole.id,
          ),
      ],
    );
  }
}

/// How full the boss bar is. A press takes it somewhere else until the document
/// or the sample answers another value.
final class _Bar extends ChangeNotifier {
  static const String id = 'boss-bar';

  double? _written;
  double _from = 1, _to = 1, _since = 0;

  double get goal => _to;
  double at(double ticks) =>
      HudBossBar.moved(_from, _to, (ticks - _since) * 50);

  /// Until the client has the bar where it belongs.
  bool movesAt(double ticks) =>
      _from != _to && ticks >= _since && ticks < _since + 2;

  /// Gloss sends the bar every 10 ticks, so a value that goes with the time
  /// [steps].
  void follow(
    double value,
    double ticks, {
    required bool moves,
    required bool steps,
  }) {
    if (value == _written) return;
    final bool first = _written == null;
    if (steps && !first && ticks >= _since && ticks < _since + 10) return;
    _written = value;
    _move(value, ticks, moves: moves && !first);
  }

  void go(double value, double ticks, {required bool moves}) {
    _move(value.clamp(0, 1).toDouble(), ticks, moves: moves);
    notifyListeners();
  }

  void _move(double value, double ticks, {required bool moves}) {
    _from = moves ? at(ticks) : value;
    _to = value;
    _since = ticks;
  }
}
