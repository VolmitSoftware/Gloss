/// Resolved, DOM-free description of one canvas frame.
///
/// The painter and the hit tester both consume this, which is the only way the
/// two stay in agreement: what you can click is exactly what was drawn. Nothing
/// here touches the DOM, so the whole layout pass is testable on the VM.
///
/// [CanvasItem.hitbox] is the plugin's `CollisionPlane` and [CanvasItem.visual]
/// is where the icon draws. Text-backed planes share the rendered glyph centre.
///
/// It lives under `logic/` rather than with the canvas because the 3D preview
/// resolves the same frame: one layout pass, two views, no way for them to
/// disagree on a measurement.
library;

import 'component_motion.dart';
import 'gloss_show.dart';
import 'menu_component_expansion.dart';

import 'dart:math' as math;

import '../model/model.dart';
import '../services/catalogs.dart';
import '../services/image_library.dart';
import 'gloss_text.dart'
    show
        renderGlossLine,
        GlossAnimationResolver,
        GlossEmojiResolver,
        GlossNoAnimations,
        GlossNoEmoji,
        GlossTextExpressionSamples,
        GlossTextExpressionScope,
        glossMenuTextNeedsRefresh,
        glossRenderMenuParticleText;
import 'gloss_particle_text.dart'
    show GlossParticleTextRendered, GlossParticleTextSpan;
import 'hui_geometry.dart';
import 'mc_text.dart';
import 'menu/menu_rules.dart';
import 'viewport_math.dart';
import 'world/hologram_box_layout.dart';

part 'canvas/items.dart';
part 'canvas/materials.dart';

/// One animation tick is one Minecraft tick.
const Duration huiAnimationTick = Duration(milliseconds: 50);

/// Extra grab room around a hitbox so hairline icons stay clickable.
const double huiPickToleranceBlocks = 0.03;

/// A pair of clickable components whose planes intersect: in game a single
/// click fires both.
class CanvasOverlap {
  const CanvasOverlap({
    required this.firstId,
    required this.secondId,
    required this.region,
  });

  final String firstId;
  final String secondId;
  final HuiRect region;
}

/// One resolved frame.
class CanvasScene {
  CanvasScene({
    required this.items,
    required this.drawOrder,
    required this.overlaps,
    this.particleLayers = const <GlossParticleLayer>[],
    required this.menuOffset,
    required this.uiScale,
    required this.trueRender,
  });

  /// Declaration order.
  final List<CanvasItem> items;

  /// Farthest first: larger `z` is further from the camera, so it paints below.
  final List<CanvasItem> drawOrder;

  final List<CanvasOverlap> overlaps;
  final List<GlossParticleLayer> particleLayers;
  final Vec3 menuOffset;
  final double uiScale;
  final bool trueRender;

  bool get isEmpty => items.isEmpty;

  /// The parts that the component [id] of the document has.
  List<CanvasItem> partsOf(String id) => <CanvasItem>[
    for (final CanvasItem item in items)
      if (item.selectionId == id) item,
  ];

  CanvasItem? byId(String id) {
    for (final CanvasItem item in items) {
      if (item.id == id || item.selectionId == id) return item;
    }
    return null;
  }

  /// Topmost item under a world point: the last one painted wins, which for
  /// equal depth means the last declared.
  ///
  /// Two passes. The drawn icon always wins, because a click on what you can
  /// see must never select something else; only when nothing was drawn under
  /// the cursor does the collision plane come into play.
  CanvasItem? hitTest(
    double worldX,
    double worldY, {
    double tolerance = huiPickToleranceBlocks,
  }) =>
      _topmost(worldX, worldY, tolerance, drawn: true) ??
      _topmost(worldX, worldY, tolerance, drawn: false);

  CanvasItem? _topmost(
    double worldX,
    double worldY,
    double tolerance, {
    required bool drawn,
  }) {
    for (int i = drawOrder.length - 1; i >= 0; i--) {
      final CanvasItem item = drawOrder[i];
      final HuiRect region = drawn ? item.outline : item.pickRegion;
      if (region.inflate(tolerance).contains(worldX, worldY)) {
        return item;
      }
    }
    return null;
  }

  /// What the icons cover. Null for a menu without any.
  WorldBounds? get iconBounds => items.isEmpty
      ? null
      : items
            .map((CanvasItem item) => item.visual.bounds)
            .reduce((WorldBounds a, WorldBounds b) => a.union(b));
}

/// Parsed-text memo. Text icons are re-resolved on every repaint, and a
/// 60 fps drag would otherwise re-parse every string 60 times a second.
///
/// The memo holds the whole menu text path followed by `parseMcText`. Its key
/// is the rendered string, so animation frames, expression samples and emoji
/// changes invalidate only the output that actually changed.
class McTextCache {
  McTextCache({this.capacity = 256});

  final int capacity;
  final Map<String, McTextResult> _entries = <String, McTextResult>{};

  McTextResult parse(
    String raw, {
    GlossAnimationResolver animations = const GlossNoAnimations(),
    GlossEmojiResolver emoji = const GlossNoEmoji(),
    int nowMs = 0,
    GlossTextExpressionSamples expressionSamples =
        const GlossTextExpressionSamples(),
  }) {
    final GlossParticleTextRendered rendered = glossRenderMenuParticleText(
      raw,
      animations: animations,
      emoji: emoji,
      nowMs: nowMs,
      expressionSamples: expressionSamples,
    );
    final String cacheKey = <String>[
      rendered.text,
      for (final GlossParticleTextSpan span in rendered.spans)
        '${span.name}:${span.start}:${span.end}',
    ].join('\u0000');
    final McTextResult? cached = _entries[cacheKey];
    if (cached != null) return cached;
    final McTextResult parsed = parseMcText(rendered.text)
        .withParticleSpans(rendered.text, rendered.spans);
    if (_entries.length >= capacity) {
      _entries.remove(_entries.keys.first);
    }
    _entries[cacheKey] = parsed;
    return parsed;
  }

  void clear() => _entries.clear();
}

/// Widest row of [pixels] measured in the characters the plugin actually emits.
///
/// `TextImageMenuIcon.createComponents` writes one `█` for an opaque pixel but
/// a bold space AND a plain space for any pixel with alpha below 255, and
/// `CollisionPlane` width is `TextUtils.content(row).length() * lineHeight / 2`
/// — which recurses into those two children. A transparent pixel therefore
/// counts twice, so the plane cannot be derived from the pixel width.
int imageRowChars(ImagePixels pixels) {
  int widest = 0;
  for (int y = 0; y < pixels.height; y++) {
    int chars = 0;
    for (int x = 0; x < pixels.width; x++) {
      chars += ((pixels.at(x, y) >> 24) & 0xFF) < 255 ? 2 : 1;
    }
    if (chars > widest) widest = chars;
  }
  return widest;
}

/// Memo for [imageRowChars]. Scenes are rebuilt on every repaint and a 32x32
/// icon is a thousand samples, so the scan is done once per decoded grid.
class ImageCharCache {
  ImageCharCache({this.capacity = 128});

  final int capacity;
  final Map<String, int> _entries = <String, int>{};

  int maxRowChars(String path, ImagePixels pixels) {
    final String key = '$path#${pixels.width}x${pixels.height}';
    final int? cached = _entries[key];
    if (cached != null) return cached;
    final int measured = imageRowChars(pixels);
    if (_entries.length >= capacity) {
      _entries.remove(_entries.keys.first);
    }
    _entries[key] = measured;
    return measured;
  }

  void clear() => _entries.clear();
}

/// The look of [menu] that its conditions pick, null for Default.
HuiMenuVariant? menuLookFor(
  HuiMenu menu, {
  required GlossTextExpressionScope scope,
  required int nowMs,
}) {
  if (menu.variants.isEmpty) return null;
  final List<HuiMenuVariant> looks = List<HuiMenuVariant>.of(menu.variants)
    ..sort((HuiMenuVariant first, HuiMenuVariant second) {
      final int priority = second.priority.compareTo(first.priority);
      return priority != 0 ? priority : first.id.compareTo(second.id);
    });
  for (final HuiMenuVariant look in looks) {
    if (glossShowMatches(look.when, scope: scope, nowMs: nowMs)) return look;
  }
  return null;
}

/// Reads the text of the component [id]. It stays as it was read for [every]
/// ticks, and for good when that is 0.
typedef MenuTextReader = McTextResult Function(
  String id,
  HuiTextIcon icon,
  int every,
  GlossTextExpressionSamples samples,
);

/// Builds the frame. [animationTicks] is the number of elapsed Minecraft ticks,
/// which selects the frame of every animated icon. [components] is the list of
/// one look; without it a true render draws the look its condition picks. An
/// open menu hands in what it [opened] with, and its own way to [read] texts.
CanvasScene buildCanvasScene({
  required HuiMenu menu,
  List<HuiComponent>? components,
  List<ExpandedMenuComponent>? opened,
  MenuTextReader? read,
  required double uiScale,
  required bool trueRender,
  required bool Function(String id) togglePreview,
  required McTextCache textCache,
  ImageLibrary? images,
  HuiCatalogs? catalogs,
  ImageCharCache? charCache,
  GlossAnimationResolver animations = const GlossNoAnimations(),
  GlossEmojiResolver emoji = const GlossNoEmoji(),
  GlossTextExpressionSamples expressionSamples =
      const GlossTextExpressionSamples(),
  int animationTicks = 0,
}) {
  final List<CanvasItem> items = <CanvasItem>[];
  expressionSamples = menuExpressionSamples(menu, samples: expressionSamples);
  final GlossTextExpressionScope showScope = GlossTextExpressionScope(
    animationTicks * 50,
    expressionSamples,
  );
  final bool menuVisible = glossShowMatches(
    menu.extras['show'],
    scope: showScope,
    nowMs: animationTicks * 50,
  );
  final List<ExpandedMenuComponent> expanded =
      opened ??
      expandMenuComponents(
        components ??
            (trueRender
                    ? menuLookFor(
                        menu,
                        scope: showScope,
                        nowMs: animationTicks * 50,
                      )
                    : null)
                ?.components ??
            menu.components,
        samples: expressionSamples,
      );
  for (int index = 0; index < expanded.length; index++) {
    final HuiComponent component = expanded[index].component;
    final GlossTextExpressionSamples itemSamples = withMenuSampleValues(
      expressionSamples,
      expanded[index].values,
    );
    if (trueRender &&
        (!menuVisible ||
            !glossShowMatches(
              component.extras['show'],
              scope: GlossTextExpressionScope(animationTicks * 50, itemSamples),
              nowMs: animationTicks * 50,
            ))) {
      continue;
    }
    final ComponentMotionSample? motion = trueRender
        ? sampleComponentMotion(
            component.extras['motion'],
            scope: GlossTextExpressionScope(animationTicks * 50, itemSamples),
            nowMs: animationTicks * 50,
          )
        : null;
    items.add(
      _resolveItem(
        component: motion == null ? component : motion.moved(component),
        motion: motion,
        values: expanded[index].values,
        entries: expanded[index].entries,
        authoringId: expanded[index].authoringId,
        index: index,
        menuOffset: menu.offset,
        uiScale: uiScale,
        togglePreview: togglePreview,
        textCache: textCache,
        read: read,
        images: images,
        catalogs: catalogs,
        charCache: charCache,
        animations: animations,
        emoji: emoji,
        expressionSamples: itemSamples,
        animationTicks: animationTicks,
      ),
    );
  }

  final List<CanvasItem> drawOrder = List<CanvasItem>.of(items)
    ..sort((CanvasItem a, CanvasItem b) {
      final int byDepth = b.depth.compareTo(a.depth);
      return byDepth != 0 ? byDepth : a.index.compareTo(b.index);
    });

  return CanvasScene(
    items: items,
    drawOrder: drawOrder,
    overlaps: _findOverlaps(items),
    particleLayers: trueRender && !menuVisible
        ? <GlossParticleLayer>[]
        : glossCopyParticleLayers(menu.particleLayers),
    menuOffset: menu.offset.copy(),
    uiScale: uiScale,
    trueRender: trueRender,
  );
}

CanvasItem _resolveItem({
  required HuiComponent component,
  required ComponentMotionSample? motion,
  required Map<String, Object> values,
  required int entries,
  required String authoringId,
  required int index,
  required Vec3 menuOffset,
  required double uiScale,
  required bool Function(String id) togglePreview,
  required McTextCache textCache,
  required MenuTextReader? read,
  required ImageLibrary? images,
  required HuiCatalogs? catalogs,
  required ImageCharCache? charCache,
  required GlossAnimationResolver animations,
  required GlossEmojiResolver emoji,
  required GlossTextExpressionSamples expressionSamples,
  required int animationTicks,
}) {
  final HuiComponentData data = component.data;
  final bool isToggle = data is HuiToggleData;
  final bool showsTrue = isToggle && togglePreview(component.id);
  final HuiIcon? icon = switch (data) {
    HuiRuntimeComponentData() => menuFormIcon(data, component.id),

    HuiButtonData() => data.icon,
    HuiDecorationData() => data.icon,
    HuiToggleData() => showsTrue ? data.trueIcon : data.falseIcon,
  };
  final bool clickable =
      data is HuiButtonData ||
      data is HuiToggleData ||
      data is HuiSliderData ||
      data is HuiFieldData ||
      data is HuiTabsData;
  // A creature keeps its size on the server.
  final double size = icon is HuiEntityIcon ? 1 : motion?.scale ?? 1;
  final double iconScaleX = icon?.style?.scaleX ?? 1;
  final double iconScaleY = icon?.style?.scaleY ?? 1;

  CanvasIconKind kind = CanvasIconKind.missing;
  IconShape shape = const IconShape.missing();

  // Diverges from `shape` for images: the drawn box is measured in pixels and
  // the collision plane in characters, which are not the same count.
  IconShape hitShape = const IconShape.missing();
  McTextResult? text;
  String? imagePath;
  ImagePixels? pixels;
  String itemKey = '';
  int itemCount = 1;
  String? itemTexture;
  String itemProvider = '';
  String entityKey = '';
  String? entityTexture;
  int animationFrame = -1;
  int animationFrameCount = 0;
  int textRefreshTicks = 0;

  switch (icon) {
    case null:
      break;
    case HuiTextIcon():
      // A text icon that parses to nothing renders nothing in game; it is not
      // the missing placeholder, so it keeps its kind and a zero-size shape.
      textRefreshTicks = glossMenuTextNeedsRefresh(icon.text)
          ? menuTextEvery(icon.text, icon.refreshTicks)
          : 0;
      final int renderedTick = textRefreshTicks <= 0
          ? 0
          : (animationTicks ~/ textRefreshTicks) * textRefreshTicks;
      final McTextResult parsed =
          read?.call(component.id, icon, textRefreshTicks, expressionSamples) ??
          textCache.parse(
            icon.text,
            animations: animations,
            emoji: emoji,
            nowMs: renderedTick * huiAnimationTick.inMilliseconds,
            expressionSamples: expressionSamples,
          );
      kind = CanvasIconKind.text;
      text = parsed;
      final int lineWidth = icon.style?.lineWidth ?? 16384;
      shape = IconShape.text(
        lines: parsed.lineCount,
        maxLineChars: parsed.maxLineLength,
        maxLinePixels: math.min(parsed.maxLinePixels, lineWidth + 1),
        rows: parsed.maxLinePixels > lineWidth
            ? _rowsOf(parsed, lineWidth)
            : null,
      );
      hitShape = shape;
    case HuiTextImageIcon():
      final _ResolvedImage resolved = _resolveImage(icon.path, images);
      if (resolved.valid) {
        kind = CanvasIconKind.image;
        imagePath = icon.path;
        pixels = resolved.pixels;
        shape = IconShape.image(rows: resolved.height, columns: resolved.width);
        hitShape = IconShape.image(
          rows: resolved.height,
          columns: _hitChars(icon.path, resolved, charCache),
        );
      }
    case HuiAnimatedImageIcon():
      animationFrameCount = icon.source.length;
      if (animationFrameCount > 0) {
        final int speed = math.max(2, icon.speed);
        animationFrame = (animationTicks ~/ speed) % animationFrameCount;
        final String path = icon.source[animationFrame];
        final _ResolvedImage resolved = _resolveImage(path, images);
        // One frame that cannot be drawn takes the whole icon.
        if (icon.source.every(
          (String frame) => _resolveImage(frame, images).valid,
        )) {
          kind = CanvasIconKind.image;
          imagePath = path;
          pixels = resolved.pixels;
          // Every frame is padded with blank rows up to the tallest frame, and
          // the collision plane is built ONCE from frame 0
          // (AnimatedTextImageMenuIcon.createBoundingBox), so neither the
          // stack height nor the plane may follow the frame on screen.
          final int stackRows = _animatedStackRows(icon.source, images);
          shape = IconShape.image(rows: stackRows, columns: resolved.width);
          hitShape = IconShape.image(
            rows: stackRows,
            columns: _animatedHitChars(
              source: icon.source,
              stackRows: stackRows,
              images: images,
              charCache: charCache,
            ),
          );
        }
      }
    case HuiItemIcon():
      itemKey = icon.item.trim().toLowerCase();
      itemCount = math.max(1, icon.count);
      if (itemKey.isNotEmpty) {
        kind = CanvasIconKind.item;
        itemTexture = catalogs?.textureFor(itemKey);
        shape = IconShape.item(
          count: itemCount,
          isBlockItem: huiIsBlockLikeMaterial(itemKey),
        );
        hitShape = shape;
      }
    case HuiBlockIcon():
      final String rawKey = icon.block;
      final String key = rawKey.contains(':') ? rawKey : 'minecraft:$rawKey';
      if (rawKey == rawKey.trim() &&
          rawKey == rawKey.toLowerCase() &&
          huiIsBlockLikeMaterial(key)) {
        kind = CanvasIconKind.block;
        itemKey = key;
        itemTexture = catalogs?.textureFor(
          key.startsWith('minecraft:')
              ? key.substring('minecraft:'.length)
              : key,
        );
        shape = const IconShape.block();
        hitShape = shape;
      }
    case HuiCustomItemIcon():
      // The resolved stack is a plain ItemStack, so the plugin renders it
      // through the same ItemMenuIcon: the geometry is the vanilla item's,
      // down to the collision plane. Only the sprite is approximate, and only
      // when the server exported a base material for this id.
      itemKey = icon.item.trim();
      itemCount = math.max(1, icon.count);
      itemProvider = icon.provider.trim();
      if (itemKey.isNotEmpty) {
        kind = CanvasIconKind.customItem;
        final String? material = catalogs?.customItems
            .entry(itemProvider, itemKey)
            ?.material;
        itemTexture = material == null ? null : catalogs?.textureFor(material);
        shape = IconShape.item(
          count: itemCount,
          isBlockItem: material != null && huiIsBlockLikeMaterial(material),
        );
        hitShape = shape;
      }
    case HuiPlayerHeadIcon():
      // `PlayerHeadMenuIcon extends ItemMenuIcon` (PlayerHeadMenuIcon.java:32),
      // so a head is measured as an item icon and nothing else: same anchor,
      // same block-item drop, same collision plane. The stack is always one
      // head, whichever of the three states it is in
      // (PlayerHeadMenuIcon.java:158-164).
      //
      // The authored string goes in `itemKey` so the placeholder label names
      // the player; the sprite is the generic head because resolving a skin
      // needs the server.
      itemKey = icon.player.trim();
      if (itemKey.isNotEmpty) {
        kind = CanvasIconKind.playerHead;
        itemTexture = catalogs?.textureFor(huiPlayerHeadMaterial);
        shape = IconShape.item(
          isBlockItem: huiIsBlockLikeMaterial(huiPlayerHeadMaterial),
        );
        hitShape = shape;
      }
    case HuiEntityIcon():
      final String rawKey = icon.entity;
      final String key = rawKey.contains(':') ? rawKey : 'minecraft:$rawKey';
      if (rawKey == rawKey.trim() &&
          rawKey == rawKey.toLowerCase() &&
          huiSpawnableLivingEntityTypes.contains(key)) {
        kind = CanvasIconKind.entity;
        entityKey = key;
        entityTexture = catalogs?.entityTextureFor(key);
        shape = IconShape.entity(width: icon.width, height: icon.height);
        hitShape = shape;
      }
  }

  final WorldPoint anchor = anchorFor(
    component: component,
    uiScale: uiScale,
    menuOffset: menuOffset,
  );
  return CanvasItem(
    component: component,
    authoringId: authoringId,
    index: index,
    kind: kind,
    shape: shape,
    anchor: anchor,
    depth: depthFor(
      component: component,
      uiScale: uiScale,
      menuOffset: menuOffset,
    ),
    hitboxDepth: hitboxDepthFor(
      component: component,
      uiScale: uiScale,
      menuOffset: menuOffset,
    ),
    hitbox: hitboxFor(
      component: component,
      uiScale: uiScale,
      shape: hitShape,
      menuOffset: menuOffset,
      scaleX: iconScaleX,
      scaleY: iconScaleY,
      motion: size,
    ),
    box: hitboxAt(
      anchorX: anchor.x,
      anchorY: anchor.y,
      uiScale: uiScale * size,
      shape: hitShape,
      scaleX: iconScaleX,
      scaleY: iconScaleY,
    ),
    visual: visualBoundsAt(
      anchorX: anchor.x,
      anchorY: anchor.y,
      uiScale: uiScale * size,
      shape: shape,
      scaleX: iconScaleX,
      scaleY: iconScaleY,
    ),
    motion: motion,
    values: values,
    entries: entries,
    clickable: clickable,
    isToggle: isToggle,
    toggleShowsTrue: showsTrue,
    icon: icon,
    text: text,
    imagePath: imagePath,
    pixels: pixels,
    itemKey: itemKey,
    itemCount: itemCount,
    itemTexture: itemTexture,
    itemProvider: itemProvider,
    entityKey: entityKey,
    entityTexture: entityTexture,
    animationFrame: animationFrame,
    animationFrameCount: animationFrameCount,
    textRefreshTicks: textRefreshTicks,
  );
}

/// How many rows the client makes of [text] when none may be wider than
/// [lineWidth] font pixels.
int _rowsOf(McTextResult text, int lineWidth) =>
    HologramBoxLayout.of(
      <String>[
        for (final List<McSpan> line in text.lines)
          <String>[
            for (final McSpan span in line)
              '§${span.bold ? 'l' : 'r'}${span.text}',
          ].join(),
      ].join('\n'),
      lineWidth: math.max(1, lineWidth),
      padding: 0,
      border: 0,
    ).textHeight ~/
    10;

class _ResolvedImage {
  const _ResolvedImage({
    required this.valid,
    required this.width,
    required this.height,
    this.pixels,
  });

  static const _ResolvedImage invalid = _ResolvedImage(
    valid: false,
    width: 0,
    height: 0,
  );

  final bool valid;
  final int width;
  final int height;
  final ImagePixels? pixels;
}

/// An unknown path and a picture that is too big render the plugin's
/// magenta/black placeholder.
_ResolvedImage _resolveImage(String path, ImageLibrary? images) {
  if (path.trim().isEmpty || images == null) {
    return _ResolvedImage.invalid;
  }
  final StoredImage? stored = images.byPath(path);
  if (stored == null ||
      stored.width <= 0 ||
      stored.height <= 0 ||
      stored.width > menuImageMost ||
      stored.height > menuImageMost) {
    return _ResolvedImage.invalid;
  }
  return _ResolvedImage(
    valid: true,
    width: stored.width,
    height: stored.height,
    // Null on a cache miss; the library notifies and the canvas repaints.
    pixels: images.pixelsFor(path),
  );
}

/// Plane width of one image in characters. Until the decode lands the pixel
/// width is the only number available; the repaint that follows the decode
/// replaces it with the real count.
int _hitChars(String path, _ResolvedImage resolved, ImageCharCache? charCache) {
  final ImagePixels? pixels = resolved.pixels;
  if (pixels == null) return resolved.width;
  return charCache == null
      ? imageRowChars(pixels)
      : charCache.maxRowChars(path, pixels);
}

/// Tallest frame in the set: the height every frame is padded to.
int _animatedStackRows(List<String> source, ImageLibrary? images) {
  int rows = 0;
  for (final String path in source) {
    final _ResolvedImage frame = _resolveImage(path, images);
    rows = math.max(rows, frame.height);
  }
  return rows;
}

/// Frame 0's widest row in characters, including the blank rows it is padded
/// with — each of those is a bold space plus a space per source COLUMN, so a
/// short first frame is measured two characters per column.
int _animatedHitChars({
  required List<String> source,
  required int stackRows,
  required ImageLibrary? images,
  required ImageCharCache? charCache,
}) {
  final String firstPath = source.first;
  final _ResolvedImage first = _resolveImage(firstPath, images);
  final int chars = _hitChars(firstPath, first, charCache);
  if (stackRows <= first.height) return chars;
  return math.max(chars, first.width * 2);
}

List<CanvasOverlap> _findOverlaps(List<CanvasItem> items) {
  final List<CanvasOverlap> overlaps = <CanvasOverlap>[];
  for (int i = 0; i < items.length; i++) {
    final CanvasItem a = items[i];
    if (!a.clickable || a.hitbox.w <= 0 || a.hitbox.h <= 0) continue;
    for (int j = i + 1; j < items.length; j++) {
      final CanvasItem b = items[j];
      if (!b.clickable || b.hitbox.w <= 0 || b.hitbox.h <= 0) continue;
      if (!a.hitbox.overlaps(b.hitbox)) continue;
      overlaps.add(
        CanvasOverlap(
          firstId: a.id,
          secondId: b.id,
          region: HuiRect.fromEdges(
            left: math.max(a.hitbox.left, b.hitbox.left),
            bottom: math.max(a.hitbox.bottom, b.hitbox.bottom),
            right: math.min(a.hitbox.right, b.hitbox.right),
            top: math.min(a.hitbox.top, b.hitbox.top),
          ),
        ),
      );
    }
  }
  return overlaps;
}
