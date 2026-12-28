import '../camera/eye.dart';
import '../ground/ground.dart';
import '../math/matrix4.dart';
import '../math/vector3.dart';
import '../text/text_layout.dart';
import '../text/text_mesh.dart';
import 'placing.dart';
import 'stage.dart';
import 'things.dart';

/// What a ray meets first.
final class StageHit {
  const StageHit({
    required this.key,
    required this.distance,
    required this.point,
    this.part = '',
    this.row,
    this.column,
    this.block,
  });

  /// Empty for the ground.
  final String key;

  /// The part of a figure.
  final String part;

  /// In blocks from the eye.
  final double distance;
  final Vector3 point;

  /// Row of a text and letter in it; the letter is null between letters.
  final int? row;
  final int? column;

  /// The block of the ground.
  final BlockHit? block;
}

final class Picker {
  const Picker(this.stage, this.eye, this.time);

  final Stage stage;
  final Eye eye;
  final double time;

  StageHit? along(Ray3 ray) {
    StageHit? nearest = _ground(ray);
    StageHit? above;
    for (final StageSlot slot in stage.slots) {
      final StageThing thing = slot.thing;
      final StageHit? hit = switch (thing) {
        Figure() when thing.pressable => _figure(thing, ray),
        WorldText() when thing.pressable => _text(slot, thing, ray),
        _ => null,
      };
      if (hit == null) continue;
      final double? range = thing.range;
      if (range != null && hit.distance > range) continue;
      final bool over = thing is WorldText && thing.seeThrough;
      if (over && (above == null || hit.distance < above.distance)) above = hit;
      if (!over && (nearest == null || hit.distance < nearest.distance)) {
        nearest = hit;
      }
    }
    return above ?? nearest;
  }

  StageHit? _ground(Ray3 ray) {
    final BlockHit? hit = stage.ground?.meets(ray);
    if (hit == null) return null;
    return StageHit(
      key: '',
      distance: hit.distance,
      point: ray.at(hit.distance),
      block: hit,
    );
  }

  StageHit? _figure(Figure figure, Ray3 ray) {
    final Matrix4 place = placeFigure(figure, eye);
    final Bounds3? press = figure.press;
    double? touched;
    if (press != null) {
      touched = _into(place, ray)?.meets(press);
      if (touched == null) return null;
    }
    StageHit? nearest;
    if (ray.meets(boundsOfFigure(figure, place)) != null) {
      nearest = _part(figure, place, ray);
    }
    if (touched == null) return nearest;
    return StageHit(
      key: figure.key,
      part: nearest?.part ?? '',
      distance: touched,
      point: ray.at(touched),
    );
  }

  StageHit? _part(Figure figure, Matrix4 place, Ray3 ray) {
    StageHit? nearest;
    for (final FigurePart part in figure.parts) {
      final Ray3? inside = _into(place * part.matrix, ray);
      final double? distance = inside == null ? null : part.mesh.meets(inside);
      if (distance == null) continue;
      if (nearest != null && nearest.distance <= distance) continue;
      nearest = StageHit(
        key: figure.key,
        part: part.name,
        distance: distance,
        point: ray.at(distance),
      );
    }
    return nearest;
  }

  StageHit? _text(StageSlot slot, WorldText text, Ray3 ray) {
    final Matrix4 matrix = placeText(text, eye);
    if (!faces(matrix, eye)) return null;
    final Ray3? inside = _into(matrix, ray);
    if (inside == null || inside.direction.z == 0) return null;
    final double distance = -inside.origin.z / inside.direction.z;
    if (distance < 0) return null;
    final Vector3 at = inside.at(distance);
    final TextLayout layout = slot.layoutOf(text);
    final List<double> plate = StageSlot.plateOf(layout);
    final double x = at.x / fontPixel - StageSlot.originX(text, layout);
    final double y = StageSlot.originY(text, layout) - at.y / fontPixel;
    if (x < plate[0] || x > plate[2] || y < plate[1] || y > plate[3]) {
      return null;
    }
    final (int row, int column) = layout.at(x, y);
    return StageHit(
      key: text.key,
      distance: distance,
      point: ray.at(distance),
      row: row,
      column: column < 0 ? null : column,
    );
  }

  /// The direction keeps its new length, so distances stay those of the world.
  static Ray3? _into(Matrix4 matrix, Ray3 ray) {
    final Matrix4? back = matrix.inverse;
    if (back == null) return null;
    final Vector3 from = back.apply(ray.origin);
    return Ray3(from, back.apply(ray.origin + ray.direction) - from);
  }
}
