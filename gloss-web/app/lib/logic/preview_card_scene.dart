/// Resolved, DOM-free description of one container-preview frame.
///
/// The editor's twin of `CompiledPreviewDocument.build` plus `CardFramer`: a
/// [HuiPreviewDoc] and one [PreviewSim] in, a flat list of positioned
/// [CardItem]s out. The painter and the inspector both consume this, which is
/// the only way the two stay in agreement about what is on screen — the same
/// contract [canvas_scene.dart](canvas_scene.dart) holds for the component
/// editor.
///
/// Coordinates are the document's own: pixels, origin at the card centre, `y`
/// growing UPWARDS, exactly as the plugin's `PreviewElement` carries them and
/// exactly as the golden snapshots record them. Flipping for a screen is the
/// painter's business, not this pass's.
///
/// ## Build semantics
///
/// Ported field for field from `CompiledPreviewDocument`:
///
///   * Elements expand in declaration order. A `repeat` emits one instance per
///     index with the loop variable bound to that index; the count is clamped
///     at [previewMaxRepeatCount] and the whole build shares a
///     [previewMaxTotalTemplates] budget that counts ATTEMPTS, so a document of
///     invisible elements still costs a bounded amount of work.
///   * `visible` is evaluated once per instance, before anything else.
///   * A failure never takes the frame down. An element whose structural
///     expressions fail is skipped and the rest of the document still renders;
///     a cell colour that fails renders transparent and a label text that fails
///     renders empty. Every failure is handed to the `onError` sink.
///
/// The plugin distinguishes build-once fields (positions, sizes, `visible`,
/// panel and well colours, the card's accent and title) from the two it keeps
/// live behind suppliers (`cell.color`, `label.text`). That distinction is a
/// render-loop optimisation there: the renderer polls the suppliers every four
/// ticks without rebuilding. The editor rebuilds the whole scene on every
/// simulation tick instead, so everything is evaluated on every build — which
/// produces the same values, because the plugin's suppliers capture the scope
/// they were built under and the editor re-derives that scope identically. What
/// still holds WITHIN one build is that every field is evaluated exactly once,
/// in element order: the plugin's golden serializer depends on that (its
/// suppliers can sample a time-flow tracker as a side effect) and so does the
/// editor's parity test.
///
/// ## Chrome
///
/// [_frame] is a line-for-line port of `CardFramer`. Its constants, its integer
/// division and its emission order are frozen — the plugin's golden snapshots
/// pin every one of those numbers and `preview_card_scene_test.dart` replays
/// three of them here. Nothing in it may be "cleaned up":
/// `(panelTop + panelBottom) ~/ 2` truncates towards zero and the snapshots
/// depend on it.
///
/// DOM-free: pure logic, runs on the VM under `dart test`.
library;

import '../l10n/hui_localizations.dart';
import '../model/preview_doc.dart';
import '../model/hui_icons.dart';
import '../model/gloss_hologram_box.dart';
import '../model/particle_layer.dart';
import 'gloss_text.dart' show GlossEmojiResolver, GlossNoEmoji, glossApplyEmoji;
import 'gloss_particle_text.dart';
import 'mc_text.dart';
import 'preview_expr.dart';
import 'preview_sim.dart';

part 'cards/frame.dart';
part 'cards/values.dart';

/// The brief's name for the repo's existing styled run type: one stretch of
/// label text sharing a resolved colour and set of decorations, as
/// [parseMcText] produces it.
typedef StyledTextRun = McSpan;

/// `PreviewDocumentParser.MAX_REPEAT_COUNT`: instances one `repeat` may expand.
const int previewMaxRepeatCount = 1024;

/// `PreviewDocumentParser.MAX_TOTAL_TEMPLATES`: expansion attempts one build may
/// make across every element.
const int previewMaxTotalTemplates = 4096;

/// `CompiledPreviewDocument.TRANSPARENT`: what a cell renders when its colour
/// expression fails.
const int previewTransparent = 0x00000000;

/// `CompiledPreviewDocument.DEFAULT_ACCENT_COLOR`: the neutral grey a card with
/// no `accent` frames itself in.
const int previewDefaultAccentColor = 0xFFCBD0D9;

/// `PreviewDocumentParser.DEFAULT_WELL_COLOR`.
const int previewDefaultWellColor = 0xFF15151B;

/// `Long.MAX_VALUE` as TEXT, the value Java's `(long)` cast saturates an
/// out-of-range double at.
///
/// Carried as a string rather than an int on purpose: `dart compile js`
/// REJECTS any integer literal a JavaScript double cannot hold exactly, and
/// 9223372036854775807 is one (the nearest double is 2^63). Writing it as an
/// int would break the web build outright the moment anything web-reachable
/// imports this file. It is only ever printed — the count it stands for is
/// truncated to [previewMaxRepeatCount] on the same line — so text loses
/// nothing and keeps the message byte-identical to the plugin's.
const String _javaLongMaxText = '9223372036854775807';

const double _defaultZPanel = 1;
const double _defaultZWell = 4;
const double _defaultZLabel = 6;

const String _defaultRepeatVar = 'i';

const Set<String> _elementTypes = <String>{'panel', 'cell', 'slot', 'label'};

// ---------------------------------------------------------------------------
// Items
// ---------------------------------------------------------------------------

/// One positioned element of a built preview. Pixel coordinates, origin at the
/// card centre, `y` up; `z` is the paint layer the plugin assigns.
sealed class CardItem {
  const CardItem(this.x, this.y, this.z, {this.style});
  final HuiIconStyle? style;

  final int x;
  final int y;
  final int z;
}

/// A filled rectangle: the card frame, the panel, the tray behind a grid, the
/// title bar, or a document's own `panel` element.
class CardPanel extends CardItem {
  const CardPanel(
    super.x,
    super.y,
    super.z,
    this.width,
    this.height,
    this.color, {
    super.style,
  });

  final int width;
  final int height;

  /// Unsigned ARGB.
  final int color;
}

/// A square swatch. Its colour is the one field a document animates most, and
/// [previewTransparent] when the expression failed.
class CardCell extends CardItem {
  const CardCell(
    super.x,
    super.y,
    super.z,
    this.size,
    this.color, {
    super.style,
  });

  final int size;

  /// Unsigned ARGB.
  final int color;
}

/// An inventory slot: the well behind it plus whatever the simulation has in
/// that slot.
class CardSlot extends CardItem {
  const CardSlot(
    super.x,
    super.y,
    super.z,
    this.size,
    this.wellColor,
    this.index,
    this.item, {
    super.style,
    this.wellStyle,
  });
  final HuiIconStyle? wellStyle;

  final int size;

  /// Unsigned ARGB.
  final int wellColor;

  /// The inventory index this slot draws, exactly as the document asked for it
  /// — out of range is not an error, it just holds no stack.
  final int index;

  /// The simulated stack, or null for an empty or out-of-range slot.
  final SimSlotItem? item;
}

/// A line of styled text. Empty [text] is a label that resolved to nothing,
/// which is also what a failed text expression renders.
class CardLabel extends CardItem {
  const CardLabel(
    super.x,
    super.y,
    super.z,
    this.text,
    this.background, {
    super.style,
    this.box,
    this.size,
    this.renderedText = '',
    this.particleSpans = const <GlossParticleTextSpan>[],
  });

  /// Always null. The preview format has no label size: `PreviewElement.Label`
  /// carries none and the parser never compiles one, so a painter has to
  /// measure the glyphs itself. Declared because every other item type exposes
  /// its drawn extent and callers switch over the union.
  final int? size;

  final List<StyledTextRun> text;

  /// Unsigned ARGB; 0 (fully transparent) unless the document asked for a
  /// backing plate.
  final int background;
  final String renderedText;
  final List<GlossParticleTextSpan> particleSpans;
  final GlossHologramBox? box;
}

/// One built frame: the items in paint order plus the extent they cover.
class PreviewCardScene {
  const PreviewCardScene(
    this.items,
    this.widthPx,
    this.heightPx, {
    this.sources = const <int>[],
    this.particleLayers = const <GlossParticleLayer>[],
  });

  static const PreviewCardScene empty = PreviewCardScene(<CardItem>[], 0, 0);

  /// Emission order, which is the plugin's render order: chrome first, then the
  /// document's own elements in declaration order.
  final List<CardItem> items;

  /// Index into `doc.elements` of the element that emitted each entry of
  /// [items], aligned one for one, or -1 for the card chrome nothing in the
  /// document authored. Every instance of a `repeat` reports its TEMPLATE, so
  /// an editor clicking one instance always lands on the element the author
  /// can actually edit.
  ///
  /// The plugin has no use for this — it renders the frame and forgets it —
  /// but the editor's canvas surface has nothing else to map a click back to
  /// the model with.
  final List<int> sources;

  /// Bounding box of the drawn content, measured the way `CardFramer` measures
  /// it: panels, cells and slots contribute their full box, and a label
  /// contributes [_line] of height and no width, because the format gives no
  /// way to know how wide a rendered string will be. Zero for an empty scene.
  final int widthPx;
  final int heightPx;
  final List<GlossParticleLayer> particleLayers;
}

// ---------------------------------------------------------------------------
// Build
// ---------------------------------------------------------------------------

/// Resolves [doc] against [sim] into one frame.
///
/// Never throws — including for a document the JSON decoder could not have
/// produced, since editor UI code writes to the model directly. Every failure
/// is reported to [onError] and degrades to the plugin's own fallback (a
/// skipped element, a transparent cell, an empty label); see [_reason] for the
/// width of the net that guarantees it. [onError] must not throw.
PreviewCardScene buildCardScene(
  HuiPreviewDoc doc,
  PreviewSim sim, {
  void Function(String)? onError,
  GlossEmojiResolver emoji = const GlossNoEmoji(),
}) {
  final void Function(String) sink = onError ?? _noOpSink;
  try {
    if (!_bool(previewShowExpression(doc.show), true, sim, 'show')) {
      return PreviewCardScene.empty;
    }
    final List<CardItem> content = <CardItem>[];
    // Parallel to [content]: which element emitted each entry. Counted from the
    // list length rather than threaded through `_emit`, so a partially expanded
    // repeat that then threw still attributes the items it did emit.
    final List<int> sources = <int>[];
    // One budget per build call, exactly as the plugin scopes it.
    final _Budget budget = _Budget(previewMaxTotalTemplates);
    for (int index = 0; index < doc.elements.length; index++) {
      final HuiPreviewElement template = doc.elements[index];
      if (budget.exhausted) {
        sink(
          huiText(
            'element cap {limit} reached, remaining elements skipped',
            <String, Object?>{'limit': previewMaxTotalTemplates},
          ),
        );
        break;
      }
      final int before = content.length;
      try {
        _expand(doc, template, sim, budget, content, sink, emoji);
      } catch (failure) {
        sink(
          huiText('{element}: {reason}', <String, Object?>{
            'element': _describe(template),
            'reason': _reason(failure),
          }),
        );
      }
      for (int emitted = content.length - before; emitted > 0; emitted--) {
        sources.add(index);
      }
    }
    final List<CardItem> items = _framed(doc, content, sim, sink);
    // The framer prepends its chrome and appends the content untouched, so the
    // count it added is all that has to be accounted for here.
    final List<int> owners = <int>[
      for (int chrome = items.length - content.length; chrome > 0; chrome--) -1,
      ...sources,
    ];
    return PreviewCardScene(
      List<CardItem>.unmodifiable(items),
      _width(items),
      _height(items),
      sources: List<int>.unmodifiable(owners),
      particleLayers: glossCopyParticleLayers(doc.particleLayers),
    );
  } catch (failure) {
    sink(
      huiText('build failed: {reason}', <String, Object?>{
        'reason': _reason(failure),
      }),
    );
    return PreviewCardScene.empty;
  }
}

void _noOpSink(String message) {}

/// Message for one caught failure.
///
/// Every recovery point in this file catches everything rather than just
/// [PExprException]. The Java original catches `RuntimeException`, which has no
/// Dart equivalent — a bad cast is an `Error` here, not an exception — and this
/// pass runs on the per-tick render path under a "never throws" contract, so a
/// net that only caught the expected type would let a mutable model take the
/// whole preview down. The typed guards in [_number], [_bool] and [_string]
/// mean the known wrong-primitive cases arrive as a proper [PExprException]
/// with a readable message; this net is what keeps an unforeseen one from
/// escaping. Anything that is not a [PExprException] reports its own
/// `toString`, so a swallowed bug is still visible in the sink rather than
/// silent.
String _reason(Object failure) =>
    failure is PExprException ? failure.message : '$failure';

String _describe(HuiPreviewElement template) => switch (template.type) {
  'panel' => huiText('panel'),
  'cell' => huiText('cell'),
  'slot' => huiText('slot'),
  'label' => huiText('label'),
  _ => template.type,
};

void _expand(
  HuiPreviewDoc doc,
  HuiPreviewElement template,
  PreviewSim sim,
  _Budget budget,
  List<CardItem> out,
  void Function(String) sink,
  GlossEmojiResolver emoji,
) {
  final HuiPreviewRepeat? repeat = template.repeat;
  if (repeat == null) {
    budget.take();
    _emit(doc, template, sim, sim, out, sink, emoji);
    return;
  }
  int count = _repeatCount(repeat, sim, sink);
  if (count > budget.remaining) {
    sink(
      huiText(
        'repeat of {count} truncated at the {limit} element cap',
        <String, Object?>{'count': count, 'limit': previewMaxTotalTemplates},
      ),
    );
    count = budget.remaining;
  }
  final String name = _repeatVar(repeat);
  for (int index = 0; index < count; index++) {
    budget.take();
    // One scope per instance, holding this instance's loop value. The plugin
    // hands the same scope to the live cell/label closures it builds here; the
    // editor evaluates them inline instead, off the same scope.
    _emit(
      doc,
      template,
      sim,
      _RepeatScope(sim, name, index.toDouble()),
      out,
      sink,
      emoji,
    );
  }
}

String _repeatVar(HuiPreviewRepeat repeat) {
  final String? name = repeat.varName;
  return name == null || name.isEmpty ? _defaultRepeatVar : name;
}

int _repeatCount(
  HuiPreviewRepeat repeat,
  PExprScope scope,
  void Function(String) sink,
) {
  final double raw = _number(repeat.count, 0, scope, 'repeat.count');
  // NaN and negative infinity both fail this, exactly as Java's `!(raw >= 1.0)`
  // does, so only a positive infinity reaches the branch below.
  if (!(raw >= 1.0)) return 0;
  // Java's `(long) Math.floor(raw)` saturates at Long.MAX_VALUE for anything
  // too large to fit, infinity included. Dart's `floor()` saturates the same
  // way for a finite overflow (1e300 floors to Long.MAX_VALUE) but THROWS an
  // UnsupportedError on infinity, so infinity is handled before the call — and
  // handled as TEXT, because the saturated value cannot be written as a Dart
  // int at all on the web (see [_javaLongMaxText]). It never needs to be a
  // number: it is over the cap by construction, so the count is truncated to
  // the cap and only the message carries the value.
  if (!raw.isFinite) {
    sink(
      huiText(
        'repeat count {count} exceeds {limit}, truncated',
        <String, Object?>{
          'count': _javaLongMaxText,
          'limit': previewMaxRepeatCount,
        },
      ),
    );
    return previewMaxRepeatCount;
  }
  final int count = raw.floor();
  if (count > previewMaxRepeatCount) {
    sink(
      huiText(
        'repeat count {count} exceeds {limit}, truncated',
        <String, Object?>{'count': count, 'limit': previewMaxRepeatCount},
      ),
    );
    return previewMaxRepeatCount;
  }
  return count;
}

void _emit(
  HuiPreviewDoc doc,
  HuiPreviewElement template,
  PreviewSim sim,
  PExprScope scope,
  List<CardItem> out,
  void Function(String) sink,
  GlossEmojiResolver emoji,
) {
  final String type = template.type;
  if (!_elementTypes.contains(type)) {
    throw PExprException(
      'type must be one of {types}',
      previewNoPosition,
      <String, Object?>{'types': _elementTypes.join(', ')},
    );
  }
  if (!_bool(previewShowExpression(template.show), true, scope, 'show') ||
      !_bool(template.visible, true, scope, 'visible')) {
    return;
  }
  final int x = _coordinate(template.x, 0, scope, 'x');
  final int y = _coordinate(template.y, 0, scope, 'y');
  final int z = _coordinate(template.z, _defaultZ(type), scope, 'z');
  final HuiIconStyle? style =
      template.style ?? (type == 'slot' ? doc.itemStyle : doc.textStyle);
  switch (type) {
    case 'panel':
      out.add(
        CardPanel(
          x,
          y,
          z,
          _coordinate(_required(template.width, 'width'), 0, scope, 'width'),
          _coordinate(_required(template.height, 'height'), 0, scope, 'height'),
          _color(_required(template.color, 'color'), 0, scope, 'color'),
          style: style,
        ),
      );
    case 'cell':
      final int size = _coordinate(
        _required(template.size, 'size'),
        0,
        scope,
        'size',
      );
      out.add(
        CardCell(
          x,
          y,
          z,
          size,
          _cellColor(template.color, scope, sink),
          style: style,
        ),
      );
    case 'slot':
      if (sim.inventorySize <= 0) {
        sink(huiText('slot: target has no inventory'));
        return;
      }
      final int size = _coordinate(
        _required(template.size, 'size'),
        0,
        scope,
        'size',
      );
      final int index = _coordinate(
        _required(template.index, 'index'),
        0,
        scope,
        'index',
      );
      out.add(
        CardSlot(
          x,
          y,
          z,
          size,
          _color(
            template.wellColor,
            previewDefaultWellColor.toDouble(),
            scope,
            'wellColor',
          ),
          index,
          _slotItem(sim, index),
          style: style,
          wellStyle: doc.textStyle,
        ),
      );
    case 'label':
      final int background = _color(
        template.background,
        _cardArgb(style?.backgroundArgb, 0).toDouble(),
        scope,
        'background',
      );
      final McTextResult parsed = _labelText(template.text, scope, sink, emoji);
      out.add(
        CardLabel(
          x,
          y,
          z,
          _flattenRuns(parsed),
          background,
          renderedText: parsed.renderedText,
          particleSpans: parsed.particleSpans,
          style: style,
          box: template.box,
        ),
      );
  }
}

double _defaultZ(String type) => switch (type) {
  'panel' => _defaultZPanel,
  'label' => _defaultZLabel,
  _ => _defaultZWell,
};

Object _required(Object? raw, String field) {
  if (raw == null) {
    throw PExprException(
      '{field} required',
      previewNoPosition,
      <String, Object?>{'field': field},
    );
  }
  return raw;
}

/// The stack the simulation holds in [index], or null for an empty or
/// out-of-range slot — the rule `PreviewStateAdapters` applies to a live
/// inventory.
SimSlotItem? _slotItem(PreviewSim sim, int index) {
  if (index < 0 || index >= sim.inventorySize) return null;
  for (final SimSlotItem item in sim.slotItems) {
    if (item.slot == index) return item.isEmpty ? null : item;
  }
  return null;
}

/// A cell's colour is one of the two fields the plugin keeps live; a failure
/// renders [previewTransparent] rather than dropping the cell.
int _cellColor(Object? raw, PExprScope scope, void Function(String) sink) {
  try {
    return _color(_required(raw, 'color'), 0, scope, 'color');
  } catch (failure) {
    sink(
      huiText('cell color: {reason}', <String, Object?>{
        'reason': _reason(failure),
      }),
    );
    return previewTransparent;
  }
}

/// A label's text is the other live field. It goes through
/// [parseMcDisplayText], the twin of the plugin's `TextUtils.parse` on the
/// whole label, so a document renders the same runs
/// the retired layouts built. A failure renders nothing.
McTextResult _labelText(
  String? raw,
  PExprScope scope,
  void Function(String) sink,
  GlossEmojiResolver emoji,
) {
  try {
    final Object sourceValue = _required(raw, 'text');
    if (sourceValue is! String) {
      _string(sourceValue, scope, 'text');
    }
    final String source = sourceValue as String;
    final GlossParticleTextRendered rendered = resolveGlossParticleText(
      glossApplyEmoji(
        _labelled(
          'text',
          () => evalString(_compileParticleText(source), scope),
        ),
        emoji,
      ),
    );
    return parseMcDisplayText(rendered.text)
        .withParticleSpans(rendered.text, rendered.spans);
  } catch (failure) {
    sink(
      huiText('label text: {reason}', <String, Object?>{
        'reason': _reason(failure),
      }),
    );
    return const McTextResult(lines: <List<McSpan>>[], warnings: <String>[]);
  }
}

List<StyledTextRun> _parseRuns(String text) {
  final McTextResult parsed = parseMcDisplayText(text);
  return _flattenRuns(parsed);
}

List<StyledTextRun> _flattenRuns(McTextResult parsed) {
  if (parsed.lines.length == 1) return parsed.lines.first;
  return <StyledTextRun>[
    for (int i = 0; i < parsed.lines.length; i++) ...<StyledTextRun>[
      if (i > 0) const McSpan(text: '\n'),
      ...parsed.lines[i],
    ],
  ];
}
