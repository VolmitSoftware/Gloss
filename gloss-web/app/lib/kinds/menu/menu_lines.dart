import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../l10n/hui_localizations.dart';
import '../../model/model.dart';
import '../../preview/menu_place.dart';
import '../../property/json_path.dart';
import '../../stage/stage_situation.dart';
import '../../stage/stage_state.dart' show ViewSwitch;
import '../../stage/world_handles.dart';
import '../../state/editor_store.dart';
import 'menu_things.dart';
import 'pulled_by.dart';

/// What can be drawn over a menu in the world, in the order of the keys.
List<ViewSwitch> menuLines(EditorStore store) => <ViewSwitch>[
  ...panelLines(store),
  ViewSwitch(
    huiText('Menu center'),
    store.previewShowCenter,
    (bool on) => store.previewShowCenter = on,
  ),
];

/// Those that count for the menu of a panel as well.
List<ViewSwitch> panelLines(EditorStore store) => <ViewSwitch>[
  ViewSwitch(
    huiText('Press boxes'),
    store.previewShowPlanes,
    (bool on) => store.previewShowPlanes = on,
  ),
  ViewSwitch(
    huiText('Plane normals'),
    store.previewShowNormals,
    (bool on) => store.previewShowNormals = on,
  ),
  ViewSwitch(
    huiText('Anchors'),
    store.previewShowAnchors,
    (bool on) => store.previewShowAnchors = on,
  ),
  ViewSwitch(
    huiText('Distance ring'),
    store.previewShowDistanceSphere,
    (bool on) => store.previewShowDistanceSphere = on,
  ),
];

/// The lines over a menu that hangs at [place], and the handles of its own
/// numbers.
final class MenuLines {
  MenuLines(
    StageSituation now,
    this.menu,
    this.place, {
    List<JsonPath> roots = const <JsonPath>[JsonPath.document],
  }) : handles = WorldHandles(now, 'lines', roots: roots);

  final HuiMenu menu;
  final MenuPlace place;
  final WorldHandles handles;

  static const int _boxes = 0xFF6EE7A8,
      _anchors = 0xFFFFD479,
      _culled = 0xFF9FB4FF;

  void _line(String name, List<Vector3> ends, int colour, [double width = 2]) =>
      handles.things.add(
        StageLines(
          'lines/$name',
          ends: StageLines.endsOf(ends),
          colour: colour,
          width: width,
          seeThrough: true,
        ),
      );

  /// The box of [part] that takes presses, as it turns to [eyes].
  void box(MenuPart part, Vector3 eyes) {
    if (!part.takes) return;
    final MenuPlane plane = part.plane.towards(eyes, part.billboard);
    _line(
      'box/${part.id}',
      WorldHandles.frame(
        plane.center,
        plane.right * (part.item.hitbox.w / 2),
        plane.up * (part.item.hitbox.h / 2),
      ),
      _boxes,
    );
  }

  void normal(MenuPart part, Vector3 eyes) {
    if (!part.takes) return;
    final MenuPlane plane = part.plane.towards(eyes, part.billboard);
    _line('normal/${part.id}', <Vector3>[
      plane.center,
      plane.center + plane.normal * .5,
    ], _boxes);
  }

  /// Where [part] is written to be, with a line to the middle of its icon.
  void anchor(MenuPart part) {
    final Vector3 right = place.turned(.05, 0, 0);
    final Vector3 up = place.turned(0, .05, 0);
    _line('anchor/${part.id}', <Vector3>[
      part.at - right,
      part.at + right,
      part.at - up,
      part.at + up,
      if (part.box.center.distanceTo(part.at) > .01) ...<Vector3>[
        part.at,
        part.box.center,
      ],
    ], _anchors);
  }

  /// The look of the player, from his eyes to what he looks at.
  void look(Vector3 from, Vector3 to) =>
      _line('look', <Vector3>[from, to], _boxes, 1.5);

  /// The middle of the menu. A drag takes it nearer to the player or farther
  /// away from him.
  void center() {
    final Vector3 at = place.origin;
    final Vector3 right = place.turned(.12, 0, 0), up = place.turned(0, .12, 0);
    final Vector3 away = place.turned(0, 0, 1);
    handles.pulled(
      'center',
      <Vector3>[
        at - right,
        at + right,
        at - up,
        at + up,
        at - away * .12,
        at + away * .12,
      ],
      at: (Ray3 ray) => PulledBy.along(ray, at, away),
      moved: (Vector3 by, bool shift) {
        handles.put(
          const JsonPath('offset[2]'),
          menu.offset.z + by.dot(away),
          min: -32,
          max: 32,
          step: shift ? .01 : .05,
        );
      },
    );
  }

  /// A short line through [part] along its way to the player. A drag brings the
  /// component [component] at [path] nearer or takes it farther away.
  void depth(MenuPart part, HuiComponent component, JsonPath path) {
    final Vector3 away = place.turned(0, 0, 1);
    final Vector3 at = part.at, bar = place.turned(.05, 0, 0);
    handles.pulled(
      'depth',
      <Vector3>[
        at - away * .3,
        at + away * .3,
        for (final double end in const <double>[-.3, .3]) ...<Vector3>[
          at + away * end - bar,
          at + away * end + bar,
        ],
      ],
      at: (Ray3 ray) => PulledBy.along(ray, at, away),
      moved: (Vector3 by, bool shift) => handles.put(
        path.join(const JsonPath('offset[2]')),
        component.offset.z + by.dot(away) / place.scale,
        min: -32,
        max: 32,
        step: shift ? .01 : .05,
      ),
    );
  }

  /// The dashed box of [part] that the client culls by, around the displays
  /// that stand at [places].
  void culled(MenuPart part, Iterable<Vector3> places) {
    final HuiIconStyle? style = part.item.icon?.style;
    final double wide = style?.cullingWidth ?? 0;
    final double high = style?.cullingHeight ?? 0;
    if (wide <= 0 || high <= 0 || places.isEmpty) return;
    final Vector3 aside = Vector3(wide / 2, 0, wide / 2);
    final List<Vector3> corners = Bounds3.around(<Vector3>[
      for (final Vector3 at in places) ...<Vector3>[
        at - aside,
        at + aside + Vector3(0, high, 0),
      ],
    ]).corners.toList(growable: false);
    _line(
      'culled',
      <Vector3>[
        for (int from = 0; from < 8; from++)
          for (final int along in const <int>[1, 2, 4])
            if (from & along == 0)
              ..._dashes(corners[from], corners[from | along]),
      ],
      _culled,
      1.5,
    );
  }

  static Iterable<Vector3> _dashes(Vector3 from, Vector3 to) sync* {
    // An odd number of pieces, so that the corners are closed.
    final int pieces =
        ((from.distanceTo(to) / _dash).round().clamp(1, 80) ~/ 2) * 2 + 1;
    for (int at = 0; at < pieces; at += 2) {
      yield from.lerp(to, at / pieces);
      yield from.lerp(to, (at + 1) / pieces);
    }
  }

  static const double _dash = .08;

  /// Where a player stands who only just keeps the menu open. A drag sets how
  /// far he may go away.
  void reach() {
    final Vector3 at = Vector3(place.origin.x, place.feet.y, place.origin.z);
    // His feet are as far below the middle as the free offset is high.
    final Vector3 free = Vector3(place.offset.x, 0, place.offset.z);
    final double radius = menuReach(menu.maxDistance, free);
    if (radius <= 0 || radius > _widest) return;
    handles.free(
      'reach',
      WorldHandles.ringAround(at, radius),
      onDrag: (Ray3 ray, bool shift) {
        final Vector3? to = WorldHandles.onLevel(ray, at.y);
        if (to == null) return;
        final double far = to.distanceTo(at);
        handles.put(
          const JsonPath('maxDistance'),
          math.sqrt(math.max(0, far * far - free.dot(free))),
          min: 0,
          max: huiMaxDistanceCeiling,
          step: shift ? .05 : .5,
        );
      },
    );
  }

  /// A larger ring is out of sight.
  static const double _widest = 40;
}
