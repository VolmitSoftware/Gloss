import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';
import 'package:block_stage/block_stage.dart' hide StageFrame;

import '../../l10n/hui_localizations.dart';
import '../../logic/number_value.dart';
import '../../logic/waypoint_dot.dart';
import '../../logic/world/waypoints.dart';
import '../../mc/scene/mc_math.dart';
import '../../model/gloss_doc.dart';
import '../../model/gloss_waypoint.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../stage/hud/hud_stage.dart';
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/parts/hotbar.dart';
import '../../stage/sample.dart';
import '../../stage/world_controller.dart';
import '../../stage/world_meadow.dart' show MeadowPlace;
import '../../state/editor_store.dart';
import '../../state/notifier.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../scoreboard/game_text.dart';
import 'waypoint_dots.dart';
import 'waypoint_styles.dart';

/// What only the waypoint asks of the sample.
abstract final class WaypointSample {
  /// Farther than anything else is seen, because the pictures of the game
  /// change up to 332 blocks.
  static const SampleNumber distance = SampleNumber(
    'distance',
    Words('Distance'),
    96,
    min: 1,
    max: 1000,
    unit: Words('blocks'),
  );

  static const List<SampleRow> rows = <SampleRow>[distance];
}

/// The locator bar of a player who looks to the waypoint, walks and turns.
/// From outside one sees where he and the waypoint are.
class WaypointStage extends StatefulWidget {
  const WaypointStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<WaypointStage> createState() => _WaypointStageState();
}

class _WaypointStageState extends State<WaypointStage> {
  PropertyContext get _part => widget.context;
  EditorStore get _store => _part.workspace.store;
  Sample get _sample => _part.session.sample;

  late final WorldController _world = WorldController(
    views: _store.worldCameras,
  )..asPlayer = true;

  /// What the client was told last.
  List<SeenWaypoint> _known = const <SeenWaypoint>[];
  (double, int, String?, bool)? _framed;

  double get _distance =>
      _sample.extra<double>(WorkspaceDocKind.waypoint, WaypointSample.distance);

  static const double _eyeHeight = 1.62;

  /// Straight ahead of a player at the spawn point.
  Vector3 get _place =>
      Vector3(MeadowPlace.spawn.x, 0, MeadowPlace.spawn.z - _distance);

  /// The client points at the middle of the block.
  Vector3 get _middle => _place + const Vector3(0, .5, 0);

  @override
  void initState() {
    _sample.addListener(_show);
    _show();
  }

  @override
  void didUpdateWidget(WaypointStage oldWidget) =>
      PageWindow.of(context).afterBuild(() {
        if (mounted) _show();
      });

  @override
  void dispose() {
    _sample.removeListener(_show);
    _world.dispose();
  }

  // --- the world ----------------------------------------------------------------

  void _show() {
    _frame();
    _world.show(_things());
  }

  void _frame() {
    final (double, int, String?, bool) next = (
      _distance,
      _sample.time,
      _part.workspace.workspace.activeId,
      _world.asPlayer,
    );
    if (next == _framed) return;
    final bool moved = _framed?.$1 != next.$1 || _framed?.$3 != next.$3;
    _framed = next;
    final Vector3 place = _place;
    final Vector3 feet = moved ? MeadowPlace.spawn : _world.walk.feet;
    final Vector3 eyes = feet + const Vector3(0, _eyeHeight, 0);
    final Eye look = moved ? Eye.towards(eyes, _middle) : _world.walk.eye;
    final Bounds3 mark = Bounds3(
      place - const Vector3(.5, 0, .5),
      place + const Vector3(.5, 1, .5),
    );
    _world
      ..showDocument(next.$3)
      ..sky = StageSky(dayTime: _sample.time.toDouble())
      ..home = WorldHome(
        _world.asPlayer ? mark : mark.union(_bodyAt(feet)),
        at: place,
        away: _distance,
      );
    _world.walk.stand(feet, yaw: look.yaw, pitch: look.pitch);
  }

  static Bounds3 _bodyAt(Vector3 feet) => Bounds3(
    feet - const Vector3(.3, 0, .3),
    feet + const Vector3(.3, 1.8, .3),
  );

  void _look(bool asPlayer) {
    setState(() => _world.asPlayer = asPlayer);
    _show();
  }

  void _turnTo() {
    final Eye eye = _world.walk.eye;
    final Eye look = Eye.towards(eye.place, _middle);
    _world.turnBy(
      (look.yaw - eye.yaw + 540) % 360 - 180,
      look.pitch - eye.pitch,
    );
  }

  /// The player and the place of the waypoint, which the game marks nowhere.
  List<StageThing> _things() {
    final GlossDoc? doc = _store.glossDoc;
    if (_world.asPlayer || doc is! GlossWaypointDoc) {
      return const <StageThing>[];
    }
    final Vector3 feet = _world.walk.feet, place = _place;
    final int line = 0xFF000000 | waypointColor(doc);
    return <StageThing>[
      Figure(
        'player',
        place: Matrix4.placed(feet, yaw: _world.walk.eye.yaw),
        parts: _world.models.body('player'),
        shadow: .5,
        pressable: false,
      ),
      StageLines.box(
        'place',
        Bounds3(
          place - const Vector3(.5, 0, .5),
          place + const Vector3(.5, 1, .5),
        ),
        colour: line,
        width: 3,
        seeThrough: true,
      ),
      if (doc.range > 0 && doc.range < _ringMost)
        StageLines(
          'range',
          ends: StageLines.endsOf(_ring(place, doc.range)),
          colour: line,
        ),
    ];
  }

  static const double _ringMost = 32;
  static const int _corners = 72;

  static List<Vector3> _ring(Vector3 middle, double radius) {
    Vector3 corner(int at) {
      final double turn = at / _corners * 2 * math.pi;
      return middle +
          Vector3(math.cos(turn) * radius, .02, math.sin(turn) * radius);
    }

    return <Vector3>[
      for (int at = 0; at < _corners; at++) ...<Vector3>[
        corner(at),
        corner(at + 1),
      ],
    ];
  }

  // --- the bar --------------------------------------------------------------------

  HudDrawing _draw(GameText text) {
    final GlossDoc? doc = _store.glossDoc;
    if (doc is! GlossWaypointDoc) return HudDrawing.unreadable;
    if (!text.shows(doc.show)) return HudDrawing.notShown;
    if (!text.shows(doc.audience)) {
      return HudDrawing.hidden(
        huiText('The viewer condition does not match this sample.'),
      );
    }
    if (!_world.asPlayer) {
      return HudDrawing((double _) => const HudState());
    }
    final Eye eye = _world.eye;
    final McVec3 at = McVec3(eye.place.x, eye.place.y, eye.place.z);
    final Vector3 middle = _middle;
    final SeenWaypoint seen = seenWaypoint(
      doc,
      _part,
      id: 'waypoint',
      place: McVec3(middle.x, middle.y, middle.z),
      eye: at,
    );
    _known = waypointChanges(_known, <SeenWaypoint>[seen]).$2;
    final WaypointDot dot = waypointWay(_known.single, eye);
    final HudState screen = HudState(
      hotbar: HudHotbar.of(
        _sample,
        dots: <HudDot>[
          waypointDot(
            doc,
            _known.single,
            eye,
            _part,
            id: 'waypoint',
            label: huiText('Look at the waypoint'),
            onPress: _turnTo,
          ),
        ],
      ),
    );
    String blocks(double count) => formatNumber(count.roundToDouble());
    return HudDrawing(
      (double _) => screen,
      caption: <String?>[
        huiText('{blocks} blocks away', <String, Object?>{
          'blocks': blocks((seen.place - at).length),
        }),
        if (dot.distance.isInfinite)
          huiText(
            'Only the direction beyond {blocks} blocks',
            <String, Object?>{'blocks': blocks(doc.range)},
          ),
        if (!WaypointStyles.of(_part.workspace).knows(doc.style))
          huiText('No entry is called "{name}"', <String, Object?>{
            'name': doc.style,
          }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => HudStage(
    part: _part,
    label: huiText('Waypoint in game'),
    draw: _draw,
    world: _world,
    crosshair: _world.asPlayer,
    on: <Listenable>[_world.looked, _sample],
    switches: <Widget>[
      WorkChoice<bool>(
        label: huiText('Camera'),
        value: _world.asPlayer,
        options: <WorkOption<bool>>[
          WorkOption<bool>(false, huiText('Orbit')),
          WorkOption<bool>(true, huiText('Player')),
        ],
        onChanged: _look,
      ),
    ],
  );
}
