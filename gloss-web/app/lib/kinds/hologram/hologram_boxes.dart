import 'package:block_stage/block_stage.dart';

import '../../model/gloss_hologram.dart';
import '../../model/json_codec.dart' show huiReadList;

/// The entity that takes the clicks of a hologram with actions, or one for
/// each line (`HologramService.hitboxTarget`). It stands upright and does not
/// turn with the lines.
final class HologramBoxes {
  HologramBoxes(this.doc);

  final GlossHologramDoc doc;

  /// `HologramDoc.Hitbox`.
  static const double defaultWidth = 1.2, defaultHeight = .35;
  static const Map<String, Object?> _none = <String, Object?>{};

  late final Map<String, Object?> _box = switch (doc.extras['hitbox']) {
    final Map<String, Object?> box => box,
    _ => _none,
  };

  List<Object?> get actions => huiReadList(doc.extras['actions']);
  double get width => _size('width', defaultWidth);
  double get height => _size('height', defaultHeight);
  bool get perLine => _box['perLine'] == true;

  double _size(String name, double fallback) => switch (_box[name]) {
    final num size when size > 0 && size.isFinite => size.toDouble(),
    _ => fallback,
  };

  /// The lines that a box each stands for: those of the first page, whichever
  /// one shows.
  int get _rows {
    final List<Object?> pages = huiReadList(doc.extras['pages']);
    return pages.isEmpty
        ? doc.lines.length
        : switch (pages.first) {
            {'lines': final List<Object?> lines} => lines.length,
            _ => 0,
          };
  }

  /// Around [anchor], the lower edge of the text, from the first line down.
  List<Bounds3> around(Vector3 anchor) {
    final int rows = perLine ? _rows : 1;
    final Vector3 half = Vector3(width / 2, height / 2, width / 2);
    return <Bounds3>[
      for (int row = 0; row < rows; row++)
        if (anchor + Vector3(0, height * ((rows - 1) / 2 - row), 0)
            case final Vector3 middle)
          Bounds3(middle - half, middle + half),
    ];
  }

  static String keyOf(String key, int row) => '$key/press-$row';

  /// What the pointer meets of them: nothing is drawn.
  static Figure figure(String key, Bounds3 box) => Figure(
    key,
    place: Matrix4.identity(),
    parts: const <FigurePart>[],
    press: box,
  );

  /// The twelve edges, as pairs of ends.
  static List<Vector3> edgesOf(Bounds3 box) {
    Vector3 corner(int at) => Vector3(
      at & 1 == 0 ? box.min.x : box.max.x,
      at & 2 == 0 ? box.min.y : box.max.y,
      at & 4 == 0 ? box.min.z : box.max.z,
    );
    return <Vector3>[
      for (int at = 0; at < 8; at++)
        for (final int along in const <int>[1, 2, 4])
          if (at & along == 0) ...<Vector3>[corner(at), corner(at | along)],
    ];
  }
}
