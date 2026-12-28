import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../state/notifier.dart';
import 'slots.dart';
import 'world_meadow.dart';
import 'world_models.dart';

/// How somebody turned a camera, kept for the next time the document shows.
typedef WorldView = ({
  Vector3 target,
  double yaw,
  double pitch,
  double distance,
});

/// What a camera shows while nobody has turned it.
final class WorldHome {
  const WorldHome(
    this.bounds, {
    this.beside,
    this.side = 20,
    this.down = 8,
    this.below = 0,
    this.at = MeadowPlace.spawn,
    this.away,
    this.look,
  });

  /// The place where a player stands, for a stage with nothing on it.
  static const WorldHome empty = WorldHome(
    Bounds3(Vector3(0, 0, 0), Vector3(1, 1.8, 1)),
  );

  /// Everything the subject covers in the whole of its run.
  final Bounds3 bounds;

  /// A figure that stands beside it for its size. It counts as long as the
  /// subject stays large enough.
  final Bounds3? beside;

  /// Degrees to the east of straight before it, and down to it.
  final double side, down;

  /// What bars cover of the lower edge, in pixels of the page.
  final double below;

  /// Where a player stands who looks at it, for the view from his eyes: this
  /// many blocks to the south.
  final Vector3 at;

  /// How far that is. As far as he sees all of it for null.
  final double? away;

  /// What he looks at. The middle of the subject for null.
  final Vector3? look;

  /// How much of the free room the subject fills.
  static const double fill = .72;

  /// The figure beside it may take this share of its size.
  static const double _smallest = .6;
}

/// A drag that is not the camera's.
abstract interface class WorldHold {
  void move(StagePoint at);

  /// Without [keeps] everything becomes what it was before.
  void end({required bool keeps});
}

/// A world on a stage: the things in it, the light, the camera and the time.
/// The page draws it and tells what the last picture showed.
final class WorldController extends ChangeNotifier {
  WorldController({this.freeCamera = true, Map<String, WorldView>? views})
    : _views = views ?? <String, WorldView>{};

  /// False for a world behind something else: its camera does not move.
  final bool freeCamera;

  // --- what stands in it ------------------------------------------------------

  Stage _stage = Stage()..sky = const StageSky();
  Stage get stage => _stage;

  WorldModels _models = WorldModels.none;
  WorldModels get models => _models;

  /// Gives it the ground and the letters of the pack. What stands in it stays.
  void dress(WorldModels models) {
    if (identical(models, _models)) return;
    _models = models;
    final Stage next = Stage(font: models.font, particles: models.particles)
      ..sky = _stage.sky
      ..ground = models.meadow;
    _stage.things.forEach(next.put);
    _stage = next;
    _walk = null;
    notifyListeners();
  }

  StageSky get sky => _stage.sky!;
  set sky(StageSky value) {
    if (_sameSky(value, sky)) return;
    _stage.sky = value;
    notifyListeners();
  }

  static bool _sameSky(StageSky a, StageSky b) =>
      identical(a, b) ||
      a.dayTime == b.dayTime &&
          a.darkened == b.darkened &&
          a.nearFog == b.nearFog &&
          a.viewDistance == b.viewDistance;

  /// Puts exactly [things] into the world.
  void show(Iterable<StageThing> things) {
    final Set<String> keys = <String>{};
    bool changed = false;
    for (final StageThing thing in things) {
      assert(!keys.contains(thing.key), 'two things are called ${thing.key}');
      keys.add(thing.key);
      if (identical(_stage[thing.key], thing)) continue;
      _stage.put(thing);
      changed = true;
    }
    for (final StageThing thing in _stage.things.toList(growable: false)) {
      if (keys.contains(thing.key) || thing.key == _gridKey) continue;
      _stage.remove(thing.key);
      changed = true;
    }
    if (changed) notifyListeners();
  }

  static const String _gridKey = 'block-grid';

  /// Lines around every block of the ground.
  bool get grid => _stage[_gridKey] != null;
  set grid(bool value) {
    if (value == grid) return;
    value ? _stage.put(_lines) : _stage.remove(_gridKey);
    notifyListeners();
  }

  static final StageLines _lines = StageLines(
    _gridKey,
    ends: StageLines.endsOf(<Vector3>[
      for (double at = -16; at <= 16; at++) ...<Vector3>[
        Vector3(at, .004, -16),
        Vector3(at, .004, 16),
        Vector3(-16, .004, at),
        Vector3(16, .004, at),
      ],
    ]),
    colour: 0x80FFFFFF,
    width: 1,
  );

  // --- time ---------------------------------------------------------------------

  /// Runs while something moves by itself.
  final StageClock clock = StageClock(plays: false);

  /// The time of the stage in ticks. Null lets it stand.
  double Function()? time;

  set moves(bool value) {
    if (clock.plays == value) return;
    clock.plays = value;
    notifyListeners();
  }

  // --- the canvas -----------------------------------------------------------------

  double widthPx = 0, heightPx = 0;

  void resize(double width, double height) {
    if (width == widthPx && height == heightPx) return;
    widthPx = width;
    heightPx = height;
    _frame();
    notifyListeners();
  }

  /// Pictures drawn so far. A check reads it to see that rest costs nothing.
  int frames = 0;

  /// What the last picture showed.
  StageFrame? get seen => _seen;
  StageFrame? _seen;

  /// Whose view the last picture was.
  bool _seenByPlayer = false;
  set seen(StageFrame? frame) {
    final Eye? before = _seen?.eye;
    _seen = frame;
    _seenByPlayer = _asPlayer;
    final Eye? after = frame?.eye;
    if (after == null) return;
    if (before != null &&
        before.place == after.place &&
        before.yaw == after.yaw &&
        before.pitch == after.pitch) {
      return;
    }
    _looked.notifyListeners();
  }

  /// Tells when a picture was drawn from another place than the one before.
  Listenable get looked => _looked;
  final ChangeNotifier _looked = ChangeNotifier();

  // --- the pointer and the focus ----------------------------------------------------

  /// Hears of a press that did not become a drag.
  void Function(StagePoint at)? onPick;

  /// Asked with every press for somebody who takes a drag that begins there.
  WorldHold? Function(StagePoint at)? onHold;

  /// Where the pointer is while no button is down.
  StagePoint? get pointer => _pointer;
  StagePoint? _pointer;
  set pointer(StagePoint? at) {
    if (at == null && _pointer == null) return;
    _pointer = at;
    _pointed.notifyListeners();
  }

  /// Tells when the pointer moved while no button was down.
  Listenable get pointed => _pointed;
  final ChangeNotifier _pointed = ChangeNotifier();

  /// Asked for the shape of the pointer after every picture and every move.
  StageCursor Function()? cursor;

  /// What of it a screen reader says and the keyboard reaches.
  List<WorldMark> get marks => _marks;
  List<WorldMark> _marks = const <WorldMark>[];
  set marks(List<WorldMark> value) {
    if (value.length == _marks.length &&
        value.indexed.every(((int, WorldMark) it) => it.$2 == _marks[it.$1])) {
      return;
    }
    _marks = value;
    notifyListeners();
  }

  bool _webGlAvailable = true;

  /// False in a browser without WebGL 2. The things are flat pictures then.
  bool get webGlAvailable => _webGlAvailable;
  set webGlAvailable(bool value) {
    if (value == _webGlAvailable) return;
    _webGlAvailable = value;
    notifyListeners();
  }

  /// The picture of a figure in the catalogs, for a browser that draws no
  /// models. The view sets it.
  String? Function(Figure figure)? pictureOf;

  /// Asks for a picture after a change that the world cannot see.
  void notify() => notifyListeners();

  // --- the camera -----------------------------------------------------------------

  static const double closest = .75, furthest = 64;

  final OrbitRig orbit = OrbitRig(
    target: MeadowPlace.spawn + const Vector3(0, 1.62, 0),
    yaw: 180,
    pitch: 8,
    distance: 5,
    fieldOfView: 40,
    closest: closest,
    furthest: furthest,
    floor: .05,
  );
  WalkRig? _walk;

  /// What stands in his way in [area] beside the ground.
  Iterable<Bounds3> Function(Bounds3 area)? blocks;

  /// The player that walks through this world.
  WalkRig get walk => _walk ??= _standing();

  WalkRig _standing() {
    final WalkRig rig = WalkRig(
      feet: MeadowPlace.spawn,
      solids: (Bounds3 area) => <Bounds3>[
        ...?blocks?.call(area),
        ..._models.meadow?.solidsIn(area) ??
            const <Bounds3>[
              Bounds3(Vector3(-512, -1, -512), Vector3(512, 0, 512)),
            ],
      ],
      calm: calm,
    );
    _stand(rig);
    return rig;
  }

  bool _holds = false;

  /// Whether the player has to stay where he stands.
  bool get holds => _holds;
  set holds(bool value) {
    if (value == _holds) return;
    _holds = value;
    if (!value) return;
    // A step also ends a walk to a point.
    walk
      ..input = const WalkInput(forward: 1)
      ..input = WalkInput.none;
  }

  CameraRig get rig => _asPlayer ? walk : orbit;

  /// The eye with everything that glides at its goal.
  Eye get eye => switch (seen?.eye) {
    final Eye eye when _seenByPlayer == _asPlayer => eye,
    _ => rig.eye,
  };

  bool _asPlayer = false;

  /// Whether the view is the one of a player who stands there.
  bool get asPlayer => _asPlayer;
  set asPlayer(bool value) {
    if (value == _asPlayer) return;
    _asPlayer = value;
    notifyListeners();
  }

  bool _calm = false;

  /// Arrives at once, for people who asked for less motion.
  bool get calm => _calm;
  set calm(bool value) {
    _calm = value;
    orbit.calm = value;
    _walk?.calm = value;
  }

  WorldHome? _home;
  bool _turned = false, _arrived = false;
  double _homeDistance = 5;

  /// While nobody has turned the camera it goes along.
  set home(WorldHome value) {
    final WorldHome? before = _home;
    _home = value;
    // Another distance in the sample counts more than where he walked to.
    _frame(keeps: before?.at == value.at && before?.away == value.away);
    notifyListeners();
  }

  /// More than 1 is nearer than at home.
  double get zoom => _homeDistance / orbit.goalDistance;

  FreeRoom _room(WorldHome home) => FreeRoom(
    math.max(1, widthPx),
    math.max(1, heightPx),
    bottom: math.min(home.below, heightPx / 2),
  );

  static const double _air = 1 / WorldHome.fill;

  /// How far away [home] is seen from.
  double _distanceOf(WorldHome home, Iterable<Vector3> points) {
    final OrbitRig rig = OrbitRig(
      fieldOfView: orbit.fieldOfView,
      closest: closest,
      furthest: 4096,
      yaw: 180 - home.side,
      pitch: home.down,
    )..framePoints(points, _room(home), air: _air);
    return rig.goalDistance;
  }

  /// The subject, with the figure beside it when that leaves it large enough.
  Iterable<Vector3> _framed(WorldHome home) {
    final Iterable<Vector3> alone = home.bounds.corners;
    final Bounds3? beside = home.beside;
    if (beside == null) return alone;
    final List<Vector3> both = <Vector3>[...alone, ...beside.corners];
    final double share = _distanceOf(home, alone) / _distanceOf(home, both);
    return share >= WorldHome._smallest ? both : alone;
  }

  void _frame({bool keeps = true}) {
    final WorldHome? home = _home;
    if (home == null || widthPx <= 0 || heightPx <= 0) return;
    if (_walk case final WalkRig walk) _stand(walk, keeps: keeps);
    if (_turned) {
      _homeDistance = _distanceOf(home, _framed(home));
      return;
    }
    orbit
      ..flyTo(yaw: 180 - home.side, pitch: home.down)
      ..framePoints(_framed(home), _room(home), air: _air);
    _homeDistance = orbit.goalDistance;
    if (!_arrived) {
      _arrived = true;
      orbit.arrive();
    }
  }

  /// Where [_stand] put him, and whether somebody turned his head since.
  Vector3? _stood;
  bool _headTurned = false;

  bool _strayed(WalkRig rig) {
    final Vector3? stood = _stood;
    return stood != null &&
        (_headTurned ||
            rig.wanted != null ||
            !rig.input.idle ||
            rig.feet.x != stood.x ||
            rig.feet.z != stood.z);
  }

  /// A player stands as far before the subject as he sees all of it. Once he
  /// has walked or looked around he keeps his place.
  void _stand(WalkRig rig, {bool keeps = false}) {
    final WorldHome? home = _home;
    if (home == null || keeps && _strayed(rig)) return;
    final Vector3 size = home.bounds.size;
    final double tall = math.tan(rig.fieldOfView / 2 * math.pi / 180);
    final double wide = tall * math.max(1, widthPx) / math.max(1, heightPx);
    final double back =
        home.away ??
        math.max(
          2.5,
          _air * math.max(size.y / 2 / tall, size.x / 2 / wide) + size.z / 2,
        );
    final Vector3 feet = Vector3(home.at.x, 0, home.at.z + back);
    final Eye look = Eye.towards(
      feet + const Vector3(0, 1.62, 0),
      home.look ?? home.bounds.center,
    );
    rig.stand(feet, yaw: look.yaw, pitch: look.pitch.clamp(-30, 30));
    _stood = feet;
    _headTurned = false;
  }

  void turnBy(double yaw, double pitch) {
    if (_asPlayer) {
      walk.turnBy(yaw, pitch);
      _headTurned = true;
    } else {
      _turned = true;
      orbit.turnBy(yaw, pitch);
    }
    notifyListeners();
  }

  /// Moves the view with the pointer, in pixels of the page.
  void slideBy(double x, double y) {
    if (_asPlayer) return turnBy(x * .2, y * .2);
    _turned = true;
    final double tall = math.max(1, heightPx);
    orbit.slideBy(x / tall, y / tall);
    _keepNear();
    notifyListeners();
  }

  /// More than 1 goes nearer.
  void zoomBy(double factor) {
    if (_asPlayer) return;
    _turned = true;
    orbit.zoomBy(1 / factor);
    notifyListeners();
  }

  /// Flies [ahead] along the ground, to the [right] and [up], in blocks.
  void flyBy(double ahead, double right, double up) {
    _turned = true;
    final Eye level = Eye(Vector3.zero, yaw: orbit.goalYaw);
    orbit.carry(
      level.forward * ahead + level.right * right + Vector3(0, up, 0),
    );
    _keepNear();
    notifyListeners();
  }

  static const double _range = 32;

  void _keepNear() {
    final Vector3 goal = orbit.goal;
    final Vector3 kept = Vector3(
      goal.x.clamp(-_range, _range).toDouble(),
      goal.y.clamp(0, _range).toDouble(),
      goal.z.clamp(-_range, _range).toDouble(),
    );
    if (kept != goal) orbit.flyTo(target: kept);
  }

  void resetCamera() {
    _turned = false;
    _frame(keeps: false);
    notifyListeners();
  }

  // --- a camera for each document ---------------------------------------------------

  final Map<String, WorldView> _views;
  String? _documentId;

  /// Each document keeps the camera that somebody gave it.
  void showDocument(String? id) {
    if (id == _documentId) return;
    _keep();
    _documentId = id;
    final WorldView? kept = _views[id];
    _turned = kept != null;
    _arrived = false;
    if (kept != null) {
      orbit
        ..flyTo(
          target: kept.target,
          yaw: kept.yaw,
          pitch: kept.pitch,
          distance: kept.distance,
        )
        ..arrive();
    }
    _frame(keeps: false);
    notifyListeners();
  }

  void _keep() {
    final String? id = _documentId;
    if (id == null) return;
    if (_turned) {
      _views[id] = (
        target: orbit.goal,
        yaw: orbit.goalYaw,
        pitch: orbit.goalPitch,
        distance: orbit.goalDistance,
      );
    } else {
      _views.remove(id);
    }
  }

  @override
  void dispose() {
    _keep();
    _looked.dispose();
    _pointed.dispose();
    super.dispose();
  }
}
