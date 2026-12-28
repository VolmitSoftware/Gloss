import '../camera/eye.dart';
import '../ground/ground.dart';
import '../math/matrix4.dart';
import '../math/vector3.dart';
import '../mesh/mesh.dart';
import '../particles/particle_field.dart';
import '../sky/stage_sky.dart';
import 'draws.dart';
import 'frame_builder.dart';
import 'picking.dart';
import 'stage.dart';
import 'view_space.dart';

/// Everything one picture shows, worked out and ready to be drawn.
final class StageFrame {
  StageFrame.empty({
    required this.stage,
    required this.eye,
    required this.time,
    required this.width,
    required this.height,
  }) : space = ViewSpace(
         eye.projection(width / height) * eye.view,
         width,
         height,
       ),
       sky = stage.sky?.seenAlong(eye.forward),
       lights = (stage.sky ?? const StageSky()).seenAlong(eye.forward).lights;

  /// [time] is in ticks, [width] and [height] in pixels of the page.
  factory StageFrame.of(
    Stage stage, {
    required Eye eye,
    required double time,
    required double width,
    required double height,
  }) {
    final StageFrame frame = StageFrame.empty(
      stage: stage,
      eye: eye,
      time: time,
      width: width,
      height: height,
    );
    FrameBuilder(frame).build();
    return frame;
  }

  final Stage stage;
  final Eye eye;
  final double time;
  final double width;
  final double height;
  final ViewSpace space;

  /// Null when the stage has no sky.
  final SkyPicture? sky;
  final LightTable lights;

  /// Things that cover, near ones first.
  final List<MeshDraw> solids = <MeshDraw>[];

  /// Things that mix with what is behind them, far ones first.
  final List<MeshDraw> mixed = <MeshDraw>[];

  /// Seen through everything, after all others.
  final List<MeshDraw> through = <MeshDraw>[];
  final List<GroundPart> ground = <GroundPart>[];
  final List<ParticleBatch> particles = <ParticleBatch>[];
  final List<LineDraw> lines = <LineDraw>[];

  /// The round shadows of all figures, or null.
  Mesh? shadows;

  final Map<String, Drawn> _drawn = <String, Drawn>{};
  final Map<String, Unseen> unseen = <String, Unseen>{};

  /// Ticks until the picture is another one with nobody touching the stage: 0
  /// for steady movement, infinite when all stands still.
  double changesIn = double.infinity;

  Iterable<Drawn> get drawn => _drawn.values;

  /// What the picture shows of a thing, or null when it is not in it.
  Drawn? find(String key) => _drawn[key];

  void note(Drawn drawn) => _drawn[drawn.key] = drawn;

  bool get glows => solids.followedBy(mixed).any(_glows);

  static bool _glows(MeshDraw draw) => draw.glow != null;

  /// The nearest thing under a place on the canvas.
  StageHit? pick(double x, double y) =>
      Picker(stage, eye, time).along(eye.rayThrough(x, y, width, height));

  Matrix4 get matrix => space.matrix;

  ScreenPoint? locate(Vector3 place) => space.locate(place);
}
