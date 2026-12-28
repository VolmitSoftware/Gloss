import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../logic/canvas_scene.dart';
import '../../logic/hui_geometry.dart';
import '../../logic/mc_text.dart';
import '../../logic/menu/menu_rules.dart';
import '../../model/gloss_hologram_box.dart';
import '../../model/model.dart';
import '../../preview/menu_place.dart';
import '../../services/image_library.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_icon.dart';

/// One component of a menu as it hangs in the world.
final class MenuPart {
  MenuPart(this.item, this.place);

  final CanvasItem item;
  final MenuPlace place;

  String get id => item.id;

  /// Where its icon is, before anybody looks at it.
  late final Vector3 at = place.at(item.anchor.x, item.anchor.y, item.depth);

  /// Of the box that takes presses, and of the one around the icon.
  late final MenuPlane plane = place.plane(
    place.at(item.hitbox.x, item.hitbox.y, item.hitboxDepth),
  );
  late final MenuPlane box = place.plane(
    place.at(item.box.x, item.box.y, item.depth),
  );

  String get billboard => item.icon?.style?.billboard ?? 'fixed';
  double get size => item.motion?.scale ?? 1;

  bool get takes => item.clickable && item.hitbox.w > 0 && item.hitbox.h > 0;

  /// How far along [ray] its box is met, null for a miss.
  double? hit(Ray3 ray) => takes
      ? plane
            .towards(ray.origin, billboard)
            .hit(ray, item.hitbox.w, item.hitbox.h)
      : null;
}

/// The components of [scene] at [place]. The first one with an id wins.
List<MenuPart> menuParts(CanvasScene scene, MenuPlace place) {
  final Set<String> ids = <String>{};
  return <MenuPart>[
    for (final CanvasItem item in scene.items)
      if (ids.add(item.id)) MenuPart(item, place),
  ];
}

/// The part that a look along [ray] meets first.
MenuPart? partAlong(Ray3 ray, List<MenuPart> parts) => switch (nearestHit(
  parts.map((MenuPart part) => part.hit(ray)),
  double.infinity,
)) {
  null => null,
  final int at => parts[at],
};

/// The icon of [part]. [at] and [size] are where it is drawn, when that is not
/// where it belongs.
List<StageThing> partThings(
  String key,
  MenuPart part,
  StageSituation now, {
  Vector3? at,
  double? size,
  double opacity = 1,
  ImageLibrary? images,
  bool pressable = true,
}) {
  final MenuPlace place = part.place;
  final CanvasItem item = part.item;
  return iconThings(
    key,
    item.kind == CanvasIconKind.missing ? null : item.icon,
    place: at ?? part.at,
    now: now,
    yaw: place.displayYaw,
    pitch: place.displayPitch,
    roll: place.displayRoll,
    scale: place.scale * (size ?? part.size),
    opacity: opacity,
    images: images,
    rows: switch (item.text) {
      null => null,
      final McTextResult text => lettersOf(text),
    },
    pressable: pressable,
  );
}

List<List<TextRun>> lettersOf(McTextResult text) => <List<TextRun>>[
  for (final List<McSpan> line in text.lines)
    <TextRun>[
      for (final McSpan span in line)
        TextRun(
          span.text,
          colour: 0xFF000000 | (span.rgb ?? mcDefaultTextColor),
          bold: span.bold,
          italic: span.italic,
          underlined: span.underlined,
          struck: span.strikethrough,
          obfuscated: span.obfuscated,
        ),
    ],
];

/// What a button shows to somebody who keeps looking at it (`TooltipPane`).
final class MenuTooltip {
  MenuTooltip._(this.icon, this.delay);

  /// Null for a component without one, and for one without lines.
  static MenuTooltip? of(HuiComponentData data) {
    final Object? written = data is HuiButtonData
        ? data.extras['tooltip']
        : null;
    if (written is! Map<String, Object?>) return null;
    final Object? lines = written['lines'];
    if (lines is! List<Object?> || lines.isEmpty) return null;
    return MenuTooltip._(
      HuiIcon.fromJson(<String, Object?>{
        'type': 'text',
        'text': lines.map((Object? line) => '${line ?? ''}').join('\n'),
        'style': ?written['style'],
        'box': ?written['box'],
      }) as HuiTextIcon,
      switch (written['delayTicks']) {
        final num ticks when ticks.isFinite => ticks.toInt().clamp(0, 200),
        _ => 10,
      },
    );
  }

  final HuiTextIcon icon;

  /// Ticks that somebody has to look at the button.
  final int delay;

  /// It hangs over the icon of [part] as that is written, and does not lean
  /// with it. [text] are its lines as they were read when it came.
  List<StageThing> things(
    String key,
    MenuPart part,
    McTextResult text,
    StageSituation now,
  ) {
    final MenuPlace place = part.place;
    final HuiIconStyle style = icon.style ?? HuiIconStyle();
    final Vector3 up = place.turned(0, 1, 0);
    final Vector3 before =
        part.at + place.turned(0, 0, -TooltipPlace.forward * place.scale);
    final HuiRect pane = hitboxAt(
      anchorX: 0,
      anchorY: 0,
      uiScale: place.scale,
      shape: IconShape.text(
        lines: text.lineCount,
        maxLineChars: text.maxLineLength,
        maxLinePixels: math.min(text.maxLinePixels, style.lineWidth + 1),
      ),
      scaleX: style.scaleX,
      scaleY: style.scaleY,
    );
    final double lift = TooltipPlace.lift(
      icon: part.box.center.dot(up),
      iconHeight: part.item.box.h,
      pane: before.dot(up) + pane.y,
      paneHeight: pane.h,
      gap: TooltipPlace.gap(
        place.scale,
        icon: switch (part.item.icon) {
          HuiTextIcon(:final GlossHologramBox? box, :final HuiIconStyle? style)
              when box != null =>
            textFrame(box, place.scale * part.size * (style?.scaleY ?? 1)),
          _ => 0,
        },
        pane: icon.box == null
            ? 0
            : textFrame(icon.box!, place.scale * style.scaleY),
      ),
    );
    return iconThings(
      key,
      icon,
      place: before + up * lift,
      now: now,
      yaw: place.displayYaw,
      pitch: place.displayPitch,
      roll: place.displayRoll,
      scale: place.scale,
      rows: lettersOf(text),
      pressable: false,
    );
  }
}
