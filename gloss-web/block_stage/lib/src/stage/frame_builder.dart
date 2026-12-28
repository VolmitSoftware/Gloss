import 'dart:math' as math;

import '../ground/ground.dart';
import '../math/matrix4.dart';
import '../math/spring.dart';
import '../math/vector3.dart';
import '../mesh/mesh.dart';
import '../particles/particle_field.dart';
import '../sky/stage_sky.dart';
import '../text/text_layout.dart';
import '../text/text_mesh.dart';
import 'beam_mesh.dart';
import 'draws.dart';
import 'placing.dart';
import 'shadows.dart';
import 'stage.dart';
import 'stage_frame.dart';
import 'things.dart';

/// Works out one picture from what stands on the stage.
final class FrameBuilder {
  FrameBuilder(this.frame);

  final StageFrame frame;
  final Map<String, ParticleBatch> _batches = <String, ParticleBatch>{};
  final List<(double, DrawnParticle)> _mixedParticles =
      <(double, DrawnParticle)>[];
  late final ShadowMesh _shadows = ShadowMesh(frame.stage, frame.eye.place);

  Vector3 get _eye => frame.eye.place;

  void build() {
    _addGround();
    for (final StageSlot slot in frame.stage.slots) {
      final StageThing thing = slot.thing;
      final Unseen? why = switch (thing) {
        Figure() => _addFigure(slot, thing),
        WorldText() => _addText(slot, thing),
        ParticleSource() => _addParticles(slot, thing),
        LightBeam() => _addBeam(thing),
        StageLines() => _addLines(thing),
      };
      if (why != null) frame.unseen[thing.key] = why;
    }
    frame.shadows = _shadows.build();
    _sort(frame.solids, nearFirst: true);
    _sort(frame.mixed);
    _sort(frame.through);
    _packParticles();
  }

  /// Quicker in a page than compareTo, which looks for -0 and NaN.
  static int _further(double a, double b) => a > b ? -1 : (a < b ? 1 : 0);

  /// Equal ones stay in the order in which they came.
  static void _sort(List<MeshDraw> draws, {bool nearFirst = false}) {
    final List<(int, MeshDraw)> all = draws.indexed.toList()
      ..sort(((int, MeshDraw) a, (int, MeshDraw) b) {
        final int far = _further(a.$2.distance, b.$2.distance);
        if (far != 0) return nearFirst ? -far : far;
        final int order = a.$2.order.compareTo(b.$2.order);
        return order != 0 ? order : a.$1.compareTo(b.$1);
      });
    for (final (int at, (int _, MeshDraw draw)) in all.indexed) {
      draws[at] = draw;
    }
  }

  void _moves([double ticks = 0]) =>
      frame.changesIn = math.min(frame.changesIn, ticks);

  bool _tooFar(StageThing thing, double distance) {
    final double? range = thing.range;
    return range != null && distance > range;
  }

  void _addGround() {
    final Ground? ground = frame.stage.ground;
    if (ground == null) return;
    final double end = (frame.sky?.viewDistance ?? 512) + 16;
    for (final GroundPart part in ground.parts) {
      if (part.bounds.center.distanceTo(_eye) > end) continue;
      if (frame.space.sees(part.bounds)) frame.ground.add(part);
    }
    frame.ground.sort(
      (GroundPart a, GroundPart b) => a.bounds.center
          .distanceTo(_eye)
          .compareTo(b.bounds.center.distanceTo(_eye)),
    );
  }

  Unseen? _addFigure(StageSlot slot, Figure figure) {
    final bool bare =
        figure.parts.isEmpty &&
        figure.flames == null &&
        figure.press == null &&
        figure.shadow <= 0;
    if (bare || figure.opacity <= 0) return Unseen.empty;
    final Matrix4 place = placeFigure(figure, frame.eye);
    Bounds3 bounds = boundsOfFigure(figure, place);
    final double distance = bounds.center.distanceTo(_eye);
    if (_tooFar(figure, distance)) return Unseen.tooFar;
    final StageLight light =
        figure.light ??
        lightAt(
          frame.stage,
          Vector3(
            bounds.center.x,
            lerpDouble(bounds.min.y, bounds.max.y, 0.85),
            bounds.center.z,
          ),
        );
    if (figure.shadow > 0) _shadows.add(figure);
    final Flames? flames = figure.flames;
    MeshDraw? fire;
    if (flames != null) {
      final Matrix4 around = placeFlames(figure, frame.eye);
      final Mesh mesh = slot.flamesOf(flames);
      bounds = bounds.union(around.applyBounds(mesh.bounds));
      fire = MeshDraw(
        meshes: <Mesh>[mesh],
        matrices: <Matrix4>[around],
        texture: 'fire',
        distance: distance,
        light: StageLight(light.sky, 15),
        sides: false,
      );
    }
    if (!frame.space.sees(bounds)) return Unseen.outOfView;
    if (fire != null) frame.solids.add(fire);
    int from = 0;
    final List<FigurePart> parts = figure.parts;
    for (int i = 1; from < parts.length; i++) {
      final bool ends =
          i == parts.length ||
          i - from == MeshDraw.most ||
          !_together(parts[from], parts[i]);
      if (!ends) continue;
      final MeshDraw draw = _drawOf(
        figure,
        place,
        parts.sublist(from, i),
        light,
        distance,
      );
      (draw.mixed ? frame.mixed : frame.solids).add(draw);
      if (draw.glint != Glint.none) _moves();
      from = i;
    }
    frame.note(
      Drawn(
        key: figure.key,
        kind: DrawnKind.figure,
        place: figure.place.translation,
        size: bounds.size,
        distance: distance,
        colour: parts.firstOrNull?.tint ?? 0xFFFFFFFF,
        opacity: figure.opacity,
        light: light,
        corners: frame.space.frameOf(bounds),
        glow: figure.glow,
        burns: flames != null,
        parts: <String>[for (final FigurePart part in parts) part.name],
      ),
    );
    return null;
  }

  static bool _together(FigurePart a, FigurePart b) =>
      a.texture == b.texture &&
      a.tint == b.tint &&
      a.surface == b.surface &&
      a.shading == b.shading &&
      a.glint == b.glint &&
      a.bright == b.bright &&
      a.outlined == b.outlined;

  static MeshDraw _drawOf(
    Figure figure,
    Matrix4 place,
    List<FigurePart> parts,
    StageLight light,
    double distance,
  ) {
    final FigurePart first = parts.first;
    final int alpha = ((first.tint >>> 24) * figure.opacity).round();
    return MeshDraw(
      meshes: <Mesh>[for (final FigurePart part in parts) part.mesh],
      matrices: <Matrix4>[
        for (final FigurePart part in parts) place * part.matrix,
      ],
      texture: first.texture,
      distance: distance,
      light: first.bright ? StageLight.full : light,
      sides: first.shading == Shading.sides,
      tint: alpha << 24 | (first.tint & 0xFFFFFF),
      hurt: figure.hurt,
      glint: first.glint,
      mixed: first.surface == Surface.mixed || alpha < 255,
      glow: first.outlined ? figure.glow : null,
    );
  }

  Unseen? _addText(StageSlot slot, WorldText text) {
    final double distance = text.place.distanceTo(_eye);
    if (_tooFar(text, distance)) return Unseen.tooFar;
    final TextLayout layout = slot.layoutOf(text);
    if (layout.width == 0 && text.plate >>> 24 == 0) return Unseen.empty;
    final Matrix4 matrix = placeText(text, frame.eye);
    if (!faces(matrix, frame.eye)) return Unseen.turnedAway;
    final List<Vector3> plate = <Vector3>[
      for (final Vector3 corner in plateCorners(text, layout))
        matrix.apply(corner),
    ];
    if (!frame.space.sees(Bounds3.around(plate))) return Unseen.outOfView;
    final StageLight light = text.seeThrough
        ? StageLight.full
        : text.light ?? lightAt(frame.stage, text.place);
    final double apart = (text.anchor ?? text.place).distanceTo(_eye);
    final Map<String, Mesh> letters = slot.lettersOf(text, frame.time);
    MeshDraw draw(
      MapEntry<String, Mesh> sheet, {
      required StageLight light,
      double ink = 1,
      bool plate = true,
      bool through = false,
    }) => MeshDraw(
      meshes: <Mesh>[sheet.value],
      matrices: <Matrix4>[matrix],
      texture: sheet.key,
      distance: apart,
      order: text.order,
      light: light,
      // The client leaves out letters that are fainter than a tenth.
      ink: ink * text.opacity < 0.1 ? 0 : ink * text.opacity,
      plate: plate,
      mixed: true,
      through: through,
    );
    for (final MapEntry<String, Mesh> sheet in letters.entries) {
      if (text.seeThrough) {
        frame.through.add(draw(sheet, light: light, through: true));
      } else if (!text.tag) {
        frame.mixed.add(draw(sheet, light: light));
      } else if (text.sneaks) {
        frame.mixed.add(draw(sheet, light: light, ink: 0.5));
      } else {
        // The bright letters are hidden by walls, the plate and a pale copy not.
        final StageLight lit = StageLight(light.sky, math.max(light.block, 2));
        frame.mixed.add(draw(sheet, light: lit, plate: false));
        frame.through.add(
          draw(sheet, light: StageLight.full, ink: 0.5, through: true),
        );
      }
    }
    if (layout.obfuscated) _moves();
    final double width = plate[0].distanceTo(plate[1]);
    frame.note(
      Drawn(
        key: text.key,
        kind: DrawnKind.text,
        place: text.place,
        size: Vector3(width, plate[0].distanceTo(plate[3]), 0),
        distance: distance,
        colour:
            text.rows
                .expand((List<TextRun> row) => row)
                .map((TextRun run) => run.colour)
                .firstOrNull ??
            0xFFFFFFFF,
        opacity: text.opacity,
        light: light,
        corners: frame.space.locateAll(plate),
        text: <String>[for (final TextRow row in layout.rows) row.text]
            .join('\n'),
        plate: text.plate,
      ),
    );
    return null;
  }

  Unseen? _addParticles(StageSlot slot, ParticleSource source) {
    final ParticleField field = slot.fieldOf(source);
    int count = 0;
    double most = 0;
    Vector3 sum = Vector3.zero;
    DrawnParticle? first;
    Bounds3? all;
    bool far = false;
    final StageLight? own = source.light;
    for (final DrawnParticle particle in field.at(
      frame.time,
      (Vector3 place) => own ?? lightAt(frame.stage, place),
    )) {
      final double distance = particle.place.distanceTo(_eye);
      if (_tooFar(source, distance)) {
        far = true;
        continue;
      }
      final Vector3 reach = Vector3(
        particle.size,
        particle.size,
        particle.size,
      );
      final Bounds3 bounds = Bounds3(
        particle.place - reach,
        particle.place + reach,
      );
      all = all == null ? bounds : all.union(bounds);
      count++;
      sum += particle.place;
      most = math.max(most, particle.size);
      first ??= particle;
      if (particle.blends) {
        _mixedParticles.add((distance, particle));
      } else {
        _batches
            .putIfAbsent(
              particle.texture,
              () => ParticleBatch(particle.texture, blends: false),
            )
            .add(particle);
      }
    }
    if (field.count > 0 || frame.time < source.until) _moves();
    if (first == null || all == null) return far ? Unseen.tooFar : Unseen.empty;
    final Vector3 middle = sum * (1 / count);
    frame.note(
      Drawn(
        key: source.key,
        kind: DrawnKind.particles,
        place: middle,
        size: all.size,
        distance: middle.distanceTo(_eye),
        colour: first.colour,
        opacity: 1,
        light: first.light,
        corners: frame.space.frameOf(all),
        count: count,
      ),
    );
    return null;
  }

  /// Those that mix come in the order of the other things that mix, so that a
  /// text hides what is behind it and not what is in front.
  void _packParticles() {
    frame.particles.addAll(_batches.values);
    _mixedParticles.sort(
      ((double, DrawnParticle) a, (double, DrawnParticle) b) =>
          _further(a.$1, b.$1),
    );
    ParticleBatch? batch;
    int next = 0;
    for (final (double distance, DrawnParticle particle) in _mixedParticles) {
      final int before = next;
      while (next < frame.mixed.length &&
          frame.mixed[next].distance > distance) {
        next++;
      }
      if (batch == null ||
          next != before ||
          batch.texture != particle.texture) {
        batch = ParticleBatch(
          particle.texture,
          blends: true,
          distance: distance,
        );
        frame.particles.add(batch);
      }
      batch.add(particle);
    }
  }

  Unseen? _addBeam(LightBeam beam) {
    final Bounds3 bounds = boundsOfBeam(beam);
    final Vector3 level = Vector3(beam.foot.x, _eye.y, beam.foot.z);
    final double distance = level.distanceTo(_eye);
    if (_tooFar(beam, distance)) return Unseen.tooFar;
    if (!frame.space.sees(bounds)) return Unseen.outOfView;
    for (final MeshDraw draw in beamDraws(beam, frame.time, distance)) {
      (draw.mixed ? frame.mixed : frame.solids).add(draw);
    }
    _moves();
    frame.note(
      Drawn(
        key: beam.key,
        kind: DrawnKind.beam,
        place: beam.foot,
        size: bounds.size,
        distance: distance,
        colour: beam.colour,
        opacity: 1,
        light: StageLight.full,
        corners: frame.space.frameOf(bounds),
      ),
    );
    return null;
  }

  Unseen? _addLines(StageLines lines) {
    if (lines.ends.isEmpty) return Unseen.empty;
    final Bounds3 bounds = Bounds3.around(<Vector3>[
      for (int i = 0; i < lines.ends.length; i += 3)
        Vector3(lines.ends[i], lines.ends[i + 1], lines.ends[i + 2]),
    ]);
    final double distance = bounds.center.distanceTo(_eye);
    if (_tooFar(lines, distance)) return Unseen.tooFar;
    if (!frame.space.sees(bounds)) return Unseen.outOfView;
    frame.lines.add(
      LineDraw(
        lines.ends,
        lines.colour,
        lines.width,
        through: lines.seeThrough,
      ),
    );
    frame.note(
      Drawn(
        key: lines.key,
        kind: DrawnKind.lines,
        place: bounds.center,
        size: bounds.size,
        distance: distance,
        colour: lines.colour,
        opacity: (lines.colour >>> 24) / 255,
        light: StageLight.full,
        corners: frame.space.frameOf(bounds),
        count: lines.ends.length ~/ 6,
      ),
    );
    return null;
  }
}

/// Blocks a letter of the size of the font covers at a distance, in pixels of a
/// canvas; below 5 nobody can read it.
double letterHeightAt(StageFrame frame, double distance, [double scale = 1]) {
  final double tall = frame.eye.tallAt(distance);
  return 8 * fontPixel * scale / tall * frame.height;
}
