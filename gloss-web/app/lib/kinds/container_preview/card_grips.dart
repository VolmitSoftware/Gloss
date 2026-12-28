import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../logic/cards/card_place.dart';
import '../../logic/world/card_pose.dart';
import '../../model/preview_doc.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../stage/slots.dart' show StageCursor;
import '../../stage/world_shot.dart';
import 'card_run.dart';
import 'container_things.dart';

/// What of a card is dragged in the world: its corner for `scale`, and the ring
/// around the container for `viewDistance`.
final class CardGrips {
  CardGrips(
    this.part,
    HuiPreviewDoc doc,
    CardShot shot,
    ContainerPlace place, {
    required Ray3? aim,
    required bool range,
  }) {
    if (shot.card case final CardPlace card when aim != null || range) {
      _corner(doc, card, shot, aim);
    }
    if (range) _ring(doc, place);
  }

  final PropertyContext part;
  final List<StageThing> things = <StageThing>[];
  final Map<String, WorldGrip> grips = <String, WorldGrip>{};

  static const int _colour = 0xFFFFFFFF;

  /// Pixels of the card beside it that still show its corner.
  static const double _around = 12;

  void _corner(HuiPreviewDoc doc, CardPlace card, CardShot shot, Ray3? aim) {
    final double x = shot.scene.widthPx / 2, y = shot.scene.heightPx / 2;
    if (x <= 0 || y <= 0) return;
    final (double, double)? at = aim == null ? null : card.pixelAt(aim, 0);
    final bool near =
        at != null && at.$1.abs() <= x + _around && at.$2.abs() <= y + _around;
    if (!near) return;
    const double long = 9;
    things.add(
      StageLines.path(
        'card/corner',
        <Vector3>[
          card.at(x + 2 - long, y + 2, 0),
          card.at(x + 2, y + 2, 0),
          card.at(x + 2, y + 2 - long, 0),
        ],
        colour: _colour,
        width: 2.5,
        seeThrough: true,
      ),
    );
    // What the distance to the container makes of the written scale.
    final double seen = card.scale / doc.scale;
    final double corner = math.sqrt(x * x + y * y);
    grips['card/corner'] = WorldGrip(
      cursor: StageCursor.resizeUp,
      onDrag: (Ray3 ray, bool shift) {
        final (double, double)? to = card.pixelAt(ray, 0);
        if (to == null) return;
        final double blocks =
            math.sqrt(to.$1 * to.$1 + to.$2 * to.$2) * card.pixel;
        _write(
          'scale',
          blocks / CardPose.pixel / corner / seen,
          .25,
          4,
          shift ? .01 : .05,
        );
      },
    );
  }

  void _ring(HuiPreviewDoc doc, ContainerPlace place) {
    final double radius = doc.viewDistance;
    const int steps = 96;
    things.add(
      StageLines.path('card/range', <Vector3>[
        for (int i = 0; i <= steps; i++)
          place.feet +
              Vector3(
                math.cos(i / steps * 2 * math.pi) * radius,
                .03,
                math.sin(i / steps * 2 * math.pi) * radius,
              ),
      ], colour: _colour),
    );
    grips['card/range'] = WorldGrip(
      onDrag: (Ray3 ray, bool shift) {
        final double? far = groundUnder(ray, place.feet);
        if (far != null) {
          _write('viewDistance', far, 1, 24, shift ? .1 : .5);
        }
      },
    );
  }

  /// How far from [middle] a ray meets the ground, null when it does not.
  static double? groundUnder(Ray3 ray, Vector3 middle) {
    if (ray.direction.y >= -1e-6) return null;
    final Vector3 at = ray.at((middle.y - ray.origin.y) / ray.direction.y);
    final Vector3 way = at - middle;
    return math.sqrt(way.x * way.x + way.z * way.z);
  }

  void _write(String key, double value, double low, double high, double step) {
    final double stepped = (value / step).round() * step;
    final double next = (stepped.clamp(low, high) * 100).round() / 100;
    part.document.write(
      part.root.join(JsonPath(key)),
      next == next.roundToDouble() ? next.toInt() : next,
      step: 'change $key',
    );
  }
}
