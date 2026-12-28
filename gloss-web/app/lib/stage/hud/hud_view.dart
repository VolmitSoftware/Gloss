import 'dart:async';
import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart';

import '../../logic/text/glyph_sheet.dart';
import '../../services/image_library.dart';
import '../../session/editor_scope.dart';
import '../../session/editor_session.dart';
import '../../session/watch.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';
import '../brush.dart';
import '../slots.dart';
import '../world_controller.dart';
import '../world_stage_view.dart';
import 'hud_font.dart';
import 'hud_glyphs.dart';
import 'hud_mark.dart';
import 'hud_pack.dart';
import 'hud_painter.dart';
import 'hud_state.dart';

/// The size of one pixel of the game, for every stage until the page closes.
/// It is the setting of the player: 0 for Auto.
final class HudScale extends ChangeNotifier {
  HudScale._();

  factory HudScale.of(EditorSession session) =>
      _scales[session] ??= HudScale._();

  static final Expando<HudScale> _scales = Expando<HudScale>();

  int get asked => _asked;
  int _asked = 0;
  set asked(int value) {
    if (value == _asked) return;
    _asked = value;
    notifyListeners();
  }
}

/// A press on the player's screen, in pixels of the game.
final class HudPress {
  const HudPress(
    this.x,
    this.y,
    this.sheet, {
    this.spot,
    this.second = false,
    this.shift = false,
  });

  final double x, y;

  /// What lies where, for whoever measures.
  final HudSheet sheet;

  /// Null for the world behind everything.
  final HudSpot? spot;

  /// The right button, or a long press of a finger.
  final bool second;
  final bool shift;

  Object? get id => spot?.id;
}

/// The player's screen: the world, the crosshair, and over them [now] in
/// letters and sprites of the game.
class HudView extends StatefulWidget {
  const HudView({
    required this.label,
    required this.world,
    required this.on,
    required this.now,
    this.onPress,
    this.onGrab,
    this.onDrag,
    this.onRelease,
    this.onLost,
    this.onScroll,
    this.crosshair = true,
    this.input = const StageInput(),
    this.over,
    super.key,
  });

  /// Describes the picture. What it says follows as text that is not seen.
  final String label;
  final WorldController world;

  /// Tell when [now] can have another answer.
  final List<Listenable> on;

  /// Read with every frame. Only what differs is painted.
  final HudState Function() now;

  final void Function(HudPress press)? onPress;

  /// Whether what lies there can be dragged. A press on it is only told when
  /// the pointer lets go without a way.
  final bool Function(HudPress press)? onGrab;

  /// The pointer moves with the button down. [onRelease] ends it. When the
  /// page takes the pointer away, [onLost] comes before.
  final void Function(HudPress press)? onDrag;
  final void Function()? onRelease, onLost;

  /// A wheel, two fingers, or one that moves over a touch screen. The number is
  /// the way downwards in pixels of the game.
  final void Function(HudPress press, double way)? onScroll;
  final bool crosshair;

  /// What the stage does itself with the pointer and the keys of the world.
  final StageInput input;

  /// Boxes over the screen, such as the field of the chat. The number is the
  /// size of a pixel of the game.
  final List<Widget> Function(HudSheet sheet, double gui)? over;

  /// The box of the whole screen.
  static const String screen = 'hud-screen';

  /// The box over a spot, to hang a menu on. [at] counts those of one thing.
  static String idOf(Object id, [int at = 0]) => 'hud-$id-$at';

  @override
  State<HudView> createState() => _HudViewState();
}

class _HudViewState extends State<HudView> {
  EditorSession? _session;
  late HudPack _pack;
  late HudPainter _painter;
  late final _Screen _screen = _Screen();
  List<Listenable> _heard = const <Listenable>[];

  @override
  void didUpdateWidget(HudView oldWidget) => _follow();

  @override
  void dispose() {
    _hold?.cancel();
    for (final Listenable source in _heard) {
      source.removeListener(_update);
    }
    if (_session != null) _pack.removeListener(_repaint);
    _screen.dispose();
  }

  /// Runs while the boxes are built, which then show the new state anyway.
  void _follow() {
    for (final Listenable source in _heard) {
      source.removeListener(_update);
    }
    _heard = <Listenable>[...widget.on, HudScale.of(_session!)];
    for (final Listenable source in _heard) {
      source.addListener(_update);
    }
    _show();
  }

  bool _show() {
    final EditorSession session = _session!;
    if (session.open?.store case final EditorStore store) {
      _screen.bring(store.workspaceGlyphs, store.images, _pack.font);
    }
    return _screen.show(
      widget.now(),
      _pack,
      asked: HudScale.of(session).asked,
      tick: session.playback.ms ~/ 50,
    );
  }

  void _update() {
    if (_show()) _screen.tell();
  }

  /// A picture that arrives changes no mark, only what is painted for it.
  void _repaint() {
    _show();
    _screen.tell();
  }

  void _paint(Brush brush, double width, double height) {
    if (_screen.measure(width, height, brush.density)) _update();
    final HudSheet? sheet = _screen.sheet;
    if (sheet == null) return;
    _marks(brush, sheet, sheet.marks.skip(sheet.behind));
  }

  void _paintBehind(Brush brush, double width, double height) {
    final HudSheet? sheet = _screen.sheet;
    if (sheet == null) return;
    _marks(brush, sheet, sheet.marks.take(sheet.behind));
  }

  void _marks(Brush brush, HudSheet sheet, Iterable<HudMark> marks) =>
      _painter.paintMarks(brush, marks, sheet.font, _screen.gui);

  // --- the pointer ------------------------------------------------------------

  static const Duration _long = Duration(milliseconds: 500);

  Timer? _hold;
  StagePoint? _down;

  /// Where the pointer took hold of something, until it goes somewhere.
  StagePoint? _grab;

  /// A press that is told once the page is through with it. The page gives the
  /// focus away with a press, so a field that opens at once would lose it.
  HudPress? _pressed;

  void _tellPressed() {
    final HudPress? press = _pressed;
    _pressed = null;
    if (mounted) _tell(press);
  }

  HudPress? _press(StagePoint at, {bool second = false}) {
    final HudSheet? sheet = _screen.sheet;
    if (sheet == null) return null;
    final double x = at.x / _screen.gui, y = at.y / _screen.gui;
    return HudPress(
      x,
      y,
      sheet,
      spot: sheet.at(x, y),
      second: second || at.button == 2,
      shift: at.shift,
    );
  }

  void _tell(HudPress? press) {
    if (press == null) return;
    final void Function(HudPress press)? all = widget.onPress;
    all == null ? press.spot?.onPress?.call() : all(press);
  }

  void _onPress(StagePoint at) {
    if (at.button == 1) return;
    _grab = null;
    if (at.button == 0) {
      final HudPress? press = _press(at);
      if (press != null && (widget.onGrab?.call(press) ?? false)) _grab = at;
    }
    final bool drags = widget.onDrag != null && widget.onGrab == null;
    if (!at.touch && _grab == null || drags) {
      _down = null;
      _pressed = _press(at);
      Timer.run(_tellPressed);
      return;
    }
    // A finger that stays is the second button.
    _down = at;
    _hold?.cancel();
    if (!at.touch) return;
    _hold = Timer(_long, () {
      final StagePoint? held = _down;
      _down = _grab = null;
      if (held != null && mounted) _tell(_press(held, second: true));
    });
  }

  void _onTravel(StagePoint at, double dx, double dy, double zoom) {
    final HudPress? press = _press(at);
    if (press == null) return;
    // The page tells a wheel as a zoom.
    final double wheel = -math.log(zoom) / .0015;
    widget.onScroll?.call(press, (wheel - dy) / _screen.gui);
  }

  StagePoint? _finger;

  void _onMove(StagePoint at) {
    _tellPressed();
    if (at.touch) {
      final StagePoint? before = _finger;
      _finger = at;
      if (before != null) _onTravel(at, 0, at.y - before.y, 1);
    }
    final StagePoint? down = _down;
    if (down != null &&
        math.max((at.x - down.x).abs(), (at.y - down.y).abs()) >
            (at.touch ? 8 : 3)) {
      _down = _grab = null;
    }
    _point(at);
    if (_grab != null) return;
    final HudPress? press = _press(at);
    if (press != null) widget.onDrag?.call(press);
  }

  void _onRelease(StagePoint? at) {
    _tellPressed();
    _hold?.cancel();
    _finger = null;
    final StagePoint? down = _down;
    _down = _grab = null;
    if (at != null && down != null) _tell(_press(at));
    if (at == null) widget.onLost?.call();
    widget.onRelease?.call();
    if (at?.touch ?? true) _point(null);
  }

  void _point(StagePoint? at) {
    _screen.pointer = at == null
        ? null
        : (x: at.x / _screen.gui, y: at.y / _screen.gui);
    _update();
  }

  StageCursor _cursor() {
    final ({double x, double y})? at = _screen.pointer;
    if (at == null || widget.onPress == null) return StageCursor.arrow;
    return _screen.sheet?.at(at.x, at.y)?.cursor ?? StageCursor.arrow;
  }

  // --- the picture ------------------------------------------------------------

  static const BoxStyle _all = BoxStyle(
    position: BoxPosition.absolute,
    top: Length.zero,
    right: Length.zero,
    bottom: Length.zero,
    left: Length.zero,
  );
  static const BoxStyle _room = BoxStyle(
    position: BoxPosition.relative,
    grow: 1,
    minWidth: Length.zero,
    minHeight: Length.px(160),
    overflowX: BoxOverflow.clip,
    overflowY: BoxOverflow.clip,
    textPicking: TextPicking.none,
    background: Color(0xFF6E9BE8),
  );

  /// Wider than the stage, or its blurred edge lets the ground shine through.
  static const BoxStyle _behindScreen = BoxStyle(
    top: Length.px(-12),
    right: Length.px(-12),
    bottom: Length.px(-12),
    left: Length.px(-12),
    filter: BoxFilter(blur: 5, brightness: .75),
  );

  static const BoxStyle _passes = BoxStyle(catchesPointer: false);

  /// Takes back what [_behindScreen] is wider.
  static const BoxStyle _withinBlur = BoxStyle(
    top: Length.px(12),
    right: Length.px(12),
    bottom: Length.px(12),
    left: Length.px(12),
  );

  @override
  Widget build(BuildContext context) {
    if (_session == null) {
      _session = EditorScope.of(context);
      _pack = HudPack.of(_session!.host)..addListener(_repaint);
      _painter = HudPainter(_pack);
      _follow();
    }
    final bool takes = widget.onPress != null;
    return StyledBox(
      id: HudView.screen,
      // A press on the canvas gives the keys to what is around it.
      tabIndex: -1,
      semantics: BoxSemantics(role: BoxRole.group, label: widget.label),
      styles: const <BoxStyle>[_room],
      children: <Widget>[
        Watch<bool>(
          on: <Listenable>[_screen.look],
          pick: () => _screen.blurs,
          builder: (BuildContext context, bool blurs) => StyledBox(
            styles: <BoxStyle>[_all, if (blurs) _behindScreen],
            children: <Widget>[
              WorldStageView(widget.world, label: '', input: widget.input),
              StyledBox(
                styles: <BoxStyle>[_all, _passes, if (blurs) _withinBlur],
                children: <Widget>[
                  if (widget.crosshair) _Crosshair(_screen, _pack),
                  if (blurs)
                    PlatformSlot<DrawnPicture>(
                      pictureSlot,
                      DrawnPicture(
                        label: '',
                        repaint: _screen,
                        paint: _paintBehind,
                      ),
                      fallback: const SizedBox.shrink(),
                    ),
                ],
              ),
            ],
          ),
        ),
        PlatformSlot<DrawnPicture>(
          pictureSlot,
          DrawnPicture(
            label: '',
            repaint: _screen,
            paint: _paint,
            cursor: _cursor,
            input: StageInput(
              onPress: takes ? _onPress : null,
              onMove: takes ? _onMove : null,
              onRelease: takes ? _onRelease : null,
              onHover: takes ? _point : null,
              onLeave: takes ? () => _point(null) : null,
              onTravel: widget.onScroll == null ? null : _onTravel,
            ),
          ),
          fallback: const SizedBox.shrink(),
        ),
        _Says(_screen),
        _Spots(_screen, onPress: _tell, all: takes),
        if (widget.over case final List<Widget> Function(HudSheet, double) over)
          Watch<(HudSheet?, double)>(
            on: <Listenable>[_screen.look],
            pick: () => (_screen.sheet, _screen.gui),
            builder: (BuildContext context, (HudSheet?, double) seen) =>
                Collection(
                  children: <Widget>[
                    if (seen.$1 case final HudSheet sheet)
                      ...over(sheet, seen.$2),
                  ],
                ),
          ),
      ],
    );
  }
}

/// What is on the canvas, and what the page around it has to know of that.
final class _Screen extends ChangeNotifier {
  /// Tells when anything of [spots], [says], [gui] and [blurs] is another.
  final ChangeNotifier look = ChangeNotifier();

  /// Until the canvas was measured.
  double _width = 640, _height = 480, _density = 1;
  double gui = 2;
  HudSheet? sheet;
  ({double x, double y})? pointer;
  List<HudSpot> spots = const <HudSpot>[];
  List<String> says = const <String>[];
  bool blurs = false;

  /// Whether the size is another one than before.
  bool measure(double width, double height, double density) {
    if (width == _width && height == _height && density == _density) {
      return false;
    }
    _width = width;
    _height = height;
    _density = density;
    return true;
  }

  HudGlyphs? _glyphs;
  bool _otherLetters = false;

  /// Gives [font] the letters of the glyph documents.
  void bring(GlyphSheet sheet, ImageLibrary? images, HudFont? font) {
    if (font == null) return;
    if (!(font.glyphs?.belongTo(sheet, images) ?? false)) {
      font.glyphs = HudGlyphs.from(sheet, images);
    }
    _otherLetters = !identical(font.glyphs, _glyphs);
    _glyphs = font.glyphs;
  }

  /// Answers whether anything differs.
  bool show(
    HudState state,
    HudPack pack, {
    required int asked,
    required int tick,
  }) {
    final double size = HudPainter.scaleFor(
      _width,
      _height,
      _density,
      asked: asked,
    );
    final List<String> says = state.spoken.toList(growable: false);
    final bool blurs = state.window?.blurs ?? false;
    final bool speaks = !_same(says, this.says);
    _looks = size != gui || blurs != this.blurs || speaks;
    if (speaks) this.says = says;
    gui = size;
    this.blurs = blurs;
    final HudFont? font = pack.font;
    if (font == null) return _looks;
    final HudSheet? before = sheet;
    final HudSheet next = sheet = state.lay(
      HudSheet(
        font,
        (_width / size - 1e-6).ceil(),
        (_height / size - 1e-6).ceil(),
        tick: tick,
        pointer: pointer,
      ),
    );
    if (!_same(next.spots, spots)) {
      spots = next.spots;
      _looks = true;
    }
    if (before == null ||
        before.width != next.width ||
        before.height != next.height) {
      _looks = true;
    }
    return _looks || _otherLetters || !_same(before!.marks, next.marks);
  }

  bool _looks = false;

  void tell() {
    notifyListeners();
    if (_looks) look.notifyListeners();
  }

  static bool _same<T extends Object>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void dispose() {
    look.dispose();
    super.dispose();
  }
}

/// The 15 by 15 pixels in the middle, which turn the colours of the world
/// around. The rest of the screen lies over them.
class _Crosshair extends StatelessWidget {
  const _Crosshair(this.screen, this.pack);

  final _Screen screen;
  final HudPack pack;

  @override
  Widget build(BuildContext context) => Watch<(double, int, int)>(
    on: <Listenable>[screen.look],
    pick: () =>
        (screen.gui, screen.sheet?.width ?? 0, screen.sheet?.height ?? 0),
    builder: (BuildContext context, (double, int, int) seen) {
      final (double gui, int width, int height) = seen;
      if (width == 0) return const SizedBox.shrink();
      return StyledBox(
        semantics: BoxSemantics.decoration,
        styles: <BoxStyle>[
          const BoxStyle(position: BoxPosition.absolute, catchesPointer: false),
          BoxStyle(
            left: Length.px((width - 15) ~/ 2 * gui),
            top: Length.px((height - 15) ~/ 2 * gui),
            width: Length.px(15 * gui),
            height: Length.px(15 * gui),
          ),
        ],
        children: <Widget>[
          PlatformSlot<DrawnPicture>(
            pictureSlot,
            DrawnPicture(
              label: '',
              inverts: true,
              repaint: pack,
              paint: (Brush brush, double width, double height) =>
                  HudPainter(pack).paintSprite(brush, 'hud/crosshair', gui),
            ),
            fallback: const SizedBox.shrink(),
          ),
        ],
      );
    },
  );
}

/// The texts of the screen for whoever cannot see it.
class _Says extends StatelessWidget {
  const _Says(this.screen);

  final _Screen screen;

  @override
  Widget build(BuildContext context) => Watch<List<String>>(
    on: <Listenable>[screen.look],
    pick: () => screen.says,
    builder: (BuildContext context, List<String> says) => StyledBox(
      styles: const <BoxStyle>[BoxStyle.spokenOnly],
      children: <Widget>[for (final String line in says) StyledBox.text(line)],
    ),
  );
}

typedef _Named = ({String id, HudSpot spot});

/// The things of the screen as buttons for the keyboard. The pointer goes
/// through them to the canvas, or to the world where the screen takes no
/// presses. The spots that take one themselves then catch it.
///
/// They are one stop of the Tab key, and the arrow keys go to the next one in
/// their direction.
class _Spots extends StatefulWidget {
  const _Spots(this.screen, {required this.onPress, required this.all});

  final _Screen screen;
  final void Function(HudPress press) onPress;

  /// Whether every spot answers.
  final bool all;

  @override
  State<_Spots> createState() => _SpotsState();
}

class _SpotsState extends State<_Spots> {
  String? _stop;

  /// Several spots can belong to one thing, such as the cells of a section.
  List<_Named> get _named {
    final Map<Object, int> seen = <Object, int>{};
    return <_Named>[
      for (final HudSpot spot in widget.screen.spots)
        if (spot.label != null && (widget.all || spot.onPress != null))
          (
            id: HudView.idOf(
              spot.id,
              seen.update(spot.id, (int at) => at + 1, ifAbsent: () => 0),
            ),
            spot: spot,
          ),
    ];
  }

  bool _key(KeyPress press) {
    if (press.control || press.meta || press.alt) return false;
    final (int, int)? way = switch (press.key) {
      BoxKey.arrowLeft => (-1, 0),
      BoxKey.arrowRight => (1, 0),
      BoxKey.arrowUp => (0, -1),
      BoxKey.arrowDown => (0, 1),
      _ => null,
    };
    final List<_Named> spots = _named;
    final _Named? here = _here(spots);
    if (way == null || here == null) return false;
    final _Named? next = _next(here.spot, spots, way);
    if (next == null) return true;
    setState(() => _stop = next.id);
    final PageWindow window = PageWindow.of(context);
    window.afterBuild(() => window.focus(next.id, scrolls: false));
    return true;
  }

  _Named? _here(List<_Named> spots) =>
      spots.where((_Named it) => it.id == _stop).firstOrNull ??
      spots.where((_Named it) => it.spot.pressed ?? false).firstOrNull ??
      spots.firstOrNull;

  /// The nearest one that way. What lies aside counts more than what is far.
  static _Named? _next(HudSpot from, List<_Named> spots, (int, int) way) {
    final (int dx, int dy) = way;
    _Named? best;
    double least = double.infinity;
    for (final _Named named in spots) {
      final HudSpot spot = named.spot;
      final double x = spot.x + spot.width / 2 - from.x - from.width / 2;
      final double y = spot.y + spot.height / 2 - from.y - from.height / 2;
      final double along = x * dx + y * dy;
      final double aside = (x * dy).abs() + (y * dx).abs();
      if (along <= 0) continue;
      final double far = along + aside * 3;
      if (far < least) {
        least = far;
        best = named;
      }
    }
    return best;
  }

  /// The button with the focus can be gone, as when its press opened a window.
  void _keepKeys(_Named? here) {
    final PageWindow window = PageWindow.of(context);
    if (!window.holdsFocus(HudView.screen)) return;
    window.afterBuild(() {
      if (!window.hasFocus) {
        window.focus(here?.id ?? HudView.screen, scrolls: false);
      }
    });
  }

  void _press(HudSpot spot, {bool shift = false}) => widget.onPress(
    HudPress(
      spot.x + spot.width / 2,
      spot.y + spot.height / 2,
      widget.screen.sheet!,
      spot: spot,
      shift: shift,
    ),
  );

  @override
  Widget build(BuildContext context) => Watch<(List<HudSpot>, double)>(
    on: <Listenable>[widget.screen.look],
    pick: () => (widget.screen.spots, widget.screen.gui),
    builder: (BuildContext context, (List<HudSpot>, double) seen) {
      final List<_Named> spots = _named;
      final double gui = seen.$2;
      final _Named? here = _here(spots);
      _keepKeys(here);
      if (spots.isEmpty) return const SizedBox.shrink();
      return StyledBox(
        onKey: _key,
        children: <Widget>[
          for (final (:String id, :HudSpot spot) in spots)
            StyledBox(
              tag: BoxTag.button,
              id: id,
              tabIndex: id == here?.id ? 0 : -1,
              semantics: BoxSemantics(label: spot.label, pressed: spot.pressed),
              onTap: () {
                _stop = id;
                _press(spot);
              },
              styles: <BoxStyle>[
                BoxStyle(
                  catchesPointer: !widget.all,
                  cursor: BoxCursor.pointer,
                ),
                const BoxStyle(
                  position: BoxPosition.absolute,
                  background: Color(0x00000000),
                  on: <BoxOn>[
                    BoxOn(
                      BoxWhen.focused,
                      BoxStyle(outline: BoxLine(2, Color(0xFFFFFFFF))),
                    ),
                  ],
                ),
                BoxStyle(
                  left: Length.px(spot.x * gui),
                  top: Length.px(spot.y * gui),
                  width: Length.px(spot.width * gui),
                  height: Length.px(spot.height * gui),
                ),
              ],
            ),
        ],
      );
    },
  );
}
