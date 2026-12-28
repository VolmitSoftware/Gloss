import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../property/json_path.dart';
import '../property/property_context.dart';
import 'slots.dart' show StageCursor;
import 'stage_situation.dart';
import 'world_grip.dart';

/// Lines in the world for numbers of a document, which change with a drag.
///
/// They show while the group of Properties with the number was opened, or
/// while the pointer is on the thing itself: [isOpen] and [isTouched].
///
/// ```dart
/// final WorldHandles handles = WorldHandles(now, 'marker');
/// if (handles.isOpen('beam')) {
///   handles.along('height', path: const JsonPath('beam.height'), ...);
/// }
/// return WorldShot(things: [...things, ...handles.things], grips: handles.grips);
/// ```
final class WorldHandles {
  WorldHandles(
    this.now,
    this.key, {
    this.roots = const <JsonPath>[JsonPath.document],
  });

  /// For a document with looks in [list], while the look [id] shows.
  factory WorldHandles.ofLook(
    StageSituation now,
    String key,
    String? id, {
    JsonPath defaults = const JsonPath('presentation'),
    String list = 'variants',
  }) {
    final Object? looks = now.part.document.read(JsonPath(list));
    int at = -1;
    if (id != null && looks is List<Object?>) {
      at = looks.indexWhere(
        (Object? look) => look is Map && '${look['id']}' == id,
      );
    }
    return WorldHandles(
      now,
      key,
      roots: <JsonPath>[
        if (at >= 0) JsonPath('$list[$at].presentation'),
        defaults,
      ],
    );
  }

  final StageSituation now;

  /// What the keys of the thing begin with. Those of the handles do too, so
  /// that they stay while the pointer is on them.
  final String key;

  /// Where in the document the values stand. One that the first place has not
  /// is the one of the next, as for a look that leaves out what it shares.
  final List<JsonPath> roots;

  PropertyContext get _part => now.part;

  /// The place of [path] in the document.
  JsonPath placeOf(JsonPath path) {
    final JsonPath group = JsonPath.of(path.steps.take(1));
    return roots
        .firstWhere(
          (JsonPath root) => _part.document.read(root.join(group)) != null,
          orElse: () => roots.last,
        )
        .join(path);
  }

  final List<StageThing> things = <StageThing>[];
  final Map<String, WorldGrip> grips = <String, WorldGrip>{};

  static const int colour = 0xFFFFFFFF, faint = 0x90FFFFFF;

  bool get isTouched => now.over == key || touches('$key/');

  /// Whether the pointer is on something whose key begins with [name].
  bool touches(String name) => now.over?.startsWith(name) ?? false;

  /// Whether somebody opened [group] on the page of the open part.
  bool isOpen(String group) =>
      _part.session.ui.groupOpen(
        '${_part.kind.name}/${_part.part.group}/$group',
      ) ??
      false;

  /// Whether somebody opened the row at [path] that holds more rows.
  bool isRowOpen(JsonPath path) =>
      _part.session.ui.groupOpen(
        '${_part.kind.name}/${roots.last.join(path).text}',
      ) ??
      false;

  /// A number along a line: 0 at [from], and one more with every [way].
  ///
  /// Its handle is what [places] gives as pairs of ends, or a short bar across
  /// the line.
  void along(
    String name, {
    required JsonPath path,
    required Vector3 from,
    required Vector3 way,
    required double value,
    required double min,
    required double max,
    double step = .05,
    List<Vector3>? places,
    StageCursor cursor = StageCursor.grab,
  }) {
    final String name_ = '$key/$name';
    final Vector3 at = from + way * value;
    things.add(_lines(name_, places ?? _bar(at, way)));
    if (_part.locked) return;
    grips[name_] = WorldGrip(
      cursor: cursor,
      onDrag: (Ray3 ray, bool shift) {
        final double? along = nearest(ray, from, way);
        if (along == null) return;
        put(path, along, min: min, max: max, step: shift ? step / 5 : step);
      },
    );
  }

  /// A distance around [middle], as a ring on the ground.
  void ring(
    String name, {
    required JsonPath path,
    required Vector3 middle,
    required double radius,
    required double min,
    required double max,
    double step = .5,
  }) {
    if (radius <= 0 || radius > _ringMost) return;
    final String name_ = '$key/$name';
    things.add(_lines(name_, ringAround(middle, radius)));
    if (_part.locked) return;
    grips[name_] = WorldGrip(
      onDrag: (Ray3 ray, bool shift) {
        final Vector3? at = onLevel(ray, middle.y);
        if (at == null) return;
        final Vector3 way = at - middle;
        put(
          path,
          math.sqrt(way.x * way.x + way.z * way.z),
          min: min,
          max: max,
          step: shift ? step / 5 : step,
        );
      },
    );
  }

  /// The size of something around [middle]: its corner towards the upper right
  /// of the picture. [reach] is from the middle to there for a size of 1.
  void corner(
    String name, {
    required JsonPath path,
    required Vector3 middle,
    required double reach,
    required double value,
    required double min,
    required double max,
    double step = .05,
  }) {
    final Vector3 right = now.eye.right, up = now.eye.up;
    final Vector3 way = (right + up) * reach;
    final Vector3 at = middle + way * value;
    final double long = math.max(
      .04,
      math.min((now.eye.place - at).length * .025, reach * value),
    );
    along(
      name,
      path: path,
      from: middle,
      way: way,
      value: value,
      min: min,
      max: max,
      step: step,
      cursor: StageCursor.resizeUp,
      places: <Vector3>[at - right * long, at, at, at - up * long],
    );
  }

  /// Something that is moved freely: [onDrag] writes it.
  void free(
    String name,
    List<Vector3> ends, {
    required void Function(Ray3 ray, bool shift) onDrag,
    StageCursor cursor = StageCursor.grab,
  }) {
    final String name_ = '$key/$name';
    things.add(_lines(name_, ends));
    if (!_part.locked) {
      grips[name_] = WorldGrip(onDrag: onDrag, cursor: cursor);
    }
  }

  /// A place as a small square, or as a cross. It moves in the plane [plane],
  /// or level with the canvas; [onMove] hears of the new place.
  void dot(
    String name,
    Vector3 at, {
    required void Function(Vector3 to, bool shift) onMove,
    Vector3? plane,
    bool crossed = false,
  }) {
    final Eye eye = now.eye;
    final double long = math.max(.03, (eye.place - at).length * .012);
    final Vector3 right = eye.right * long, up = eye.up * long;
    final Vector3 out = plane ?? eye.forward;
    free(
      name,
      crossed
          ? <Vector3>[at - right, at + right, at - up, at + up]
          : frame(at, right, up),
      onDrag: (Ray3 ray, bool shift) {
        final double towards = ray.direction.dot(out);
        if (towards.abs() < 1e-3) return;
        final double far = (at - ray.origin).dot(out) / towards;
        if (far > 0 && far < 256) onMove(ray.at(far), shift);
      },
    );
  }

  /// The thing itself, up and down: its lower edge is at [from] for 0. While
  /// the pointer is on it that edge has a line, as long as it is wide.
  void lift({
    required JsonPath path,
    required Vector3 from,
    required double value,
    required double min,
    required double max,
    required double width,
    double step = .05,
  }) {
    if (_part.locked) return;
    if (isTouched) {
      final Vector3 at = from + Vector3.up * value;
      final Vector3 half = now.eye.right * (width / 2);
      line('edge', <Vector3>[at - half, at + half], colour: colour);
    }
    double began = value;
    grips[key] = WorldGrip(
      onStart: (Ray3 ray) => began = nearest(ray, from, Vector3.up) ?? value,
      cursor: StageCursor.resizeVertical,
      onDrag: (Ray3 ray, bool shift) {
        final double? at = nearest(ray, from, Vector3.up);
        if (at == null) return;
        put(
          path,
          value + at - began,
          min: min,
          max: max,
          step: shift ? step / 5 : step,
        );
      },
    );
  }

  /// A line that only shows something.
  void line(String name, List<Vector3> ends, {int colour = faint}) =>
      things.add(_lines('$key/$name', ends, colour: colour, width: 1.5));

  /// Writes [next] at [path] of the document.
  void write(JsonPath path, Object? next) =>
      _part.document.write(placeOf(path), next, step: 'change ${path.text}');

  void put(
    JsonPath path,
    double value, {
    required double min,
    required double max,
    required double step,
  }) {
    write(path, tidy(stepped(value, step).clamp(min, max).toDouble()));
  }

  /// Three numbers at [path], each on its step.
  void put3(
    JsonPath path,
    Vector3 value, {
    required bool shift,
    double most = 128,
  }) {
    final double step = shift ? .01 : .05;
    num round(double number) =>
        tidy(stepped(number, step).clamp(-most, most).toDouble());
    write(path, <num>[round(value.x), round(value.y), round(value.z)]);
  }

  /// A whole number without a point.
  static num tidy(double value) =>
      value == value.roundToDouble() ? value.toInt() : value;

  /// [value] on the nearest step, without the digits that a double adds.
  static double stepped(double value, double step) =>
      double.parse(((value / step).round() * step).toStringAsFixed(4));

  /// Further away nobody sees where he drags it.
  static const double _ringMost = 32;
  static const int _corners = 96;

  static List<Vector3> ringAround(Vector3 middle, double radius) {
    Vector3 corner(int at) {
      final double turn = at / _corners * 2 * math.pi;
      return middle +
          Vector3(math.cos(turn) * radius, .03, math.sin(turn) * radius);
    }

    return <Vector3>[
      for (int at = 0; at < _corners; at++) ...<Vector3>[
        corner(at),
        corner(at + 1),
      ],
    ];
  }

  /// The four sides of a rectangle, as pairs of ends.
  static List<Vector3> frame(
    Vector3 middle,
    Vector3 halfWide,
    Vector3 halfHigh,
  ) {
    final List<Vector3> corners = <Vector3>[
      middle - halfWide - halfHigh,
      middle + halfWide - halfHigh,
      middle + halfWide + halfHigh,
      middle - halfWide + halfHigh,
    ];
    return <Vector3>[
      for (int at = 0; at < 4; at++) ...<Vector3>[
        corners[at],
        corners[(at + 1) % 4],
      ],
    ];
  }

  /// Where [ray] goes through the level [y]. Null when it never does.
  static Vector3? onLevel(Ray3 ray, double y) {
    if (ray.direction.y.abs() < 1e-6) return null;
    final double far = (y - ray.origin.y) / ray.direction.y;
    return far <= 0 || far > 256 ? null : ray.at(far);
  }

  /// How many [way] from [from] the line comes nearest to [ray].
  static double? nearest(Ray3 ray, Vector3 from, Vector3 way) {
    final Vector3 between = ray.origin - from;
    final double a = way.dot(way), b = way.dot(ray.direction);
    final double c = ray.direction.dot(ray.direction);
    final double under = a * c - b * b;
    if (under <= 1e-9 * a * c) return null;
    return (c * way.dot(between) - b * ray.direction.dot(between)) / under;
  }

  StageLines _lines(
    String name,
    List<Vector3> ends, {
    int colour = colour,
    double width = 2.5,
  }) => StageLines(
    name,
    ends: StageLines.endsOf(ends),
    colour: colour,
    width: width,
    seeThrough: true,
  );

  /// Across [way] and across the view, as long on the canvas from everywhere.
  List<Vector3> _bar(Vector3 at, Vector3 way) {
    final Vector3 toEye = now.eye.place - at;
    final Vector3 across = way.normalized.cross(toEye.normalized);
    final double long = math.max(.05, toEye.length * .02);
    final Vector3 half = across.length < 1e-6
        ? Vector3(long, 0, 0)
        : across.normalized * long;
    return <Vector3>[at - half, at + half];
  }
}
