import 'dart:math' as math;

import '../../l10n/hui_localizations.dart';
import '../../logic/canvas_scene.dart';
import '../../logic/hui_geometry.dart';
import '../../logic/viewport_math.dart' show WorldPoint;
import '../../model/model.dart';
import '../../property/json_path.dart';
import '../../stage/slots.dart' show StageCursor;
import '../../state/editor_store.dart';

/// How far a grip was pulled, in blocks of the menu.
typedef GripPull = ({double x, double y, bool shift});

/// Rounds a length to the grid, unless Shift is held.
typedef GripSnap = double Function(double value);

/// A square on the canvas that changes numbers of the chosen component.
final class ComponentGrip {
  const ComponentGrip(
    this.name, {
    required this.at,
    required this.cursor,
    required this.pulled,
    this.aside = (0, 0),
    this.ofBox = false,
  });

  final String name;

  /// Where it is in blocks, and how many pixels beside that.
  final WorldPoint at;
  final (double, double) aside;
  final StageCursor cursor;

  /// Whether it belongs to the box that takes presses. Alt moves that box.
  final bool ofBox;

  /// What the document says after a pull, by the place in the component.
  final Map<JsonPath, Object> Function(GripPull by, GripSnap snap) pulled;
}

/// Where the open look has its components.
JsonPath componentsOf(EditorStore store) {
  const JsonPath own = JsonPath('components');
  final int look = store.openLookId == null
      ? -1
      : store.menu.variants.indexWhere(
          (HuiMenuVariant look) => look.id == store.openLookId,
        );
  return look < 0 ? own : const JsonPath('variants').at(look).join(own);
}

/// What the bar says about [values] while they change.
String gripNote(Map<JsonPath, Object> values) => <String>[
  for (final MapEntry<JsonPath, Object> each in values.entries)
    '${_nameOf(each.key)} ${each.value}',
].join('   ');

String _nameOf(JsonPath path) => switch (path.steps.last) {
  'width' => huiText('Width'),
  'height' => huiText('Height'),
  'lineWidth' => huiText('Line width'),
  'columns' => huiText('Columns'),
  'spacingX' => huiText('Column spacing'),
  'spacingY' => huiText('Row spacing'),
  'spacing' => huiText('Spacing'),
  'scaleX' => huiText('Scale X'),
  'scaleY' => huiText('Scale Y'),
  final Object step => '$step',
};

/// Pixels between a component and the squares that change its icon. The
/// squares of its box lie on the box itself.
const double _aside = 10;

/// Below this many pixels an edge has only its corners.
const double _short = 26;

/// The squares of [component], for a picture with [pixels] per block.
List<ComponentGrip> componentGrips(
  CanvasScene scene,
  HuiComponent component, {
  required double pixels,
}) {
  final List<CanvasItem> parts = scene.partsOf(component.id);
  if (parts.isEmpty) return const <ComponentGrip>[];
  final CanvasItem first = parts.first;
  final double scale = scene.uiScale > 0 ? scene.uiScale : 1;
  return <ComponentGrip>[
    ...switch (component.data) {
      HuiButtonData(:final HuiHitbox? hitbox) ||
      HuiToggleData(
        :final HuiHitbox? hitbox,
      ) => _boxGrips(first, hitbox, scale, pixels),
      HuiSliderData(:final double? width) => _sliderGrips(first, width),
      HuiTabsData(:final double? spacing) when parts.length > 1 =>
        <ComponentGrip>[_tabsGrip(parts, (spacing ?? 0) > 0 ? spacing! : 1)],
      final HuiListData list => _listGrips(parts, list),
      _ => const <ComponentGrip>[],
    },
    ..._iconGrips(first, component.data, scale),
  ];
}

/// The entries of a list, how far they are from each other and how many stand
/// in a row.
List<ComponentGrip> _listGrips(List<CanvasItem> parts, HuiListData list) {
  final Map<String, Object?> flow = list.flow ?? const <String, Object?>{};
  double number(String key, double otherwise) =>
      (flow[key] as num?)?.toDouble() ?? otherwise;
  final int columns = math.max(1, number('columns', 3).round());
  final double wide = number('spacingX', 1), tall = number('spacingY', .5);
  final int row = math.min(columns, parts.length);
  final HuiRect last = parts[row - 1].outline;
  return <ComponentGrip>[
    if (row > 1)
      ComponentGrip(
        'spacingX',
        at: WorldPoint(parts[1].outline.left, parts[1].outline.y),
        aside: (-_aside, 0),
        cursor: StageCursor.resizeHorizontal,
        pulled: (GripPull by, GripSnap snap) => <JsonPath, Object>{
          const JsonPath('data.flow.spacingX'): snap(wide + by.x),
        },
      ),
    if (parts.length > columns)
      ComponentGrip(
        'spacingY',
        at: WorldPoint(parts[columns].outline.x, parts[columns].outline.top),
        aside: (0, -_aside),
        cursor: StageCursor.resizeVertical,
        pulled: (GripPull by, GripSnap snap) => <JsonPath, Object>{
          const JsonPath('data.flow.spacingY'): snap(tall - by.y),
        },
      ),
    if (wide != 0)
      ComponentGrip(
        'columns',
        at: WorldPoint(last.right, last.y),
        aside: (_aside, 0),
        cursor: StageCursor.resizeHorizontal,
        pulled: (GripPull by, GripSnap _) => <JsonPath, Object>{
          const JsonPath('data.flow.columns'): (row + (by.x / wide).round())
              .clamp(1, 64),
        },
      ),
  ];
}

/// The last tab. They stand around their middle, so it moves half as far as
/// all the gaps together grow.
ComponentGrip _tabsGrip(List<CanvasItem> parts, double spacing) {
  final HuiRect last = parts.last.outline;
  return ComponentGrip(
    'spacing',
    at: WorldPoint(last.right, last.y),
    aside: (_aside, 0),
    cursor: StageCursor.resizeHorizontal,
    pulled: (GripPull by, GripSnap snap) => <JsonPath, Object>{
      const JsonPath('data.spacing'): math.max(
        .05,
        snap(spacing + by.x * 2 / (parts.length - 1)),
      ),
    },
  );
}

List<ComponentGrip> _sliderGrips(
  CanvasItem item,
  double? width,
) => <ComponentGrip>[
  for (final int side in const <int>[-1, 1])
    ComponentGrip(
      side < 0 ? 'left' : 'right',
      at: WorldPoint(item.hitbox.x + side * item.hitbox.w / 2, item.hitbox.y),
      cursor: StageCursor.resizeHorizontal,
      pulled: (GripPull by, GripSnap snap) => <JsonPath, Object>{
        const JsonPath('data.width'): math.max(
          .05,
          snap(((width ?? 0) > 0 ? width! : 2) + 2 * side * by.x),
        ),
      },
    ),
];

/// Both sides move, as the middle of the box stays with the icon.
List<ComponentGrip> _boxGrips(
  CanvasItem item,
  HuiHitbox? hitbox,
  double scale,
  double pixels,
) {
  final HuiRect box = item.hitbox;
  if (box.w <= 0 || box.h <= 0) return const <ComponentGrip>[];
  // What the file says, or what the icon gives. The box of a component in
  // motion is larger or smaller than that.
  final bool own = hitbox?.hasCustomSize ?? false;
  final double width = own ? hitbox!.width! : _rounded(box.w / scale);
  final double height = own ? hitbox!.height! : _rounded(box.h / scale);
  return <ComponentGrip>[
    for (final int x in const <int>[-1, 0, 1])
      for (final int y in const <int>[-1, 0, 1])
        if ((x != 0 || y != 0) &&
            (x != 0 || box.w * pixels >= _short) &&
            (y != 0 || box.h * pixels >= _short))
          ComponentGrip(
            'box $x $y',
            at: WorldPoint(box.x + x * box.w / 2, box.y + y * box.h / 2),
            ofBox: true,
            cursor: x == 0
                ? StageCursor.resizeVertical
                : y == 0
                ? StageCursor.resizeHorizontal
                : x == y
                ? StageCursor.resizeUp
                : StageCursor.resizeDown,
            pulled: (GripPull by, GripSnap snap) => <JsonPath, Object>{
              const JsonPath('data.hitbox.width'): x == 0
                  ? width
                  : math.max(.05, snap(width + 2 * x * by.x)),
              const JsonPath('data.hitbox.height'): y == 0
                  ? height
                  : math.max(.05, snap(height + 2 * y * by.y)),
            },
          ),
  ];
}

/// The size of the icon at the upper right corner, and where its text breaks
/// at the right.
List<ComponentGrip> _iconGrips(
  CanvasItem item,
  HuiComponentData data,
  double scale,
) {
  final JsonPath? style = _styleOf(data, item.toggleShowsTrue);
  final HuiRect icon = item.visual;
  if (style == null || icon.w <= 0 || icon.h <= 0) {
    return const <ComponentGrip>[];
  }
  final HuiIconStyle now = item.icon?.style ?? HuiIconStyle();
  return <ComponentGrip>[
    if (item.kind != CanvasIconKind.entity)
      ComponentGrip(
        'scale',
        at: WorldPoint(icon.right, icon.top),
        aside: (_aside, -_aside),
        cursor: StageCursor.resizeUp,
        pulled: (GripPull by, GripSnap _) {
          final double x = by.x * scale, y = by.y * scale;
          final double wide = 1 + 2 * x / icon.w, tall = 1 + 2 * y / icon.h;
          final double both =
              1 +
              2 *
                  (x * icon.w + y * icon.h) /
                  (icon.w * icon.w + icon.h * icon.h);
          double sized(double scale, double times) =>
              ((scale * times * 20).round() / 20).clamp(.05, 64).toDouble();
          return <JsonPath, Object>{
            style.join(const JsonPath('scaleX')): sized(
              now.scaleX,
              by.shift ? wide : both,
            ),
            style.join(const JsonPath('scaleY')): sized(
              now.scaleY,
              by.shift ? tall : both,
            ),
          };
        },
      ),
    if (item.icon is HuiTextIcon)
      ComponentGrip(
        'lineWidth',
        at: WorldPoint(icon.right, icon.y),
        aside: (_aside, 0),
        cursor: StageCursor.resizeHorizontal,
        pulled: (GripPull by, GripSnap _) => <JsonPath, Object>{
          style.join(
            const JsonPath('lineWidth'),
          ): ((icon.w + 2 * by.x * scale) /
                  (huiTextPixel * math.max(.01, now.scaleX) * _sizeOf(item)))
              .round()
              .clamp(1, 16384),
        },
      ),
  ];
}

/// How large one unit of the icon is, from its line height.
double _sizeOf(CanvasItem item) =>
    item.visual.h /
    (math.max(1, item.shape.rows) *
        huiLineHeight *
        math.max(.01, item.icon?.style?.scaleY ?? 1));

/// Where the style of the icon stands that shows.
JsonPath? _styleOf(HuiComponentData data, bool showsTrue) => switch (data) {
  HuiButtonData() || HuiDecorationData() => const JsonPath('data.icon.style'),
  HuiToggleData() => JsonPath(
    showsTrue ? 'data.trueIcon.style' : 'data.falseIcon.style',
  ),
  HuiSliderData() ||
  HuiFieldData() ||
  HuiTabsData() => const JsonPath('data.style'),
  _ => null,
};

double _rounded(double value) => (value * 1000).round() / 1000;
