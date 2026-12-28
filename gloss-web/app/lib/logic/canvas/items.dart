part of '../canvas_scene.dart';

enum CanvasIconKind {
  text,
  image,
  item,
  block,
  customItem,
  playerHead,
  entity,
  missing,
}

/// The material a resolved or pending head sits on
/// (`PlayerHeadItems.java:61`). The sprite catalog keys materials by path with
/// no namespace, so this is the path rather than `minecraft:player_head`.
const String huiPlayerHeadMaterial = 'player_head';

/// Everything the painter needs about one component, already measured.
class CanvasItem {
  const CanvasItem({
    required this.component,
    required this.index,
    required this.kind,
    required this.shape,
    required this.anchor,
    required this.depth,
    required this.hitboxDepth,
    required this.hitbox,
    required this.box,
    required this.visual,
    required this.clickable,
    required this.isToggle,
    required this.toggleShowsTrue,
    this.authoringId,
    this.icon,
    this.text,
    this.imagePath,
    this.pixels,
    this.itemKey = '',
    this.itemCount = 1,
    this.itemTexture,
    this.itemProvider = '',
    this.entityKey = '',
    this.entityTexture,
    this.animationFrame = -1,
    this.animationFrameCount = 0,
    this.textRefreshTicks = 0,
    this.motion,
    this.values = const <String, Object>{},
    this.entries = 1,
  });

  final HuiComponent component;
  final String? authoringId;
  String get selectionId => authoringId ?? id;

  /// Position in `menu.components`; the equal-distance click and render-depth
  /// tie-break.
  final int index;

  final CanvasIconKind kind;
  final IconShape shape;
  final WorldPoint anchor;
  final double depth;
  final double hitboxDepth;

  /// The plugin's collision plane, centred on the rendered icon.
  final HuiRect hitbox;

  /// What the icon covers for the plugin (`MenuIcon.createBoundingBox`),
  /// whatever box the document gives it for presses.
  final HuiRect box;

  /// Where the icon draws, honouring the true-render bias when enabled.
  final HuiRect visual;

  /// Buttons and toggles fire on click; decorations never do.
  final bool clickable;

  final bool isToggle;
  final bool toggleShowsTrue;

  /// The icon actually being previewed (a toggle resolves to one of its two).
  final HuiIcon? icon;

  /// Populated for [CanvasIconKind.text].
  final McTextResult? text;

  /// Populated for [CanvasIconKind.image]: the frame currently on screen.
  final String? imagePath;

  /// Null while the decode is still in flight; a repaint follows.
  final ImagePixels? pixels;

  /// The material key for [CanvasIconKind.item], the provider's own id for
  /// [CanvasIconKind.customItem]. Only the former is lowercased.
  final String itemKey;
  final int itemCount;

  /// Data URI from the material catalog, or null when the catalog has no
  /// sprite for this key. A custom item resolves it through its exported base
  /// material, so it is null until the id appears in a catalog export.
  final String? itemTexture;

  /// Provider id of a [CanvasIconKind.customItem], drawn as the placeholder
  /// badge. Empty for every other kind.
  final String itemProvider;

  final String entityKey;
  final String? entityTexture;

  final int animationFrame;
  final int animationFrameCount;
  final int textRefreshTicks;

  /// Where its motion has it now. The offset is already in [anchor].
  final ComponentMotionSample? motion;

  /// What only its texts and actions know, such as the entry of a list.
  final Map<String, Object> values;

  /// How many entries the source of its list has, shown or not.
  final int entries;

  String get id => component.id;

  bool get isAnimatedImage => animationFrameCount > 1;

  bool get isDynamicText => textRefreshTicks > 0;

  bool get isAnimated => isAnimatedImage || isDynamicText;

  /// Region a click may land on when nothing was hit on the drawn icon itself.
  /// The union is a fallback for icons whose visual extent exceeds the plane.
  HuiRect get pickRegion =>
      hitbox.w <= 0 || hitbox.h <= 0 ? visual : hitbox.union(visual);

  /// Selection outline box, and the primary pick target.
  HuiRect get outline => visual.w <= 0 || visual.h <= 0 ? hitbox : visual;
}

/// Measured text runs wider than the character-count estimate in
/// [visualBoundsAt] - bold widens every glyph by a font pixel - so a rasterized
/// icon is given room rather than clipping its last glyph.
const double huiSpritePadFractionX = 0.25;
const double huiSpritePadFractionY = 0.12;
const double huiSpritePadBlocks = 0.05;

/// Block-space rectangle a rasterized icon bitmap covers, RELATIVE to the
/// item's anchor.
///
/// One definition, two consumers: `IconSpriteRasterizer` fits its offscreen
/// viewport to this, and the 3D stage both sizes and POSITIONS its quad from
/// it. They used to derive it independently, which is a standing invitation
/// for the bitmap and the quad it is blitted into to drift apart by a nametag.
///
/// Relative to the anchor rather than absolute, because sprites are cached by
/// appearance: two identical decorations share one bitmap, so an absolute
/// rectangle would carry the world position of whichever item rasterized it
/// first and stack the two on top of each other.
///
/// The centre is the drawn box's - `visual` already carries the true-render
/// drop (`MenuIcon.java:129` plus `TextMenuIcon.java:58`, or
/// `ItemMenuIcon.itemOffset`) - with two documented exceptions: an icon that
/// draws nothing falls back to its collision plane, and a stack of more than
/// one grows down to swallow the count label `ItemMenuIcon` spawns under it
/// (`ItemMenuIcon.java:91-94,142-149`). Padding is symmetric and never moves
/// the centre.
HuiRect spriteExtentFor(CanvasItem item, {required double uiScale}) {
  if (item.shape.kind == IconShapeKind.text && item.shape.maxLineChars == 0) {
    return HuiRect.zero;
  }
  HuiRect rect = item.visual;
  if (rect.w <= 0 || rect.h <= 0) rect = item.outline;
  if (rect.w <= 0 || rect.h <= 0) return HuiRect.zero;
  if (item.shape.isItem && item.itemCount > 1) {
    rect = rect.union(_countLabelRect(item, uiScale, rect));
  }
  final double padX =
      rect.w * huiSpritePadFractionX + huiSpritePadBlocks * uiScale;
  final double padY =
      rect.h * huiSpritePadFractionY + huiSpritePadBlocks * uiScale;
  return HuiRect.fromEdges(
    left: rect.left - padX,
    bottom: rect.bottom - padY,
    right: rect.right + padX,
    top: rect.top + padY,
  ).translate(-item.anchor.x, -item.anchor.y);
}

/// The bold `xN` label under a stack of more than one.
String itemCountLabel(CanvasItem item) => renderGlossLine(
  ((item.icon?.extras['countFormat'] as String?) ?? '&f&l{count}').replaceAll(
    '{count}',
    '${item.itemCount}',
  ),
).renderedText;

HuiRect _countLabelRect(CanvasItem item, double uiScale, HuiRect icon) {
  final HuiIconStyle style = item.icon?.style ?? HuiIconStyle();
  final double lineHeight = huiLineHeight * uiScale * style.scaleY;
  return HuiRect(
    x: item.anchor.x,
    y: itemCountLabelY(
      anchorY: item.anchor.y,
      uiScale: uiScale,
      scaleY: style.scaleY,
    ),
    // Two digits at the glyph advance, with slack for a three-digit stack.
    w: math.max(
      icon.w,
      huiTextCharWidth *
          uiScale *
          style.scaleX *
          math.max(
            1,
            parseMcText(itemCountLabel(item)).plainLines.fold<int>(
              0,
              (int longest, String line) => math.max(longest, line.length),
            ),
          ),
    ),
    h: lineHeight * 2,
  );
}
