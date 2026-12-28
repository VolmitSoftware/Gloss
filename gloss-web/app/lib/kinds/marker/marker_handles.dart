import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../property/json_path.dart';
import '../../stage/slots.dart' show StageCursor;
import '../../stage/world_handles.dart';
import 'marker_things.dart';

/// The numbers of a marker that are dragged in its world.
WorldHandles markerHandles(MarkerPicture picture) {
  final WorldHandles handles = WorldHandles(picture.now, picture.key);
  if (!picture.isInRange) return handles;
  if (picture.doc.beam.enabled &&
      (handles.isTouched || handles.isRowOpen(const JsonPath('beam')))) {
    _beam(handles, picture);
  }
  if (handles.isOpen('range')) {
    handles
      ..ring(
        'hide-within',
        path: const JsonPath('hideWithin'),
        middle: picture.anchor.onGround,
        radius: picture.doc.hideWithin,
        min: 0,
        max: 1024,
      )
      ..ring(
        'max-distance',
        path: const JsonPath('maxDistance'),
        middle: picture.anchor.onGround,
        radius: picture.doc.maxDistance,
        min: 1,
        max: 4096,
      );
  }
  if (picture.doc.edge.enabled &&
      picture.now.asPlayer &&
      handles.isOpen('edge')) {
    _window(handles, picture);
  }
  if (picture.doc.trail.enabled &&
      !picture.now.asPlayer &&
      handles.isOpen('trail')) {
    final Vector3 way = picture.anchor - picture.trailStart;
    handles.along(
      'spacing',
      path: const JsonPath('trail.spacing'),
      from: picture.trailStart,
      way: way.normalized,
      value: picture.doc.trail.spacing,
      min: .25,
      max: 16,
      step: .25,
    );
  }
  return handles;
}

/// Its upper end and its side. The middle stays on the marker, so both ends
/// move.
void _beam(WorldHandles handles, MarkerPicture picture) {
  final Vector3 anchor = picture.anchor;
  final double wide = picture.beamWidth / 2;
  final double top = anchor.y + picture.beamHeight / 2;
  handles
    ..along(
      'beam-height',
      path: const JsonPath('beam.height'),
      from: anchor,
      way: const Vector3(0, .5, 0),
      value: picture.beamHeight,
      min: 1,
      max: 384,
      step: .5,
      cursor: StageCursor.resizeVertical,
      places: WorldHandles.frame(
        Vector3(anchor.x, top, anchor.z),
        Vector3(math.max(wide, .1), 0, 0),
        Vector3(0, 0, math.max(wide, .1)),
      ),
    )
    ..along(
      'beam-width',
      path: const JsonPath('beam.width'),
      from: anchor,
      way: const Vector3(.5, 0, 0),
      value: picture.beamWidth,
      min: .02,
      max: 8,
      cursor: StageCursor.resizeHorizontal,
      places: <Vector3>[
        Vector3(anchor.x + wide, math.max(0, anchor.y - .5), anchor.z + wide),
        Vector3(anchor.x + wide, math.min(top, anchor.y + .5), anchor.z + wide),
      ],
    );
}

/// The window that the server takes for the one of every client, and the frame
/// in it that the arrow runs along.
void _window(WorldHandles handles, MarkerPicture picture) {
  final Eye eye = picture.now.eye;
  final double high = math.tan(35 * math.pi / 180), wide = high * 16 / 9;
  final Vector3 middle = eye.place + eye.forward * _before;
  List<Vector3> frame(double share) => WorldHandles.frame(
    middle,
    eye.right * (wide * share * _before),
    eye.up * (high * share * _before),
  );
  handles
    ..line('window', frame(1))
    ..free(
      'margin',
      frame(picture.doc.edge.margin.clamp(0, 1).toDouble()),
      onDrag: (Ray3 ray, bool shift) {
        final double ahead = ray.direction.dot(eye.forward);
        if (ahead <= 0) return;
        final double x = ray.direction.dot(eye.right) / ahead / wide;
        final double y = ray.direction.dot(eye.up) / ahead / high;
        handles.put(
          const JsonPath('edge.margin'),
          math.max(x.abs(), y.abs()),
          min: 0,
          max: 1,
          step: shift ? .01 : .05,
        );
      },
    );
}

/// `EdgeArrow.plane`, in which the arrow stands.
const double _before = 2.5;

extension on Vector3 {
  Vector3 get onGround => Vector3(x, 0, z);
}
