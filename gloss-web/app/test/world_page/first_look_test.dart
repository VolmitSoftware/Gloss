/// What somebody sees of the example set before he does anything, in a wide
/// window and on a phone.
library;

import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart' show HudSpot;
import 'package:gloss_editor/state/document_reading.dart';
import 'package:gloss_editor/world/example_set.dart';
import 'package:gloss_editor/world/world_run.dart' show SpotOf;
import 'package:test/test.dart';

import 'played_world.dart';

/// What belongs to somebody who may stand at the edge.
final RegExp _moves = RegExp('/(over|bubble)');

typedef _Box = math.Rectangle<double>;

/// Where the picture has it, of a text from its first to its last words.
_Box? _boxOf(Drawn drawn) {
  final List<ScreenPoint>? corners = drawn.corners;
  if (corners == null) return null;
  final Iterable<double> across = corners.map((ScreenPoint it) => it.x);
  final Iterable<double> down = corners.map((ScreenPoint it) => it.y);
  final double left = across.reduce(math.min), top = down.reduce(math.min);
  final double high = down.reduce(math.max) - top;
  final List<String> lines = (drawn.text ?? '.').split('\n');
  bool says(String line) => line.trim().isNotEmpty;
  final double line = high / lines.length;
  return _Box(
    left,
    top + lines.indexWhere(says) * line,
    across.reduce(math.max) - left,
    (lines.lastIndexWhere(says) - lines.indexWhere(says) + 1) * line,
  );
}

void main() {
  for (final (String name, double width, double height)
      in const <(String, double, double)>[
        ('1600 by 900', 959, 760),
        ('390 by 844', 390, 659),
      ]) {
    test('each kind of thing can be read at $name', () async {
      final PlayedWorld world = await PlayedWorld.open(
        ExampleSet.documents,
        width: width,
        height: height,
      );
      addTearDown(world.end);
      final DocumentReading board = world.reading('scoreboard', 'showcase');
      final String hologram =
          'hologram-${world.reading('hologram', 'showcase').id}';
      final String chest =
          'container-${world.reading('containerPreview', 'chest').id}/container';
      final List<String> goals = <String>[
        hologram,
        chest,
        'item-1-label',
        'pig/overlay',
        'morgan/over',
      ];
      final _Box canvas = _Box(0, 0, width, height);
      final Set<String> faults = <String>{};
      for (int tick = 0; tick < 1200; tick += 20) {
        await world.step(20);
        final Map<String, _Box> texts = <String, _Box>{
          for (final Drawn it in world.play.world.seen!.drawn)
            if (it.kind == DrawnKind.text && (it.text ?? '').trim().isNotEmpty)
              it.key: ?_boxOf(it),
          for (final HudSpot it in world.sheet.spots)
            if (it.id case SpotOf(:final String id) when id == board.id)
              'scoreboard': _Box(
                it.x * world.gui,
                it.y * world.gui,
                it.width * world.gui,
                it.height * world.gui,
              ),
        };
        for (final String goal in goals) {
          final Drawn? drawn = world.play.world.seen!.find(goal);
          final _Box? box = drawn == null ? null : _boxOf(drawn);
          if (box == null || !canvas.containsRectangle(box)) {
            faults.add('$goal is not all in the picture');
            continue;
          }
          for (final MapEntry<String, _Box> other in texts.entries) {
            if (other.key != goal && box.intersects(other.value)) {
              faults.add('${other.key} lies over $goal');
            }
          }
        }
        for (final MapEntry<String, _Box> it in texts.entries) {
          final bool isStill = !it.key.contains(_moves);
          if (isStill &&
              canvas.intersects(it.value) &&
              !canvas.containsRectangle(it.value)) {
            faults.add('${it.key} is cut off');
          }
          if (it.key.startsWith('alex/')) {
            for (final MapEntry<String, _Box> other in texts.entries) {
              if (!other.key.startsWith('alex/') &&
                  it.value.intersects(other.value)) {
                faults.add('${other.key} lies over ${it.key}');
              }
            }
          }
        }
      }
      expect(faults, isEmpty);
    });
  }
}
