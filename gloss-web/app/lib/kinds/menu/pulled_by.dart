import 'package:block_stage/block_stage.dart';

import '../../stage/slots.dart' show StageCursor;
import '../../stage/world_grip.dart';
import '../../stage/world_handles.dart';

extension PulledBy on WorldHandles {
  /// A handle that goes as far as the pointer does, wherever it is taken.
  /// [at] is the place under the pointer; [moved] hears how far that one went.
  void pulled(
    String name,
    List<Vector3> ends, {
    required Vector3? Function(Ray3 ray) at,
    required void Function(Vector3 by, bool fine) moved,
    StageCursor cursor = StageCursor.grab,
  }) {
    free(name, ends, cursor: cursor, onDrag: (Ray3 _, bool _) {});
    final String grip = '$key/$name';
    if (!grips.containsKey(grip)) return;
    Vector3? from;
    grips[grip] = WorldGrip(
      cursor: cursor,
      onStart: (Ray3 ray) => from = at(ray),
      onDrag: (Ray3 ray, bool shift) {
        final Vector3? to = at(ray);
        if (to != null && from != null) moved(to - from!, shift);
      },
    );
  }

  /// The place on the line through [from] that is nearest to [ray].
  static Vector3? along(Ray3 ray, Vector3 from, Vector3 way) =>
      switch (WorldHandles.nearest(ray, from, way)) {
        final double far => from + way * far,
        null => null,
      };
}
