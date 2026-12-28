import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';
import 'package:block_stage/block_stage.dart' hide StageFrame;
import 'package:block_stage/block_stage.dart' as blocks show StageFrame;

import '../l10n/hui_localizations.dart';
import '../property/property_context.dart';
import '../session/editor_session.dart';
import '../state/editor_store.dart' show EditorView;
import '../state/notifier.dart';
import 'hud/hud_mark.dart' show HudSheet;
import 'hud/hud_state.dart';
import 'hud/hud_view.dart';
import 'hud/parts/hotbar.dart';
import 'playback.dart';
import 'sample.dart';
import 'sample_popover.dart';
import 'sample_world_rows.dart';
import 'slots.dart';
import 'stage_frame.dart';
import 'stage_situation.dart';
import 'stage_state.dart';
import 'store_drag.dart';
import 'world_controller.dart';
import 'world_corners.dart';
import 'world_grip.dart';
import 'world_models.dart';
import 'world_shot.dart';
import 'world_stage_view.dart';

/// A stage with a world of its own.
///
/// [draw] says what stands in it. It runs after every change of the document
/// and of the sample, and while something moves once per game tick, or once
/// per frame with [everyFrame]. Only the world is drawn again for that, not
/// the bar over it.
class WorldStage extends StatefulWidget {
  const WorldStage({
    required this.part,
    required this.label,
    required this.draw,
    required this.home,
    this.run,
    this.followsEye = false,
    this.followsAim = false,
    this.everyFrame = false,
    this.asPlayer = false,
    this.person = false,
    this.hasPlayer = false,
    this.hasBoxes = false,
    this.screen,
    this.onScreen,
    this.onScreenDrag,
    this.onScreenRelease,
    this.onScreenScroll,
    this.over,
    this.on = const <Listenable>[],
    this.switches = const <Widget>[],
    this.tools = const <WorkTool>[],
    this.view = const <ViewSwitch>[],
    this.viewItems = const <ArcaneMenuItem>[],
    this.onKey,
    super.key,
  });

  final PropertyContext part;
  final String label;
  final WorldShot Function(StageSituation now) draw;

  /// What the camera holds until somebody turns it. Asked after every change
  /// of the document, for the whole of the run.
  final WorldHome Function(StageSituation now) home;

  /// What happens once. Null while everything goes on by itself.
  final StageRun? run;

  /// Whether [draw] reads the eye.
  final bool followsEye;

  /// Whether [draw] reads the aim, which changes with every move of the
  /// pointer.
  final bool followsAim;
  final bool everyFrame;

  /// Whether it starts with the view from the eyes of a player.
  final bool asPlayer;

  /// Whether a person can stand beside it for its size.
  final bool person;

  /// Whether a player is in the picture, who can be looked at from behind.
  final bool hasPlayer;

  /// Whether something has a box for presses.
  final bool hasBoxes;

  /// The player's screen in the view from his eyes.
  final HudState Function(StageSituation now)? screen;

  /// Hears of the presses on a window of [screen], such as a chest or a dialog.
  /// Without a window they go to the world.
  final void Function(HudPress press)? onScreen;

  /// The same for a drag on the window and for a wheel over it.
  final void Function(HudPress press)? onScreenDrag;
  final void Function()? onScreenRelease;
  final void Function(HudPress press, double way)? onScreenScroll;

  /// Boxes over [screen], such as the field of a chat. With them the screen
  /// shows in both views.
  final List<Widget> Function(HudSheet sheet, double gui)? over;

  /// What [screen] is read from besides the clock.
  final List<Listenable> on;
  final List<Widget> switches;
  final List<WorkTool> tools;

  /// What can be shown beside the block grid.
  final List<ViewSwitch> view;
  final List<ArcaneMenuItem> viewItems;
  final KeyHandler? onKey;

  @override
  State<WorldStage> createState() => _WorldStageState();
}

class _WorldStageState extends State<WorldStage> {
  late final EditorSession _session = widget.part.session;
  Playback get _playback => _session.playback;
  Sample get _sample => _session.sample;

  late final WorldController _world = WorldController(
    views: widget.part.workspace.store.worldCameras,
  );
  final StageMemory _memory = StageMemory();
  late WorldShot _shot;
  WorldModels? _models;

  bool _begun = false, _writes = false;
  bool _grid = false, _person = true, _behind = false, _boxes = false;

  /// Whether the run came to its end by itself, and the tick of the last
  /// picture.
  bool _over = false, _played = false;
  int _drawn = -1;

  @override
  void initState() {
    _world
      ..asPlayer = widget.asPlayer
      ..time = (() => _tick)
      ..onPick = _pick
      ..onHold = _grab
      ..cursor = _cursor
      ..addListener(_worldChanged)
      ..looked.addListener(_looked)
      ..pointed.addListener(_pointed);
    _shot = _drawNow();
    _playback.addListener(_ticked);
    _session.ui.addListener(_unfolded);
  }

  @override
  void didUpdateWidget(WorldStage oldWidget) {
    final StageRun? before = oldWidget.run, run = widget.run;
    // What listens to the world is being built right now, so the world hears
    // of the change once that is done.
    _shot = _drawNow();
    if (oldWidget.over != null && widget.over == null) _keepWalking();
    PageWindow.of(context).afterBuild(() {
      if (!mounted) return;
      if (_begun && before?.of != run?.of) {
        _begin();
      } else if (_begun && before != run) {
        _refit();
      }
      _open();
      _redraw();
    });
  }

  @override
  void dispose() {
    _pull?.finish(keeps: false);
    _playback.removeListener(_ticked);
    _session.ui.removeListener(_unfolded);
    _world
      ..looked.removeListener(_looked)
      ..pointed.removeListener(_pointed)
      ..removeListener(_worldChanged)
      ..dispose();
  }

  // --- the moment -------------------------------------------------------------

  /// Rests in its best moment before the run and after it.
  double get _tick {
    final double? best = widget.run?.best;
    return best != null && (!_begun || _over) ? best : _playback.tick;
  }

  StageSituation _now() => StageSituation(
    widget.part,
    ms: _playback.ms,
    tick: _tick,
    eye: _world.eye,
    models: _world.models,
    memory: _memory,
    seed: _playback.seed,
    distance: _distance,
    plays: _playback.playing,
    asPlayer: _world.asPlayer,
    fromBehind: _behind,
    boxes: _boxes,
    aim: widget.followsAim ? _aim : null,
    over: _pointedAt,
  );

  Ray3? get _aim {
    if (_world.asPlayer) {
      final Eye eye = _world.eye;
      return Ray3(eye.place, eye.forward);
    }
    return switch (_world.pointer) {
      final StagePoint at when _world.widthPx > 0 => _rayOf(at.x, at.y),
      _ => null,
    };
  }

  Ray3 _rayOf(double x, double y) =>
      _world.eye.rayThrough(x, y, _world.widthPx, _world.heightPx);

  /// The distance that somebody chose, for a kind that has one in its sample.
  double? get _asked =>
      !_sample.isNear &&
          sampleHasDistance(widget.part.workspace.store.docType.kind)
      ? _sample.distance
      : null;

  /// Where a player walks he is as far away as he went.
  double get _distance {
    final WorldHome? home = _home;
    return !_world.asPlayer || home == null || _world.seen == null
        ? _asked ?? Sample.near
        : (_world.eye.place - home.bounds.center).length;
  }

  void _begin() {
    _begun = true;
    final StageRun? run = widget.run;
    _playback.begin(
      length: run?.length,
      loops: run?.loops ?? false,
      rolls: run?.rolls ?? false,
      marks: run?.marks ?? const <PlayMark>[],
    );
    _over = run != null && !_playback.playing;
    _played = _playback.playing;
  }

  void _refit() {
    final StageRun? run = widget.run;
    _playback.refit(
      length: run?.length,
      loops: run?.loops ?? false,
      rolls: run?.rolls ?? false,
      marks: run?.marks ?? const <PlayMark>[],
    );
  }

  void _ticked() {
    if (!mounted || !_begun) return;
    final bool plays = _playback.playing;
    final bool turned = plays != _played;
    final double? length = _playback.length;
    if (plays) {
      _over = false;
    } else if (turned) {
      _over = length != null && _playback.tick >= length;
    } else {
      // Somebody moved the time by hand.
      _over = false;
    }
    _played = plays;
    final int tick = _playback.ms ~/ millisecondsPerTick;
    if (turned ||
        _shot.moves && (widget.everyFrame || !plays || tick != _drawn)) {
      return _redraw();
    }
    _watchWindow();
    if (!plays) _world.notify();
  }

  // --- the world --------------------------------------------------------------

  void _open() {
    _world.showDocument(widget.part.workspace.workspace.activeId);
    _world.sky = StageSky(dayTime: _sample.time.toDouble());
    // What is dragged moves, and not the camera with it.
    if (_pull == null) _frame();
  }

  void _frame() {
    final WorldHome home = widget.home(_now());
    _world.home = WorldHome(
      home.bounds,
      beside: _stands ? _placeOf(home) : home.beside,
      side: home.side + (_behind ? 180 : 0),
      down: home.down,
      below: home.below,
      at: home.at,
      away: _asked ?? home.away,
      look: home.look,
    );
    _home = home;
  }

  WorldHome? _home;

  bool get _stands => widget.person && _person && !_world.asPlayer;

  static const double _tall = 1.8, _wide = .6, _beside = 1.2;

  /// Of the person beside it.
  static Bounds3 _placeOf(WorldHome home) {
    final double x = home.bounds.min.x - _beside;
    return Bounds3(
      Vector3(x - _wide / 2, 0, home.at.z - _wide / 2),
      Vector3(x + _wide / 2, _tall, home.at.z + _wide / 2),
    );
  }

  Figure? _personOf(WorldHome home) {
    final Vector3 feet = _placeOf(home).center;
    return _memory.keep(
      'person',
      (feet.x, feet.z, _world.models),
      () => Figure(
        'person',
        place: Matrix4.placed(Vector3(feet.x, 0, feet.z)),
        parts: _world.models.body('player'),
        shadow: .5,
        pressable: false,
      ),
    );
  }

  void _worldChanged() {
    if (_writes || !mounted) return;
    if (identical(_world.models, _models)) return;
    _models = _world.models;
    _frame();
    _redraw();
  }

  /// Handles stand there while their group of Properties is open.
  void _unfolded() {
    final int groups = _session.ui.groupRevision;
    if (!mounted || !_begun || groups == _groups) return;
    _groups = groups;
    _redraw();
  }

  late int _groups = _session.ui.groupRevision;

  void _looked() {
    if (!mounted || _writes) return;
    if (widget.followsEye || widget.followsAim && _aim != null) _redraw();
  }

  void _pointed() {
    if (!mounted || _pull != null) return;
    final String? before = _pointedAt;
    _pointedAt = _findPointed();
    if (_pointedAt != before || widget.followsAim && !_world.asPlayer) {
      _redraw();
    }
  }

  /// What the pointer is on.
  String? _pointedAt;

  String? _findPointed() {
    final StagePoint? at = _world.pointer;
    final blocks.StageFrame? seen = _world.seen;
    if (at == null || seen == null) return null;
    final String? key = _gripAt(seen, at)?.key ?? seen.pick(at.x, at.y)?.key;
    return key == null || key.isEmpty ? null : key;
  }

  /// What is dragged now, from the kind and from the things themselves.
  Map<String, WorldGrip> _grips = const <String, WorldGrip>{};

  WorldShot _drawNow() {
    final StageSituation now = _now();
    final WorldShot shot = widget.draw(now);
    _grips = <String, WorldGrip>{...now.grips, ...shot.grips};
    return shot;
  }

  void _redraw() {
    final WorldShot last = _shot;
    _shot = _drawNow();
    _drawn = _playback.ms ~/ millisecondsPerTick;
    _put();
    _watchWindow(always: !_shot.framedLike(last));
  }

  void _watchWindow({bool always = false}) {
    final bool window = _hasWindow;
    if (!always && window == _window) return;
    final bool closes = _window && !window;
    setState(() => _window = window);
    if (closes) _keepWalking();
  }

  /// The player goes on with his keys when what had them is closed.
  void _keepWalking() {
    final PageWindow page = PageWindow.of(context);
    page.afterBuild(() {
      if (!page.hasFocus || page.holdsFocus(HudView.screen)) {
        page.focus(WorldStageView.keys, scrolls: false);
      }
    });
  }

  void _put() {
    _writes = true;
    _world
      ..show(<StageThing>[
        ..._shot.things,
        if (_home case final WorldHome home when _stands) ?_personOf(home),
      ])
      ..marks = <WorldMark>[
        for (final MapEntry<String, String> word in _shot.words.entries)
          WorldMark(
            word.key,
            word.value,
            onPress: _shot.presses.containsKey(word.key)
                ? () => _press(word.key)
                : null,
          ),
      ]
      ..grid = _grid
      ..holds = _shot.holds
      ..moves = _playback.playing;
    _writes = false;
  }

  // --- presses ----------------------------------------------------------------

  /// With the keyboard: as if the pointer were on the middle of it.
  void _press(String key) {
    final List<ScreenPoint> corners =
        _world.seen?.cornersOf(key) ?? const <ScreenPoint>[];
    if (corners.isEmpty) return;
    double x = 0, y = 0;
    for (final ScreenPoint corner in corners) {
      x += corner.x / corners.length;
      y += corner.y / corners.length;
    }
    final StageHit? hit = _world.seen?.pick(x, y);
    _shot.presses[key]?.call(
      WorldPress(
        hit?.point ?? Vector3.zero,
        row: hit?.key == key ? hit?.row : null,
      ),
    );
  }

  void _pick(StagePoint at) {
    final blocks.StageFrame? seen = _world.seen;
    if (seen == null) return;
    final StageHit? hit = seen.pick(at.x, at.y);
    final Ray3 ray = _rayOf(at.x, at.y);
    final WorldPress press = WorldPress(
      hit?.point ?? ray.at(_farOff),
      second: at.button == 2,
      shift: at.shift,
      row: hit?.row,
    );
    final void Function(WorldPress press)? own =
        _shot.presses[hit?.key] ??
        switch (_shot.onPress) {
          null => null,
          _ when !(_shot.meets?.call(ray) ?? true) => null,
          final void Function(Ray3, WorldPress) all => (
            WorldPress press,
          ) => all(ray, press),
        };
    if (own != null) return own(press);
    if (_world.asPlayer &&
        !_shot.holds &&
        hit != null &&
        hit.key.isEmpty &&
        !press.second) {
      _world.walk.walkTo(hit.point, stop: 0);
      _world.notify();
    }
  }

  double get _farOff => switch (_home) {
    final WorldHome home => (_world.eye.place - home.bounds.center).length,
    _ => 1,
  };

  StageCursor _cursor() {
    if (_pull case final _Pull pull) return pull.found.grip.held;
    final StagePoint? at = _world.pointer;
    final blocks.StageFrame? seen = _world.seen;
    if (at == null || seen == null) return StageCursor.arrow;
    if (_gripAt(seen, at) case final GripFound found) return found.grip.cursor;
    if (_shot.presses.isNotEmpty) {
      final StageHit? hit = seen.pick(at.x, at.y);
      if (hit != null &&
          hit.key.isNotEmpty &&
          _shot.presses.containsKey(hit.key)) {
        return StageCursor.pointer;
      }
    }
    return _shot.cursor ?? StageCursor.arrow;
  }

  // --- handles ----------------------------------------------------------------

  _Pull? _pull;

  GripFound? _gripAt(blocks.StageFrame seen, StagePoint at) =>
      _grips.isEmpty || widget.part.locked
      ? null
      : GripFound.at(seen, _grips, at);

  WorldHold? _grab(StagePoint at) {
    final blocks.StageFrame? seen = _world.seen;
    final GripFound? found = seen == null ? null : _gripAt(seen, at);
    return found == null ? null : _Pull(this, found, at);
  }

  // --- the frame around it ----------------------------------------------------

  void _look(bool asPlayer) {
    setState(() => _world.asPlayer = asPlayer);
    _turned();
  }

  void _turned() {
    _frame();
    _redraw();
  }

  void _show(void Function() change) {
    setState(change);
    _turned();
  }

  @override
  Widget build(BuildContext context) {
    if (!_begun) {
      PageWindow.of(context).afterBuild(() {
        if (!mounted || _begun) return;
        _open();
        _begin();
        _redraw();
      });
    }
    return StageFrame(
      world: _world,
      switches: <Widget>[
        WorkChoice<bool>(
          label: huiText('Camera'),
          value: _world.asPlayer,
          options: <WorkOption<bool>>[
            WorkOption<bool>(false, huiText('Orbit')),
            WorkOption<bool>(true, huiText('Player')),
          ],
          onChanged: _look,
        ),
        ...widget.switches,
      ],
      tools: widget.tools,
      onKey: widget.onKey,
      caption: _shot.caption,
      state: _state(),
      plays: _shot.lives || widget.run != null,
      viewItems: widget.viewItems,
      view: <ViewSwitch>[
        ...widget.view,
        if (widget.hasPlayer)
          ViewSwitch(
            huiText('From behind'),
            _behind,
            (bool shown) => _show(() => _behind = shown),
          ),
        if (widget.person)
          ViewSwitch(
            huiText('Person beside it'),
            _person,
            (bool shown) => _show(() => _person = shown),
          ),
        if (widget.hasBoxes)
          ViewSwitch(
            huiText('Press boxes'),
            _boxes,
            (bool shown) => _show(() => _boxes = shown),
          ),
        ViewSwitch(
          huiText('Block grid'),
          _grid,
          (bool shown) => _show(() => _grid = shown),
        ),
      ],
      picture: _world.asPlayer || _window || widget.over != null
          ? HudView(
              label: widget.label,
              world: _world,
              on: <Listenable>[_playback, ...widget.on],
              now: _screen,
              onPress: _window ? widget.onScreen : null,
              onDrag: _window ? widget.onScreenDrag : null,
              onRelease: _window ? widget.onScreenRelease : null,
              onScroll: _window ? widget.onScreenScroll : null,
              crosshair: _world.asPlayer,
              over: widget.over,
            )
          : StyledBox(
              styles: const <BoxStyle>[_room],
              children: <Widget>[WorldStageView(_world, label: widget.label)],
            ),
    );
  }

  /// Whether a window lies in front of the world. It shows beside the view of
  /// the camera as well.
  bool _window = false;

  HudState _screen() =>
      widget.screen?.call(_now()) ??
      (_world.asPlayer
          ? HudState(hotbar: HudHotbar.of(_sample))
          : const HudState());

  bool get _hasWindow =>
      widget.onScreen != null && widget.screen?.call(_now()).window != null;

  static const BoxStyle _room = BoxStyle(
    position: BoxPosition.relative,
    grow: 1,
    minWidth: Length.zero,
    minHeight: Length.px(160),
    overflowX: BoxOverflow.clip,
    overflowY: BoxOverflow.clip,
    textPicking: TextPicking.none,
  );

  StageState _state() => switch (_shot.nothing) {
    null => const StageReady(),
    final String nothing => StageEmpty(
      nothing,
      actions: <Widget>[
        if (_shot.inFile)
          Button.outline(
            label: huiText('Open Code'),
            size: ButtonSize.sm,
            onPressed: () => _session.showView(EditorView.code),
          )
        else ...<Widget>[
          if (_shot.remedy case (:final String label, :final VoidCallback run))
            Button.outline(label: label, size: ButtonSize.sm, onPressed: run),
          const _OpenSample(),
        ],
      ],
    ),
  };
}

/// A drag on a grip, one step of undo.
final class _Pull implements WorldHold {
  _Pull(this.stage, this.found, this.from);

  final _WorldStageState stage;
  final GripFound found;
  final StagePoint from;

  /// Begins with the first move.
  StoreDrag? _drag;

  @override
  void move(StagePoint at) {
    if (_drag == null) {
      _drag = StoreDrag(stage.widget.part.workspace.store);
      stage._pull = this;
      found.grip.onStart?.call(_rayOf(from));
    }
    found.grip.onDrag(_rayOf(at), at.shift);
  }

  Ray3 _rayOf(StagePoint at) => stage._rayOf(at.x + found.x, at.y + found.y);

  @override
  void end({required bool keeps}) {
    if (_drag == null) return;
    finish(keeps: keeps);
    // The camera did not follow what was dragged.
    stage._turned();
  }

  void finish({required bool keeps}) {
    final StoreDrag? drag = _drag;
    if (drag == null) return;
    _drag = null;
    stage._pull = null;
    drag.end(keeps: keeps);
    found.grip.onEnd?.call();
  }
}

class _OpenSample extends StatelessWidget {
  const _OpenSample();

  @override
  Widget build(BuildContext context) => WorkPopover(
    label: huiText('Sample'),
    width: 340,
    closeLabel: huiText('Close'),
    position: FloatingPosition.bottom,
    trigger: Button.outline(label: huiText('Open Sample'), size: ButtonSize.sm),
    builder: (VoidCallback _) => const SampleRows(),
  );
}
