import 'dart:math' as math;

import '../../l10n/hui_localizations.dart';
import '../../logic/canvas_scene.dart';
import '../../logic/canvas_tags.dart';
import '../../logic/hui_geometry.dart';
import '../../logic/multi_select.dart';
import '../../model/model.dart';
import '../../stage/brush.dart';
import 'canvas_backdrop.dart';
import 'component_grips.dart';
import 'menu_board.dart' show MenuBoard;

/// What the editor draws around the components: how they are looked at, which
/// are chosen and what the hand is doing.
final class CanvasMarks {
  const CanvasMarks({
    this.grid = true,
    this.hitboxes = false,
    this.anchors = true,
    this.names = false,
    this.selected = const <String>{},
    this.primary,
    this.hovered,
    this.dragged,
    this.band,
    this.guides = const <AlignmentGuide>[],
    this.grips = const <ComponentGrip>[],
  });

  final bool grid, hitboxes, anchors, names;
  final Set<String> selected;

  /// The one that Properties shows. It alone has the heavy frame.
  final String? primary;
  final String? hovered;

  /// The one under the pointer in a drag, whose anchor draws lines over the
  /// whole canvas.
  final String? dragged;

  /// The band that is being drawn to select, in blocks.
  final HuiRect? band;

  /// Where the drag meets other components. One that it meets exactly needs no
  /// correction and still has its line.
  final List<AlignmentGuide> guides;

  /// The squares that change the size of the chosen component.
  final List<ComponentGrip> grips;
}

typedef _Name = ({String text, bool chosen, TagBox box});

/// Draws what lies over the menu of the canvas: the lines, the names and what
/// the hand does. The menu itself is the [MenuBoard] below.
final class CanvasPainter {
  const CanvasPainter();

  void paint(
    Brush brush, {
    required CanvasScene scene,
    required CanvasMarks marks,
  }) {
    if (marks.grid) paintGrid(brush);
    final List<TagBox> heights = paintHeights(brush);
    _overlapFills(brush, scene);
    if (marks.hitboxes) _hitboxes(brush, scene);
    _chosenHitboxes(brush, scene, marks);
    _overlapOutlines(brush, scene);
    final List<_Name> names = _namesOf(brush, scene, marks);
    final TagBox? overlaps = _overlapTag(brush, scene, names);
    final TagBox? centre = paintMenuCentre(
      brush,
      scene.menuOffset,
      tagged: marks.anchors,
      taken: () => <TagBox>[
        ...heights,
        ?overlaps,
        for (final _Name name in names)
          if (name.box.pinned) name.box,
        for (final CanvasItem item in scene.drawOrder)
          TagBox(
            left: brush.sx(item.outline.left),
            top: brush.sy(item.outline.top),
            width: brush.px(item.outline.w),
            height: brush.px(item.outline.h),
          ),
      ],
    );
    if (marks.anchors) _anchors(brush, scene);
    _dragLines(brush, scene, marks);
    _guides(brush, marks);
    _names(brush, names, <TagBox>[...heights, ?overlaps, ?centre]);
    _selection(brush, scene, marks);
    _grips(brush, marks);
    _band(brush, marks);
  }

  // --- hitboxes -------------------------------------------------------------------

  static const List<double> _whole = <double>[];

  void _hitboxes(Brush brush, CanvasScene scene) {
    brush
      ..save()
      ..lineWidth = 1.2;
    for (final CanvasItem item in scene.drawOrder) {
      if (item.hitbox.w <= 0 || item.hitbox.h <= 0) continue;
      brush
        ..dash(item.clickable ? _whole : const <double>[4, 4])
        ..stroke = item.clickable
            ? brush.palette.hitbox
            : brush.palette.hitboxPassive
        ..strokeWorldRect(item.hitbox);
    }
    brush.restore();
  }

  /// A chosen button or toggle always shows where it is pressed, and a line to
  /// it when that is somewhere else.
  void _chosenHitboxes(Brush brush, CanvasScene scene, CanvasMarks marks) {
    if (marks.selected.isEmpty) return;
    brush.save();
    for (final String id in marks.selected) {
      final CanvasItem? item = scene.byId(id);
      if (item == null ||
          item.component.data is! HuiButtonData &&
              item.component.data is! HuiToggleData) {
        continue;
      }
      final HuiRect box = item.hitbox;
      if (box.w <= 0 || box.h <= 0) continue;
      final bool primary = id == marks.primary;
      brush
        ..dash(_whole)
        ..fill = brush.palette.hitbox
        ..alpha = 0.1
        ..fillWorldRect(box)
        ..alpha = 1
        ..lineWidth = primary ? 2 : 1.4
        ..stroke = brush.palette.hitbox
        ..strokeWorldRect(box);
      if (item.visual.x != box.x || item.visual.y != box.y) {
        brush
          ..dash(const <double>[3, 4])
          ..linePx(
            brush.sx(item.visual.x),
            brush.sy(item.visual.y),
            brush.sx(box.x),
            brush.sy(box.y),
          )
          ..dash(_whole);
      }
      brush.dot(box.x, box.y, primary ? 3.5 : 2.5);
    }
    brush.restore();
  }

  void _overlapFills(Brush brush, CanvasScene scene) {
    if (scene.overlaps.isEmpty) return;
    brush
      ..save()
      ..alpha = 0.18
      ..fill = brush.palette.overlap;
    for (final CanvasOverlap overlap in scene.overlaps) {
      brush.fillWorldRect(overlap.region);
    }
    brush.restore();
  }

  void _overlapOutlines(Brush brush, CanvasScene scene) {
    if (scene.overlaps.isEmpty) return;
    brush
      ..save()
      ..dash(const <double>[3, 3])
      ..lineWidth = 1.2
      ..stroke = brush.palette.overlap;
    for (final CanvasOverlap overlap in scene.overlaps) {
      brush.strokeWorldRect(overlap.region);
    }
    brush.restore();
  }

  /// How many overlap, above or below the first of them that has no name of a
  /// chosen component there. Answers where the tag stands.
  static TagBox? _overlapTag(
    Brush brush,
    CanvasScene scene,
    List<_Name> names,
  ) {
    if (scene.overlaps.isEmpty) return null;
    final CanvasOverlap first = scene.overlaps.first;
    final String text = scene.overlaps.length == 1
        ? huiText('overlap: {first} + {second}', <String, Object?>{
            'first': first.firstId,
            'second': first.secondId,
          })
        : huiPlural(
            'canvas.clickable_overlaps',
            scene.overlaps.length,
            oneEnglish: '{count} clickable overlap',
            otherEnglish: '{count} clickable overlaps',
          );
    brush
      ..save()
      ..setUiFont(tagFontPx, bold: true);
    final double width = brush.measure(text) + 10;
    brush.restore();
    final List<TagBox> spots = <TagBox>[
      for (final CanvasOverlap overlap in scene.overlaps.take(8))
        for (final double middle in <double>[
          brush.sy(overlap.region.top) - 14,
          brush.sy(overlap.region.bottom) + 14,
        ])
          TagBox(
            left: brush.sx(overlap.region.x),
            top: middle - tagHeightPx / 2,
            width: width,
            height: tagHeightPx,
            pinned: true,
          ),
    ];
    final TagBox spot =
        spots[clearSpot(spots, <TagBox>[
              for (final _Name name in names)
                if (name.box.pinned) name.box,
            ]) ??
            0];
    brush.chip(
      text,
      spot.left,
      spot.top + tagHeightPx / 2,
      color: brush.palette.label,
    );
    return spot;
  }

  // --- places -----------------------------------------------------------------------

  void _anchors(Brush brush, CanvasScene scene) {
    brush
      ..save()
      ..fill = brush.palette.anchor;
    for (final CanvasItem item in scene.items) {
      brush.dot(item.anchor.x, item.anchor.y, 3);
    }
    brush.restore();
  }

  void _dragLines(Brush brush, CanvasScene scene, CanvasMarks marks) {
    final String? id = marks.dragged;
    final CanvasItem? item = id == null ? null : scene.byId(id);
    if (item == null) return;
    brush
      ..save()
      ..dash(const <double>[3, 6])
      ..lineWidth = 1
      ..stroke = brush.palette.selection
      ..alpha = 0.5
      ..horizontalRule(item.anchor.y)
      ..verticalRule(item.anchor.x)
      ..restore();
  }

  /// Whole for an edge and dashed for two middles, a little longer than what
  /// they connect.
  void _guides(Brush brush, CanvasMarks marks) {
    if (marks.guides.isEmpty) return;
    brush
      ..save()
      ..lineWidth = 1
      ..stroke = brush.palette.anchor;
    for (final AlignmentGuide guide in marks.guides) {
      brush.dash(
        guide.match == GuideMatch.center ? const <double>[3, 3] : _whole,
      );
      switch (guide.axis) {
        case GuideAxis.vertical:
          final double x = brush.sx(guide.position);
          brush.linePx(
            x,
            brush.sy(guide.end) - 10,
            x,
            brush.sy(guide.start) + 10,
          );
        case GuideAxis.horizontal:
          final double y = brush.sy(guide.position);
          brush.linePx(
            brush.sx(guide.start) - 10,
            y,
            brush.sx(guide.end) + 10,
            y,
          );
      }
    }
    brush.restore();
  }

  // --- names and frames ---------------------------------------------------------------

  /// The names that are asked for, above the components. A list and tabs have
  /// one, over their first part.
  static List<_Name> _namesOf(
    Brush brush,
    CanvasScene scene,
    CanvasMarks marks,
  ) {
    final List<_Name> names = <_Name>[];
    brush
      ..save()
      ..setUiFont(tagFontPx, bold: true);
    final Set<String> named = <String>{};
    for (final CanvasItem item in scene.items) {
      final bool chosen = marks.selected.contains(item.selectionId);
      final bool hovered = item.selectionId == marks.hovered;
      if (!marks.names && !chosen && !hovered) continue;
      if (!named.add(item.selectionId)) continue;
      final String text = <String>[
        brush.ellipsize(
          item.selectionId,
          math.max(56, brush.px(item.outline.w) + 48),
        ),
        if (chosen) ..._unseen(scene, item),
      ].join('   ');
      names.add((
        text: text,
        chosen: chosen,
        box: TagBox(
          left: brush.sx(item.outline.left),
          top: brush.sy(item.outline.top) - 11 - tagHeightPx / 2,
          width: brush.measure(text) + 10,
          height: tagHeightPx,
          pinned: chosen || hovered,
        ),
      ));
    }
    brush.restore();
    return names;
  }

  /// What the flat picture cannot show of a component: how far away it is, and
  /// the entries of a list that no page reaches.
  static List<String> _unseen(CanvasScene scene, CanvasItem item) {
    final double z = item.component.offset.z;
    final int shown = scene.partsOf(item.selectionId).length;
    return <String>[
      if (z != 0) 'z ${z > 0 ? '+' : ''}${_short(z)}',
      if (item.entries > shown)
        huiText('{shown} of {total}', <String, Object?>{
          'shown': shown,
          'total': item.entries,
        }),
    ];
  }

  /// A name that would cover another one, or one of [held], is left out, unless
  /// its component is chosen or under the pointer.
  static void _names(Brush brush, List<_Name> names, List<TagBox> held) {
    for (final int index in placeTags(<TagBox>[
      ...held,
      for (final _Name name in names) name.box,
    ])) {
      if (index < held.length) continue;
      final _Name name = names[index - held.length];
      brush.chip(
        name.text,
        name.box.left,
        name.box.top + tagHeightPx / 2,
        color: name.chosen ? brush.palette.selection : brush.palette.label,
      );
    }
  }

  static const List<double> _frame = <double>[6, 4];

  void _selection(Brush brush, CanvasScene scene, CanvasMarks marks) {
    if (marks.selected.isEmpty) return;
    HuiRect? primary;
    brush
      ..save()
      ..dash(_frame)
      ..stroke = brush.palette.selection
      ..alpha = 0.8
      ..lineWidth = 1.2;
    for (final CanvasItem item in scene.drawOrder) {
      if (!marks.selected.contains(item.selectionId)) continue;
      if (item.selectionId == marks.primary) {
        primary = item.outline;
      } else {
        brush.strokeWorldRect(item.outline, inset: 3);
      }
    }
    if (primary != null) {
      brush
        ..alpha = 1
        ..dash(_whole)
        ..lineWidth = 4
        ..stroke = brush.palette.selectionHalo
        ..strokeWorldRect(primary, inset: 3)
        ..dash(_frame)
        ..lineWidth = 1.6
        ..stroke = brush.palette.selection
        ..strokeWorldRect(primary, inset: 3)
        ..dash(_whole)
        ..lineWidth = 2;
      _corners(brush, primary);
    }
    brush.restore();
  }

  static void _corners(Brush brush, HuiRect box) {
    const double arm = 7;
    final double left = brush.sx(box.left) - 3;
    final double right = brush.sx(box.right) + 3;
    final double top = brush.sy(box.top) - 3;
    final double bottom = brush.sy(box.bottom) + 3;
    for (final (double x, double dx) in <(double, double)>[
      (left, arm),
      (right, -arm),
    ]) {
      for (final (double y, double dy) in <(double, double)>[
        (top, arm),
        (bottom, -arm),
      ]) {
        brush
          ..linePx(x, y, x + dx, y)
          ..linePx(x, y, x, y + dy);
      }
    }
  }

  static const double _square = 7;

  void _grips(Brush brush, CanvasMarks marks) {
    if (marks.grips.isEmpty) return;
    brush
      ..save()
      ..dash(_whole)
      ..lineWidth = 1
      ..stroke = brush.palette.labelBackground;
    for (final ComponentGrip grip in marks.grips) {
      final double left = (brush.sx(grip.at.x) + grip.aside.$1 - _square / 2)
          .roundToDouble();
      final double top = (brush.sy(grip.at.y) + grip.aside.$2 - _square / 2)
          .roundToDouble();
      brush
        ..fill = grip.ofBox ? brush.palette.hitbox : brush.palette.selection
        ..fillRectPx(left, top, _square, _square)
        ..strokeRectPx(left, top, _square, _square);
    }
    brush.restore();
  }

  void _band(Brush brush, CanvasMarks marks) {
    final HuiRect? band = marks.band;
    if (band == null) return;
    brush
      ..save()
      ..alpha = 0.12
      ..fill = brush.palette.selection
      ..fillWorldRect(band)
      ..alpha = 1
      ..dash(const <double>[4, 3])
      ..lineWidth = 1
      ..stroke = brush.palette.selection
      ..strokeWorldRect(band)
      ..restore();
  }

  static String _short(double value) => value
      .toStringAsFixed(3)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}
