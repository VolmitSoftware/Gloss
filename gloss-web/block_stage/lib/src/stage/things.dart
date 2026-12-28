import 'dart:typed_data';

import '../math/matrix4.dart';
import '../math/vector3.dart';
import '../mesh/mesh.dart';
import '../particles/particle.dart';
import '../sky/stage_sky.dart';
import '../text/text_layout.dart';

/// Anything on a stage. The key says which one it is.
sealed class StageThing {
  const StageThing(this.key, {this.range, this.light});

  final String key;

  /// Blocks from the eye after which it is gone.
  final double? range;

  /// Null takes the light of the ground where it stands.
  final StageLight? light;
}

enum Shading {
  /// Lit from two sides on its real surfaces, as the client lights figures,
  /// items and block displays.
  sides,

  /// Only the shade its mesh brings along, as blocks in the ground.
  baked,
}

enum Glint { none, item, figure, armour }

enum Surface {
  /// Holes are cut out.
  cut,

  /// Mixes with what is behind it.
  mixed,
}

/// A mesh of a figure that moves as one.
final class FigurePart {
  const FigurePart(
    this.name, {
    required this.mesh,
    required this.texture,
    required this.matrix,
    this.tint = 0xFFFFFFFF,
    this.surface = Surface.cut,
    this.shading = Shading.sides,
    this.glint = Glint.none,
    this.bright = false,
    this.outlined = true,
  });

  final String name;
  final Mesh mesh;
  final String texture;

  /// Its place inside the figure.
  final Matrix4 matrix;

  final int tint;
  final Surface surface;
  final Shading shading;
  final Glint glint;

  /// Full light, as eyes that glow in the dark.
  final bool bright;

  /// Counts for the outline of a figure that glows.
  final bool outlined;
}

/// Fire around a body, as big as its hit box asks for.
final class Flames {
  const Flames(this.width, this.height);

  final double width;
  final double height;
}

final class Figure extends StageThing {
  const Figure(
    super.key, {
    required this.place,
    this.parts = const <FigurePart>[],
    this.billboard = Billboard.fixed,
    this.flames,
    this.press,
    this.opacity = 1,
    this.hurt = false,
    this.glow,
    this.shadow = 0,
    this.shadowStrength = 1,
    this.pressable = true,
    super.range,
    super.light,
  });

  /// Where it stands and how it is turned.
  final Matrix4 place;
  final List<FigurePart> parts;

  /// Turns it to the eye about its place; the matrices of the parts are kept.
  final Billboard billboard;

  final Flames? flames;

  /// What a ray has to meet instead of the meshes, in the space of [place].
  final Bounds3? press;
  final double opacity;

  /// Red, as the client tints what was just hit.
  final bool hurt;

  /// Colour of the outline that shows through walls.
  final int? glow;

  /// Radius of the round shadow, 0 for none.
  final double shadow;
  final double shadowStrength;

  final bool pressable;
}

enum Billboard {
  /// Stays as it is turned.
  fixed,

  /// Turns about the vertical to face the eye.
  vertical,

  /// Tips to face the eye.
  horizontal,

  /// Always faces the eye.
  center,
}

/// Text of the game font in the world.
final class WorldText extends StageThing {
  const WorldText(
    super.key, {
    required this.place,
    required this.rows,
    this.billboard = Billboard.fixed,
    this.yaw = 0,
    this.pitch = 0,
    this.transform,
    this.align = TextAlign.center,
    this.lineWidth = 200,
    this.plate = defaultPlate,
    this.shadow = false,
    this.seeThrough = false,
    this.opacity = 1,
    this.pressable = true,
    this.anchor,
    this.order = 0,
    super.range,
    super.light,
  }) : tag = false,
       sneaks = false;

  /// The name over a figure. It shows faintly through walls and for 64 blocks;
  /// a figure that sneaks has a pale one for 32 blocks that walls hide.
  const WorldText.nameTag(
    super.key, {
    required this.place,
    required this.rows,
    this.sneaks = false,
    this.opacity = 1,
    this.pressable = true,
    this.transform,
    double? range,
    super.light,
  }) : billboard = Billboard.center,
       yaw = 0,
       pitch = 0,
       align = TextAlign.center,
       lineWidth = double.infinity,
       plate = 0x3F000000,
       shadow = false,
       seeThrough = false,
       anchor = null,
       order = 0,
       tag = true,
       super(range: range ?? (sneaks ? 32 : 64));

  /// A quarter black, what a text display has behind it by default.
  static const int defaultPlate = 0x40000000;

  /// The middle of its lower edge; for a name tag the middle of the upper one.
  final Vector3 place;
  final List<List<TextRun>> rows;
  final Billboard billboard;
  final double yaw;
  final double pitch;

  /// The transformation of a display entity.
  final Matrix4? transform;
  final TextAlign align;

  /// Pixels of the font after which a line breaks.
  final double lineWidth;
  final int plate;
  final bool shadow;

  /// Drawn over everything in front of it, without light and fog.
  final bool seeThrough;

  /// Texts that mix or show through are drawn from far to near. Those with the
  /// same [anchor] are drawn together, the lower [order] first: a box before
  /// the letters on it.
  final Vector3? anchor;
  final int order;

  /// Of the letters; the plate has its own.
  final double opacity;
  final bool pressable;
  final bool tag;
  final bool sneaks;

  String get text => <String>[
    for (final List<TextRun> row in rows)
      <String>[for (final TextRun run in row) run.text].join(),
  ].join('\n');

  /// Whether the letters of [other] can be used again.
  bool sameLetters(WorldText other) {
    if (identical(rows, other.rows) && _sameSetting(other)) return true;
    if (rows.length != other.rows.length || !_sameSetting(other)) return false;
    for (int i = 0; i < rows.length; i++) {
      final List<TextRun> a = rows[i], b = other.rows[i];
      if (a.length != b.length) return false;
      for (int j = 0; j < a.length; j++) {
        if (a[j] != b[j]) return false;
      }
    }
    return true;
  }

  bool _sameSetting(WorldText other) =>
      align == other.align &&
      lineWidth == other.lineWidth &&
      plate == other.plate &&
      shadow == other.shadow &&
      tag == other.tag;
}

/// Particles of one type that keep coming.
///
/// [births] gives the particles that start in a tick. It has to give the same
/// ones each time it is asked for the same tick.
final class ParticleSource extends StageThing {
  const ParticleSource(
    super.key, {
    required this.type,
    required this.births,
    this.look = const ParticleLook(),
    this.seed = 0,
    this.until = double.infinity,
    super.range,
    super.light,
  });

  final String type;
  final ParticleLook look;
  final List<ParticleBirth> Function(int tick) births;
  final int seed;

  /// Tick after which nothing starts any more.
  final double until;
}

/// The beam of a beacon.
final class LightBeam extends StageThing {
  const LightBeam(
    super.key, {
    required this.foot,
    required this.height,
    this.colour = 0xFFFFFFFF,
    this.core = 0.2,
    this.hull = 0.25,
    super.range,
  });

  /// The middle of its lower end.
  final Vector3 foot;
  final double height;
  final int colour;

  /// Half the diagonal of the solid core and half a side of the pale hull.
  final double core;
  final double hull;
}

/// Lines that keep their width on the screen.
final class StageLines extends StageThing {
  const StageLines(
    super.key, {
    required this.ends,
    this.colour = 0xFFFFFFFF,
    this.width = 2,
    this.seeThrough = false,
    super.range,
  });

  /// The twelve edges of [box].
  factory StageLines.box(
    String key,
    Bounds3 box, {
    int colour = 0xFFFFFFFF,
    double width = 2,
    bool seeThrough = false,
  }) {
    final List<Vector3> c = box.corners.toList();
    const List<int> edges = <int>[
      0, 1, 2, 3, 4, 5, 6, 7, 0, 2, 1, 3, //
      4, 6, 5, 7, 0, 4, 1, 5, 2, 6, 3, 7,
    ];
    return StageLines(
      key,
      ends: endsOf(<Vector3>[for (final int i in edges) c[i]]),
      colour: colour,
      width: width,
      seeThrough: seeThrough,
    );
  }

  /// One line through all [points].
  factory StageLines.path(
    String key,
    List<Vector3> points, {
    int colour = 0xFFFFFFFF,
    double width = 2,
    bool seeThrough = false,
  }) => StageLines(
    key,
    ends: endsOf(<Vector3>[
      for (int i = 1; i < points.length; i++) ...<Vector3>[
        points[i - 1],
        points[i],
      ],
    ]),
    colour: colour,
    width: width,
    seeThrough: seeThrough,
  );

  /// Two places for each line, three numbers for each place.
  final Float32List ends;
  final int colour;

  /// In pixels of the page.
  final double width;
  final bool seeThrough;

  static Float32List endsOf(List<Vector3> places) {
    final Float32List out = Float32List(places.length * 3);
    for (int i = 0; i < places.length; i++) {
      out[i * 3] = places[i].x;
      out[i * 3 + 1] = places[i].y;
      out[i * 3 + 2] = places[i].z;
    }
    return out;
  }
}
