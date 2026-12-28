/// Where a menu hangs, what a look on it hits, and what a press does.
library;

import 'package:block_stage/block_stage.dart' show Ray3, Vector3;
import 'package:gloss_editor/logic/component_motion.dart';
import 'package:gloss_editor/logic/gloss_text.dart';
import 'package:gloss_editor/logic/hui_geometry.dart';
import 'package:gloss_editor/logic/menu/menu_rules.dart';
import 'package:gloss_editor/logic/menu_component_expansion.dart';
import 'package:gloss_editor/model/gloss_hologram_box.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:gloss_editor/preview/menu_place.dart';
import 'package:test/test.dart';

import 'cases.dart';

Vector3 _point(Object? value) {
  final List<double> parts = numbers(value);
  return Vector3(parts[0], parts[1], parts[2]);
}

List<double> _parts3(Vector3 at) => <double>[at.x, at.y, at.z];

MenuPlace _placeOf(VectorCase row, {Object? feet, Object? offset}) => MenuPlace(
  feet == null ? Vector3.zero : _point(feet),
  offset: offset == null ? Vector3.zero : _point(offset),
  yaw: number(row['yaw']),
  pitch: number(row['pitch'] ?? 0),
  roll: number(row['roll'] ?? 0),
  scale: number(row['scale'] ?? 1),
);

void main() {
  _place();
  _hits();
  _parts();
  _presses();
  _icons();
}

void _place() {
  vectors('menu-transform', (VectorCase row) {
    final MenuPlace menu = _placeOf(
      row,
      feet: row['anchor'],
      offset: row['offset'],
    );
    final Vector3 part = _point(row['component']) * menu.scale;
    final Vector3 place = menu.origin + menu.turned(part.x, part.y, part.z);
    final MenuPlane plane = menu.plane(place);
    expect(_parts3(menu.origin), nearAll(row['origin']));
    expect(_parts3(place), nearAll(row['place']));
    // Right is the right hand of the viewer here and the left one there.
    expect(_parts3(-plane.right), nearAll(row['right']));
    expect(_parts3(plane.up), nearAll(row['up']));
    expect(_parts3(plane.normal), nearAll(row['normal']));
  });

  vectors('menu-range', (VectorCase row) {
    final HuiMenu menu = HuiMenu.fromJson(row['document']);
    expect(
      menuStaysOpen(
        number(row['distance']),
        menu.maxDistance,
        Vector3(menu.offset.x, menu.offset.y, menu.offset.z),
      ),
      row['holds'],
    );
  });

  vectors('menu-looks', (VectorCase row) {
    final HuiMenu menu = HuiMenu.fromJson(row['document']);
    expect(
      menuLook(menu.variants, viewer(number(row['health'])))?.id ?? '',
      row['look'],
    );
  });
}

void _hits() {
  vectors('plane-hit', (VectorCase row) {
    final MenuPlace menu = MenuPlace(
      Vector3.zero,
      // The plane takes the yaw of the layout, which is the other way round.
      yaw: -number(row['yaw']),
      pitch: number(row['pitch']),
      roll: number(row['roll']),
    );
    final double? distance = menu
        .plane(_point(row['center']))
        .hit(
          Ray3(_point(row['eye']), _point(row['look']).normalized),
          number(row['width']),
          number(row['height']),
        );
    expect(distance, row['distance'] == null ? isNull : near(row['distance']));
  });

  vectors('nearest-hit', (VectorCase row) {
    expect(
      nearestHit(<double?>[
        for (final Object? distance in row['distances']! as List<Object?>)
          (distance as num?)?.toDouble(),
      ], number(row['limit'])),
      row['hit'],
    );
  });

  vectors('menu-billboard', (VectorCase row) {
    final MenuPlane turned =
        MenuPlane(
          _point(row['center']),
          right: -_point(row['right']),
          up: _point(row['up']),
        ).towards(
          _point(row['viewer']),
          (row['billboard']! as String).toLowerCase(),
        );
    expect(_parts3(turned.normal), nearAll(row['normal']));
    expect(_parts3(-turned.right), nearAll(row['turnedRight']));
    expect(_parts3(turned.up), nearAll(row['turnedUp']));
  });
}

void _parts() {
  vectors('menu-tabs', (VectorCase row) {
    _expectPlaced(
      expandMenuComponents(HuiMenu.fromJson(row['document']).components),
      rowsOf(row['placed']),
    );
  });

  vectors('menu-list', (VectorCase row) {
    _expectPlaced(
      expandMenuComponents(
        HuiMenu.fromJson(row['document']).components,
        maxListEntries: whole(row['cap']),
        samples: GlossTextExpressionSamples(
          values: <String, Object>{'viewer.health': number(row['health'])},
        ),
      ),
      rowsOf(row['placed']),
    );
  });

  vectors('menu-hitbox', (VectorCase row) {
    final MenuPlace menu = _placeOf(
      row,
      feet: row['anchor'],
      offset: row['offset'],
    );
    final Vector3 button = _point(row['button']) - menu.origin;
    final HuiComponent component = HuiComponent.fromJson(<String, Object?>{
      'id': 'button',
      'offset': <double>[
        button.dot(menu.turned(1, 0, 0)) / menu.scale,
        button.dot(menu.turned(0, 1, 0)) / menu.scale,
        button.dot(menu.turned(0, 0, 1)) / menu.scale,
      ],
      'data': <String, Object?>{
        'type': 'button',
        'hitbox': row['hitbox'],
        'actions': <Object?>[],
      },
    });
    final Vec3 offset = Vec3.fromJson(row['offset']);
    final HuiRect box = hitboxFor(
      component: component,
      uiScale: menu.scale,
      // A shape with its middle at the anchor.
      shape: const IconShape.entity(width: 1, height: 0),
      menuOffset: offset,
    );
    final double depth = hitboxDepthFor(
      component: component,
      uiScale: menu.scale,
      menuOffset: offset,
    );
    expect(_parts3(menu.at(box.x, box.y, depth)), nearAll(row['center']));
  });

  vectors('menu-tooltip', (VectorCase row) {
    final MenuPlace menu = _placeOf(row);
    final double scale = menu.scale;
    final Vector3 up = menu.turned(0, 1, 0);
    final Vector3 button = _point(row['button']);
    final Vector3 pane =
        button + menu.turned(0, 0, -TooltipPlace.forward * scale);
    final double gap = TooltipPlace.gap(
      scale,
      icon: textFrame(GlossHologramBox.fromJson(row['iconBox']), scale),
      pane: textFrame(GlossHologramBox.fromJson(row['paneBox']), scale),
    );
    expect(gap, near(row['gap']));
    expect(_parts3(pane), nearAll(row['pane']));
    expect(
      _parts3(
        up *
            TooltipPlace.lift(
              icon: button.dot(up),
              iconHeight: number(row['iconHeight']),
              pane: pane.dot(up),
              paneHeight: number(row['paneHeight']),
              gap: gap,
            ),
      ),
      nearAll(row['move']),
    );
  });
}

void _expectPlaced(
  List<ExpandedMenuComponent> placed,
  List<VectorCase> wanted,
) {
  expect(
    <String>[
      for (final ExpandedMenuComponent part in placed) part.component.id,
    ],
    <Object?>[for (final VectorCase part in wanted) part['id']],
  );
  for (final (int index, VectorCase part) in wanted.indexed) {
    final Vec3 offset = placed[index].component.offset;
    expect(<double>[offset.x, offset.y, offset.z], nearAll(part['offset']));
    if (part.containsKey('entry')) {
      expect(placed[index].values['entry'], part['entry']);
    }
  }
}

void _presses() {
  vectors('menu-hover', (VectorCase row) {
    final int duration = whole(row['durationTicks']);
    final HuiButtonData button =
        HuiComponent.fromJson(<String, Object?>{
              'id': 'button',
              'offset': <double>[0, 0, 0],
              'data': <String, Object?>{
                'type': 'button',
                'highlightModifier': row['highlight'],
                'hoverDurationTicks': duration,
                'hoverEasing': row['easing'],
                'actions': <Object?>[],
              },
            }).data
            as HuiButtonData;
    int ticks = 0;
    for (final VectorCase step in rowsOf(row['steps'])) {
      ticks = hoverAfter(ticks, duration, looked: step['selected'] == true);
      expect(
        duration == 0 ? ticks.toDouble() : ticks / duration,
        near(step['progress']),
      );
      expect(
        button.highlightModifier *
            number(row['uiScale']) *
            hoverShare(ticks, duration, button.hoverEasing),
        near(step['distance']),
      );
    }
  });

  vectors('menu-slider', (VectorCase row) {
    expect(
      sliderAfter(
        HuiSliderData(
          variable: 'volume',
          min: number(row['min']),
          max: number(row['max']),
          step: number(row['step']),
        ),
        row['start'],
        (row['trigger']! as String).toLowerCase(),
      ),
      near(row['value']),
    );
  });

  vectors('menu-toggle', (VectorCase row) {
    String read(String raw) => renderGlossLine(
      raw,
      expressionSamples: GlossTextExpressionSamples(
        values: <String, Object>{
          'session.mode': row['mode']!,
          'session.level': number(row['level']),
        },
      ),
    ).renderedText;
    final String? expected = row['expected'] as String?;
    expect(
      toggleOpensOn(
        read(row['condition']! as String),
        expected == null ? null : read(expected),
      ),
      row['state'],
    );
  });

  vectors('menu-motion', (VectorCase row) {
    final List<Object?> motion = row['motion']! as List<Object?>;
    final ComponentMotionSample? placed = sampleComponentMotion(
      <String, Object?>{
        'x': ?motion[0],
        'y': ?motion[1],
        'z': ?motion[2],
        'scale': ?motion[3],
        'ticks': ?motion[4],
      },
      nowMs: (number(row['seconds']) * 1000).round(),
    );
    if (row['active'] == false || row['placed'] == null) {
      expect(placed, isNull);
      return;
    }
    final VectorCase wanted = objectOf(row['placed']);
    expect(placed!.x, near(wanted['x']));
    expect(placed.y, near(wanted['y']));
    expect(placed.z, near(wanted['z']));
    expect(placed.scale, near(wanted['scale']));
    expect(placed.ticks, wanted['ticks']);
  });
}

void _icons() {
  vectors('menu-icon-offset', (VectorCase row) {
    final double drop = switch (row['icon']) {
      'item' => itemTrueRenderBias(count: 1, isBlockItem: false),
      'items' => itemTrueRenderBias(count: 5, isBlockItem: false),
      'block' => itemTrueRenderBias(count: 1, isBlockItem: true),
      _ => huiTextTrueRenderBias * number(row['scaleY']),
    };
    expect(<double>[0, -drop, 0], nearAll(row['offset']));
  });

  vectors('menu-text-refresh', (VectorCase row) {
    expect(
      menuTextEvery(
        row['text']! as String,
        row['refreshTicks'] as int?,
        functions: row['functions']! as bool,
      ),
      row['every'],
    );
  });

  vectors('menu-image', (VectorCase row) {
    expect(menuImageMost, row['limit']);
  });
}
