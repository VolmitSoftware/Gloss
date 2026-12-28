import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../logic/damage_indicator_preview.dart';
import '../../model/gloss_damage_indicators.dart';
import '../../property/json_path.dart';
import '../../stage/slots.dart' show StageCursor;
import '../../stage/stage_situation.dart';
import '../../stage/world_handles.dart';
import 'damage_things.dart';

/// The way of [number] with its numbers, while a part of the event [event] is
/// open and the clock stands.
WorldHandles damageHandles(
  GlossDamageIndicatorsDoc doc,
  StageSituation now,
  DamageNumber number, {
  required String event,
  String? look,
}) {
  final WorldHandles handles = WorldHandles.ofLook(
    now,
    'way',
    look,
    defaults: JsonPath('$event.presentation'),
    list: '$event.variants',
  );
  if (now.plays || !hasDamageWay(now)) return handles;
  final List<Vector3> way = damageWay(doc, number);
  handles.line('path', <Vector3>[
    for (int at = 1; at < way.length; at++) ...<Vector3>[way[at - 1], way[at]],
  ]);
  final double life = doc.limits.lifetimeMs / 1000;
  final double angle = damageAngle(number.seed);
  final Vector3 side = Vector3(math.cos(angle), 0, math.sin(angle));
  final Vector3 start = way.first, end = way.last;
  _speed(handles, number, start: start, side: side);
  handles.dot(
    'start',
    start,
    onMove: (Vector3 to, bool shift) => handles.put3(
      const JsonPath('offset'),
      to - number.feet,
      shift: shift,
      most: 32,
    ),
  );
  final double fallen = number.look.motion.verticalAcceleration.toDouble();
  final Vector3 fall = Vector3.up * (life * life / 2);
  handles.along(
    'fall',
    path: const JsonPath('motion.verticalAcceleration'),
    from: end - fall * fallen,
    way: fall,
    value: fallen,
    min: -32,
    max: 32,
    cursor: StageCursor.resizeVertical,
  );
  for (final (String name, Vector3 at, double scale)
      in <(String, Vector3, double)>[
        ('startScale', start, number.look.transform.startScale.toDouble()),
        ('endScale', end, number.look.transform.endScale.toDouble()),
      ]) {
    handles.corner(
      name,
      path: JsonPath('transform.$name'),
      middle: at,
      reach: .15,
      value: scale,
      min: 0,
      max: 16,
    );
  }
  return handles;
}

/// Whether the open part is one whose numbers lie along the way.
bool hasDamageWay(StageSituation now) => _ofWay.contains(now.part.part.group);

/// The groups whose parts have a way.
const Set<String> _ofWay = <String>{'events', 'looks'};

/// The seconds that an arrow of the speed is long.
const double _ahead = .5;

/// An arrow whose tip is both speeds.
void _speed(
  WorldHandles handles,
  DamageNumber number, {
  required Vector3 start,
  required Vector3 side,
}) {
  final GlossDamageIndicatorMotion motion = number.look.motion;
  final Vector3 way =
      side * (motion.horizontalSpeed * _ahead) +
      Vector3.up * (motion.verticalSpeed * _ahead);
  final Vector3 tip = start + way;
  handles.line('ahead', <Vector3>[start, tip]);
  final Vector3 ahead = way.length > .05 ? way.normalized : Vector3.up;
  final Vector3 toEye = (handles.now.eye.place - tip).normalized;
  final Vector3 across = ahead.cross(toEye) * .05;
  final List<Vector3> ends = <Vector3>[
    tip,
    tip - ahead * .1 + across,
    tip,
    tip - ahead * .1 - across,
  ];
  final Vector3 off = side.cross(Vector3.up);
  handles.free(
    'speed',
    ends,
    onDrag: (Ray3 ray, bool shift) {
      final double towards = ray.direction.dot(off);
      if (towards.abs() < 1e-3) return;
      final Vector3 to =
          ray.at((start - ray.origin).dot(off) / towards) - start;
      final double step = shift ? .01 : .05;
      handles
        ..put(
          const JsonPath('motion.horizontalSpeed'),
          to.dot(side) / _ahead,
          min: 0,
          max: 16,
          step: step,
        )
        ..put(
          const JsonPath('motion.verticalSpeed'),
          to.y / _ahead,
          min: -16,
          max: 16,
          step: step,
        );
    },
  );
}
