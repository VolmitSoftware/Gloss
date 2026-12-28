import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../mc/rigs/mc_poses.dart' show McWalk;
import '../../stage/ground_walk.dart';
import '../../stage/playback.dart' show millisecondsPerTick;
import '../../stage/stage_situation.dart';
import '../../stage/world_creature.dart';
import 'menu_run.dart';
import 'menu_things.dart';

/// The player who has a menu before him.
///
/// From his own eyes he goes where somebody steers him. In the picture of the
/// other camera he looks once at the first component that takes a press, and
/// walks to and fro before a menu that follows him, until somebody else points
/// at something.
final class MenuPlayer {
  MenuPlayer({this.from = start});

  static const MenuViewer start = (feet: Vector3(.5, 0, 3.5), yaw: 180);
  static const double eyes = 1.62;

  /// Where he stood at first.
  final MenuViewer from;

  /// Where he is, and where he was when the menu opened.
  MenuViewer get stands => _stands;
  late MenuViewer _stands = from;
  late MenuViewer opened = from;

  /// When he last took a step from his own eyes, in milliseconds.
  int _stepped = -1000;

  int? _ms;

  /// Ticks since the menu opened, and whether somebody took over since.
  double _open = 0;
  bool _isSteered = false;

  /// Ticks and steps of his way before a menu that follows him.
  double _way = 0, _steps = 0, _swing = 0;

  static const double _waits = 30, _turns = 4, _looks = 24, _thinks = 10;
  static const double _ends = _waits + _turns + _looks + _turns;

  /// The menu opened anew where he stands.
  void begin() {
    opened = _stands;
    _open = _way = _steps = _swing = 0;
    _isSteered = false;
  }

  void steer() => _isSteered = true;

  /// The component that he looks at instead of the first one. Its time also
  /// passes when somebody goes on tick by tick.
  String? seeks;

  /// Whether he has looked at it long enough to press it.
  bool get hasFound => seeks != null && _open >= _waits + _turns + _thinks;

  /// Walks over the ground to [to] and looks at [middle] there.
  void goTo(Vector3 to, Vector3 middle, StageSituation now) {
    _isSteered = true;
    final double tick = now.ms / millisecondsPerTick;
    _sent = GroundWalk(_stands.feet).sent(tick, to);
    _middle = middle;
  }

  GroundWalk? _sent;
  Vector3 _middle = Vector3.zero;
  McWalk? _stride;

  /// The next step of the way that he was sent.
  void _follow(GroundWalk way, double tick) {
    final GroundStep step = way.at(tick);
    final bool isThere = tick >= way.ends;
    _stride = isThere ? null : step.walk;
    _stands = (
      feet: step.feet,
      yaw: isThere ? Eye.towards(step.feet, _middle).yaw : step.yaw,
    );
    if (isThere) _sent = null;
  }

  /// Lets the time since the last call pass. A menu that [follows] makes him
  /// walk.
  void pass(StageSituation now, {required bool follows}) {
    final double ticks = switch (_ms) {
      final int before when now.plays || seeks != null => math.max(
        0,
        math.min((now.ms - before) / millisecondsPerTick, 20),
      ),
      _ => 0,
    };
    _ms = now.ms;
    _open += ticks;
    if (now.asPlayer) {
      final Vector3 feet = now.eye.place - const Vector3(0, eyes, 0);
      if (feet.distanceTo(_stands.feet) > 1e-3) _stepped = now.ms;
      _stands = (feet: feet, yaw: now.eye.yaw);
      _isSteered = true;
      _sent = null;
      _stride = null;
      return;
    }
    if (_sent case final GroundWalk way) {
      walks = false;
      _swing = 0;
      return _follow(way, now.ms / millisecondsPerTick);
    }
    if (now.aim != null) _isSteered = true;
    walks = follows && now.aim == null && (_isSteered || _open >= _ends);
    if (!walks) {
      _swing = 0;
      return;
    }
    if (ticks == 0) return;
    _way += ticks;
    final double speed = (_half * _quick * math.cos(_way * _quick)).abs();
    _swing = math.min(1, speed * 4);
    _steps += _swing * ticks;
    final double turn =
        _half * math.sin(_way * _quick) / _around / math.pi * 180;
    final Vector3 middle = opened.feet + _ahead(opened.yaw) * _around;
    final double yaw = opened.yaw + turn;
    _stands = (feet: middle - _ahead(yaw) * _around, yaw: yaw);
  }

  /// Half of the blocks that he goes, how quickly, and how far away from the
  /// middle of his way.
  static const double _half = 2, _quick = .04, _around = 6;

  static Vector3 _ahead(double yaw) => Eye(Vector3.zero, yaw: yaw).forward;

  bool walks = false;

  /// Whether he is on a way that he was sent.
  bool get goes => _sent != null;

  /// Whether he takes steps from his own eyes.
  bool stepsAt(int ms) => ms - _stepped < 500;

  /// Whether he looks at something by himself at some time from now on.
  bool get glances => (seeks != null || !_isSteered) && _open < _ends;

  Vector3 get _eyes => _stands.feet + const Vector3(0, eyes, 0);

  /// Where he looks by himself: from [middle] to what he [seeks], or to the
  /// first of [parts] that takes a press, and back. Null while he does not.
  Ray3? glance(Iterable<MenuPart> parts, Vector3 middle) {
    if (!glances || _open < _waits) return null;
    final MenuPart? first = parts
        .where(
          (MenuPart part) =>
              part.takes && (seeks == null || part.item.authoringId == seeks),
        )
        .firstOrNull;
    if (first == null) return null;
    final double since = _open - _waits;
    final double share = math.min(
      1,
      math.min(since, _turns * 2 + _looks - since) / _turns,
    );
    final Vector3 at = middle.lerp(first.plane.center, math.max(0, share));
    return Ray3(_eyes, (at - _eyes).normalized);
  }

  /// Him in the picture, looking at [at].
  Figure figure(String key, StageSituation now, Vector3 at) {
    final Eye look = Eye.towards(_eyes, at);
    double turn = (look.yaw - _stands.yaw) % 360;
    if (turn > 180) turn -= 360;
    return creatureFigure(
      key,
      'player',
      now,
      feet: _stands.feet,
      yaw: _stands.yaw,
      headYaw: turn.clamp(-60, 60).toDouble(),
      headPitch: look.pitch.clamp(-60, 60).toDouble(),
      walk: _stride ?? (_swing > 0 ? McWalk(_steps, _swing) : null),
      pressable: false,
    );
  }

  Vector3 get eye => _eyes;

  /// What of him belongs into the picture. His legs may be outside.
  Bounds3 get bounds => Bounds3(
    _stands.feet + const Vector3(-.3, .8, -.3),
    _stands.feet + const Vector3(.3, 1.8, .3),
  );
}
