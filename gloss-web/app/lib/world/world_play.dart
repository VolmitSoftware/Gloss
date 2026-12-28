import 'dart:async';
import 'dart:math' as math;

import 'package:block_stage/block_stage.dart' hide StageFrame;

import '../logic/world/boss_sky.dart';
import '../model/hui_menu.dart' show HuiMenu;
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../stage/hud/chat_room.dart';
import '../stage/hud/parts/boss_bars.dart' show HudBossBar;
import '../stage/playback.dart';
import '../stage/slots.dart';
import '../stage/stage_state.dart';
import '../stage/world_controller.dart';
import '../stage/world_models.dart';
import '../state/document_reading.dart';
import '../state/notifier.dart';
import '../state/workspace.dart' show WorkspaceDoc;
import 'world_containers.dart';
import 'world_hand.dart';
import 'world_hud.dart';
import 'world_run.dart';
import 'world_sight.dart';
import 'world_target.dart';
import 'world_things.dart';

/// The meadow as somebody plays in it: what runs, what of that stands in the
/// picture and on the screen, and what the pointer and the keys do. Tells when
/// the page has something else around the picture, not for every picture.
final class WorldPlay extends ChangeNotifier {
  WorldPlay(
    this.session,
    OpenWorkspace workspace, {
    void Function(DocumentReading reading)? onNamed,
    void Function(DocumentReading reading)? onOpened,
    bool Function(WorkspaceDoc document)? only,
  }) {
    run = WorldRun(
      session,
      workspace,
      walk: () => world.walk,
      isFree: _isFree,
      only: only,
    );
    room = ChatRoom<String>(
      _clock,
      opening: const <String>[],
      onSend: (String text) {
        room.hide();
        run.say(text);
      },
    )..hide();
    things = WorldThings(run, world);
    hud = WorldHud(run, world, things, room);
    hand = WorldHand(
      run,
      world,
      things,
      hud,
      room,
      onNamed: onNamed ?? _nothing,
      onOpened: onOpened ?? _nothing,
    );
    world
      ..time = (() => _clock.ticks)
      ..blocks = _solids
      ..onPick = hand.pick
      ..cursor = hand.cursor;
  }

  static void _nothing(DocumentReading _) {}

  final EditorSession session;
  final WorldController world = WorldController(freeCamera: false)
    ..asPlayer = true;
  late final WorldRun run;
  late final ChatRoom<String> room;
  late final WorldThings things;
  late final WorldHud hud;
  late final WorldHand hand;

  /// The camera beside the player.
  late final StageCamera camera = _Beside(this);

  Playback get _clock => session.playback;

  /// Tells when the player's screen can show something else.
  Listenable get screen => _screen;
  final ChangeNotifier _screen = ChangeNotifier();

  bool get isBegun => _begun;
  bool _begun = false, _gone = false, _writes = false, _due = false;
  WorldModels? _models;

  /// The tick of the last picture and of the last screen.
  int _shown = -1;

  // --- the ground -------------------------------------------------------------------

  /// What stands on the meadow by itself, for the places of the others.
  bool _isFree(Vector3 feet) {
    final Bounds3 body = Bounds3(
      feet + const Vector3(-.4, .1, -.4),
      feet + const Vector3(.4, 1.9, .4),
    );
    return !(_models?.meadow?.solidsIn(body).any(body.overlaps) ?? false);
  }

  Iterable<Bounds3> _solids(Bounds3 area) sync* {
    yield* run.wall.solidsIn(area);
    for (final WorldContainer it in run.containers.standing.values) {
      yield it.place.box;
    }
  }

  // --- its life ---------------------------------------------------------------------

  /// Lets the player in. The page calls it once it is built. [arrives] puts him
  /// where he was the last time.
  void begin({bool returns = false, void Function()? arrives}) {
    if (_begun || _gone) return;
    _begun = true;
    world.dress(session.host.world.models);
    _models = world.models;
    _clock.begin();
    run.join(returns: returns);
    arrives?.call();
    _clock.addListener(_ticked);
    run.addListener(draw);
    room.addListener(draw);
    world
      ..addListener(_dressed)
      ..looked.addListener(_looked)
      ..pointed.addListener(_pointed);
    _draw();
  }

  @override
  void dispose() {
    _gone = true;
    _clock.removeListener(_ticked);
    run.removeListener(draw);
    room.removeListener(draw);
    world
      ..removeListener(_dressed)
      ..looked.removeListener(_looked)
      ..pointed.removeListener(_pointed);
    hand.dispose();
    run.dispose();
    room.dispose();
    world.dispose();
    _screen.dispose();
    super.dispose();
  }

  /// The ground and the bodies are there now, so everybody finds his place
  /// anew.
  void _dressed() {
    if (_writes || identical(world.models, _models)) return;
    _models = world.models;
    run.join();
  }

  void _ticked() {
    if (_clock.playing) {
      run.tick();
      _draw();
    } else {
      draw();
    }
  }

  void _looked() {
    if (_clock.playing || _writes) return;
    run.goOn();
    draw();
  }

  void _pointed() {
    if (!_clock.playing) draw();
  }

  // --- the picture --------------------------------------------------------------------

  /// Draws once everything of this moment has happened. A world that plays does
  /// it with its next frame.
  void draw() {
    if (_due || _gone) return;
    if (_clock.playing && _clock.frames != null) {
      _changed = true;
      return;
    }
    _due = true;
    scheduleMicrotask(() {
      _due = false;
      if (_gone) return;
      if (!_clock.playing) run.arrive();
      _draw();
    });
  }

  /// Whether something happened since the last screen was shown.
  bool _changed = true;

  void _draw() {
    final int tick = run.now.floor();
    final bool playing = _clock.playing;
    final bool isNew = _changed || !playing || tick != _shown;
    if (isNew) _followBars();
    _writes = true;
    world
      ..sky = StageSky(
        dayTime: run.effects.timeAt(run.viewer.time, run.now).toDouble(),
        darkened: math.max(
          run.effects.isRaining ? _rain : 0,
          _bars.darkAt(run.now),
        ),
        nearFog: _fog,
      )
      ..show(things.draw(aim: hand.aim))
      ..moves = playing;
    _mark(tick);
    _writes = false;
    if (isNew) {
      _changed = false;
      _shown = tick;
      _screen.notifyListeners();
    }
    _list();
    final Object look = _look;
    if (look == _around) return;
    _around = look;
    notifyListeners();
  }

  /// How dark a rainy day is.
  static const double _rain = .6;

  /// What the boss bars do to the sky, and the way in that it belongs to.
  final BossSky _bars = BossSky();
  bool _fog = false;
  int _joins = 0;

  void _followBars() {
    if (_joins != run.joins) {
      _joins = run.joins;
      _bars.clear();
    }
    final List<HudBossBar> bars = hud.bossBars;
    bool any(String flag) =>
        bars.any((HudBossBar bar) => bar.flags.contains(flag));
    _bars.follow(any(BossSky.darkFlag), run.now, moves: _clock.playing);
    _fog = any(BossSky.fogFlag);
  }

  /// What the page around the picture shows of it.
  Object? _around;
  Object get _look => (
    asPlayer,
    hud.takesPointer,
    _rows,
    run.ranLast,
    run.effects.saidAt(run.now),
    showsBoxes,
    showsGrid,
  );

  int _marked = -_every;
  Set<String> _keys = const <String>{};
  static const int _every = 20;

  /// What a screen reader says of it. Texts that count would be new ones with
  /// every tick.
  void _mark(int tick) {
    final Map<String, String> words = things.words;
    if (_clock.playing &&
        tick - _marked < _every &&
        words.length == _keys.length &&
        words.keys.every(_keys.contains)) {
      return;
    }
    _marked = tick;
    _keys = words.keys.toSet();
    world.marks = <WorldMark>[
      for (final MapEntry<String, String> it in words.entries)
        WorldMark(it.key, it.value, onPress: () => hand.pressKey(it.key)),
    ];
  }

  // --- how it is looked at ---------------------------------------------------------------

  bool get asPlayer => world.asPlayer;
  set asPlayer(bool value) {
    if (value == asPlayer) return;
    run
      ..isBound = value
      ..walk.input = WalkInput.none;
    if (!value) _stepBack();
    world.asPlayer = value;
    draw();
  }

  static const double _away = 8, _down = 18;

  void _stepBack() => world.orbit
    ..flyTo(
      target: run.eyes,
      yaw: run.walk.eye.yaw,
      pitch: _down,
      distance: _away,
    )
    ..arrive();

  bool get showsBoxes => things.showsBoxes;
  set showsBoxes(bool value) {
    things.showsBoxes = value;
    draw();
  }

  bool get showsGrid => world.grid;
  set showsGrid(bool value) {
    world.grid = value;
    draw();
  }

  /// Turns to what [sighting] tells of. False for what has no place.
  bool see(Sighting sighting) {
    final Vector3? place = _placeOf(sighting);
    if (place == null) return false;
    if (asPlayer) {
      run.lookAt(place);
    } else {
      world
        ..orbit.flyTo(
          target: place,
          distance: math.min(world.orbit.goalDistance, _away),
        )
        ..notify();
    }
    return true;
  }

  /// Does what the list offers for a document and looks at what came of it.
  /// False for what is not to be seen in the world.
  bool help(Sighting sighting) {
    if (sighting case Sighting(
      remedy: ActRemedy(act: WorldAct.open),
      reading: DocumentReading(model: final HuiMenu menu),
    )) {
      _face(menu.offset.z);
    }
    if (!run.act(sighting)) return false;
    if (sighting.remedy case SampleRemedy() || DocumentRemedy()) {
      if (run.sight[sighting.reading.id] case final Sighting now
          when now.state == SightState.shown) {
        see(now);
      }
    }
    draw();
    return true;
  }

  /// Looks to the first side on which nothing hides what opens [far] ahead.
  void _face(double far) {
    if (far < 1) return;
    final Eye eye = run.walk.eye;
    for (final double turn in _turns) {
      final Vector3 way = Eye(eye.place, yaw: eye.yaw + turn).forward;
      if (!_isOpen(eye.place, way, far)) continue;
      if (turn != 0) run.walk.stand(run.walk.feet, yaw: eye.yaw + turn);
      return run.lookAt(eye.place + way * far);
    }
  }

  static const List<double> _turns = <double>[
    0, 45, -45, 90, -90, 135, -135, 180, //
  ];

  /// The view widens to what a menu takes.
  bool _isOpen(Vector3 eyes, Vector3 way, double far) {
    for (double at = .5; at <= far; at += .5) {
      final double wide = .2 + at / far;
      final Vector3 middle = eyes + way * at;
      final Bounds3 room = Bounds3(
        middle - Vector3(wide, .5, wide),
        middle + Vector3(wide, .5, wide),
      );
      if (_solids(room).any(room.overlaps) ||
          (_models?.meadow?.solidsIn(room).any(room.overlaps) ?? false)) {
        return false;
      }
    }
    return true;
  }

  /// Where the document stands, or the first of whom or what carries it.
  Vector3? _placeOf(Sighting sighting) {
    if (sighting.place case final Vector3 place) return place;
    for (final MapEntry<String, WorldTarget> it in things.targets.entries) {
      if (it.value case DocumentTarget(:final DocumentReading reading)
          when reading.id == sighting.reading.id) {
        return switch (world.stage[it.key]) {
          final Figure figure => figure.place.translation,
          final WorldText text => text.place,
          _ => null,
        };
      }
    }
    return null;
  }

  // --- the list of documents -------------------------------------------------------------

  /// What became of each document, in words.
  List<SightRow> get rows => _rows;
  List<SightRow> _rows = const <SightRow>[];
  WorldSight? _listed;

  void _list() {
    if (identical(run.sight, _listed)) return;
    _listed = run.sight;
    final List<SightRow> next = <SightRow>[
      for (final Sighting it in run.sight.all)
        (
          id: it.reading.id,
          title: it.reading.document.title,
          state: it.state,
          reason: it.reason,
          remedy: it.remedy?.label,
        ),
    ];
    if (next.length == _rows.length &&
        next.indexed.every(((int, SightRow) it) => it.$2 == _rows[it.$1])) {
      return;
    }
    _rows = next;
  }
}

/// One document in the list of what the player sees.
typedef SightRow = ({
  String id,
  String title,
  SightState state,
  String reason,
  String? remedy,
});

/// Zoom of the camera beside the player, whose home is behind him.
final class _Beside implements StageCamera {
  const _Beside(this._play);

  final WorldPlay _play;

  WorldController get _world => _play.world;

  @override
  double get zoom => WorldPlay._away / _world.orbit.goalDistance;

  @override
  void zoomBy(double factor) => _world.zoomBy(factor);

  @override
  void reset() {
    _play._stepBack();
    _world.notify();
  }

  @override
  void addListener(void Function() listener) => _world.addListener(listener);

  @override
  void removeListener(void Function() listener) =>
      _world.removeListener(listener);
}
