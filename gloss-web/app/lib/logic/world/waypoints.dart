import 'dart:math' as math;

import '../../mc/scene/mc_math.dart';
import '../java_numbers.dart';

/// `WaypointTarget`: what the locator bar of one player knows of a waypoint.
final class SeenWaypoint {
  /// A [range] over 0 sends only the direction of a waypoint beyond it.
  SeenWaypoint(
    this.id,
    this.place, {
    required McVec3 eye,
    double range = 0,
    this.color = 0,
    this.style = 'minecraft:default',
  }) : direction = range > 0 && (place - eye).length > range
           ? javaFloat(math.atan2(place.x - eye.x, place.z - eye.z))
           : null;

  final String id;
  final McVec3 place;
  final int color;
  final String style;

  /// In radians, null while the place itself is known.
  final double? direction;

  bool _replaces(SeenWaypoint before) =>
      before.color != color ||
      before.style != style ||
      (before.direction == null) != (direction == null);

  bool _moved(SeenWaypoint before) {
    if ((direction, before.direction) case (
      final double now,
      final double then,
    )) {
      final double turned = now - then;
      return math.atan2(math.sin(turned), math.cos(turned)).abs() > .017;
    }
    return (place - before.place).length > 1;
  }
}

enum WaypointChange { track, update, untrack }

/// `WaypointTracker.reconcile`: what the server sends so that the client knows
/// [next], and what the client knows then. A waypoint that has hardly moved
/// stays where it was told.
(List<(WaypointChange, String)>, List<SeenWaypoint>) waypointChanges(
  List<SeenWaypoint> known,
  List<SeenWaypoint> next,
) {
  final Map<String, SeenWaypoint> before = <String, SeenWaypoint>{
    for (final SeenWaypoint one in known) one.id: one,
  };
  final List<(WaypointChange, String)> changes = <(WaypointChange, String)>[];
  final List<SeenWaypoint> now = <SeenWaypoint>[];
  for (final SeenWaypoint one in next) {
    final SeenWaypoint? told = before.remove(one.id);
    if (told == null || one._replaces(told)) {
      changes.add((WaypointChange.track, one.id));
      now.add(one);
    } else if (one._moved(told)) {
      changes.add((WaypointChange.update, one.id));
      now.add(one);
    } else {
      now.add(told);
    }
  }
  for (final String id in before.keys) {
    changes.add((WaypointChange.untrack, id));
  }
  return (changes, now);
}

/// `WaypointStyleKey.select`: the style of the game that shows, [fallback]
/// while the player has not loaded the pack with [style].
String waypointStyleShown(
  String style, {
  required String fallback,
  required bool packLoaded,
}) {
  final String key = style.trim().toLowerCase();
  final String other = fallback.trim().toLowerCase();
  return switch (key) {
    '' || 'default' || 'minecraft:default' => 'minecraft:default',
    'bowtie' || 'minecraft:bowtie' => 'minecraft:bowtie',
    _ => packLoaded ? key : 'minecraft:${other.isEmpty ? 'default' : other}',
  };
}
