import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart' show WorkTool;
import 'package:block_stage/block_stage.dart' hide StageFrame, TextRun;

import '../../l10n/hui_localizations.dart';
import '../../logic/world/panel_place.dart';
import '../../model/model.dart';
import '../../model/runtime_panel_definition.dart';
import '../../preview/menu_place.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../session/document_view.dart';
import '../../session/open_workspace.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_handles.dart';
import '../../stage/world_shot.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../world/sample_change.dart';
import '../../world/world_documents.dart' show WorldDocuments;
import '../menu/menu_lines.dart';
import '../menu/menu_play.dart';
import '../menu/menu_player.dart';
import '../menu/menu_run.dart';
import '../menu/menu_world.dart';
import '../menu/played_menu.dart';
import 'panel_document.dart';
import 'panel_ground.dart';
import 'panel_handles.dart';
import 'world_panel.dart' show worldPanelPart;

/// The world panel of a flow map where it hangs, with a player before it. In
/// Play his presses run; in Design its numbers are dragged.
class PanelStage extends StatefulWidget {
  const PanelStage(
    this.context, {
    this.edits = false,
    this.switches = const <Widget>[],
    this.tools = const <WorkTool>[],
    super.key,
  });

  final PropertyContext context;
  final bool edits;
  final List<Widget> switches;
  final List<WorkTool> tools;

  static const String _presses = 'presses', _sees = 'sees', _isBlind = 'none';

  /// What the permissions of the panel leave to the player.
  static const SampleChoice access = SampleChoice(
    'panelAccess',
    Words('Panel access'),
    _presses,
    <(String, Words)>[
      (_presses, Words('Sees and presses it')),
      (_sees, Words('Only sees it')),
      (_isBlind, Words('Does not see it')),
    ],
  );

  @override
  State<PanelStage> createState() => _PanelStageState();
}

class _PanelStageState extends State<PanelStage> {
  late PropertyContext _part;
  OpenWorkspace get _open => _part.workspace;
  EditorStore get _store => _open.store;

  late PlayedMenu _played;
  MenuRun get _run => _played.run;
  String? _plays;

  RuntimePanelDefinition? _board;
  PanelGround? _ground;
  double _pitch = 0;

  @override
  void initState() => _start();

  @override
  void didUpdateWidget(PanelStage oldWidget) {
    if (widget.context.workspace.workspace.activeId == _plays) {
      _part = PanelContext(widget.context);
      _read();
      return;
    }
    _played.dispose();
    _start();
  }

  @override
  void dispose() => _played.dispose();

  void _start() {
    _part = PanelContext(widget.context);
    _plays = _open.workspace.activeId;
    _ground = null;
    _pitch = 0;
    _read();
    _played = PlayedMenu(
      _part,
      first: () => _board?.rootMenuId ?? '',
      hangs: _hangs,
      start: _firstPlace(),
    );
  }

  void _read() => _board = panelOf(_store);

  bool get _goesAlong => _board?.follow.mode == RuntimePanelFollowMode.player;

  HuiMenu? get _root =>
      WorldDocuments(_store).of<HuiMenu>()[_board?.rootMenuId];

  // --- where it hangs -------------------------------------------------------------

  static const double _before = 3;

  /// He stands this far before the middle of the menu. A panel that follows
  /// him hangs where its offset says.
  MenuViewer _firstPlace() {
    final RuntimePanelDefinition? board = _board;
    final HuiMenu? root = _root;
    if (board == null || root == null || _goesAlong) return MenuPlayer.start;
    final MenuPlace place = _placeOf(root, board.transform);
    final Vector3 away = place.turned(0, 0, 1);
    final Vector3 flat = Vector3(away.x, 0, away.z);
    final Vector3 back = flat.length < .1
        ? const Vector3(0, 0, -1)
        : flat.normalized;
    final Vector3 middle = place.origin;
    return (
      feet: Vector3(middle.x, 0, middle.z) - back * _before,
      yaw: Eye(Vector3.zero, yaw: board.transform.yaw).yaw,
    );
  }

  /// [at] with its place on the stage. One that follows the player is there
  /// already.
  MenuPlace _placeOf(HuiMenu menu, RuntimePanelTransform at) {
    final Vector3 own = Vector3(at.x, at.y, at.z);
    MenuPlace hung(Vector3 place) =>
        panelMenuPlace(menu, at, place: place, uiScale: _store.previewUiScale);
    if (_goesAlong) return hung(own);
    final PanelGround ground = _ground = PanelGround.of(
      hung(own).origin,
      _ground,
    );
    return hung(ground.onStage(own));
  }

  /// The player has taken his step by then.
  MenuPlace _hangs(HuiMenu menu) => _placeOf(menu, _transform(_board!));

  /// The panel itself, from which the ranges are measured.
  Vector3 get _place => _hangs(_run.menu ?? _root!).feet;

  // --- the picture ----------------------------------------------------------------

  WorldShot _draw(StageSituation now) {
    final RuntimePanelDefinition? board = _board;
    if (board == null) return WorldShot.unreadable();
    if (_root == null) {
      return WorldShot(
        nothing: huiText('Choose a menu of this workspace.'),
        remedy: (
          label: huiText('World panel'),
          run: () => _part.session.editPart(worldPanelPart),
        ),
      );
    }
    if (now.asPlayer) _pitch = now.eye.pitch;
    final String access = _part.session.sample.extra<String>(
      WorkspaceDocKind.panel,
      PanelStage.access,
    );
    final bool isHidden =
        board.visibility.mode == RuntimePanelVisibilityMode.hidden ||
        access == PanelStage._isBlind;
    if (isHidden || !now.text.shows(board.show)) {
      return _hidden(isHidden ? null : board.show);
    }
    _played.game.isPoor = _part.session.sample.extra<bool>(
      WorkspaceDocKind.panel,
      MenuPlay.isPoor,
    );
    _played.look(
      now,
      follows: _goesAlong,
      isNear: () => access == PanelStage._presses && _isNear(board),
    );
    if (_played.shown.isHidden) return _hidden(_run.menu!.extras['show']);
    final bool isSeen = panelWithin(
      _played.player.stands.feet.distanceTo(_place),
      board.visibility.viewRange,
    );
    return _played.shot(
      now,
      lines: _linesOf(now, board),
      onPress: (Ray3 ray, WorldPress press) =>
          _press(ray, now, second: press.second, shift: press.shift),
      meets: (Ray3 ray) => !now.asPlayer || _meets(ray, board),
      caption: _captionOf(now, board, access, isSeen: isSeen),
      isSeen: isSeen,
      fires: !widget.edits,
    );
  }

  RuntimePanelTransform _transform(RuntimePanelDefinition board) =>
      panelTransformFor(
        board,
        feet: _played.player.stands.feet,
        yaw: _played.player.stands.yaw,
        pitch: _pitch,
      );

  /// In the view beside him the camera is farther away than he is.
  bool _meets(Ray3 ray, RuntimePanelDefinition board) =>
      _played.reaches &&
      _run.meets(ray) &&
      (ray.origin.distanceTo(_played.player.eye) > .01 ||
          _run.meets(ray, within: board.visibility.interactionRange));

  bool _isNear(RuntimePanelDefinition board) => panelWithin(
    _played.player.eye.distanceTo(_place),
    board.visibility.interactionRange,
  );

  WorldShot _hidden(Object? show) {
    final SampleChange? change = show == null
        ? null
        : SampleChange.towards(<Object?>[show], _part.session.sample);
    return WorldShot(
      nothing: WorldShot.hidden,
      remedy: change == null
          ? null
          : (
              label: change.words,
              run: () => change.apply(_part.session.sample),
            ),
    );
  }

  MenuLines _linesOf(StageSituation now, RuntimePanelDefinition board) {
    final MenuLines lines = MenuLines(
      now,
      _run.menu!,
      _run.place!,
      roots: const <JsonPath>[panelRoot],
    );
    _played.line(lines, now, const <String>{});
    if (widget.edits && !now.asPlayer) {
      panelHandles(
        lines.handles,
        board,
        _run.place!,
        moved: (Vector3 by, bool fine) => _move(board, by, fine),
      );
    }
    if (widget.edits ||
        _store.previewShowDistanceSphere ||
        _played.player.goes ||
        now.asPlayer && _played.player.stepsAt(now.ms)) {
      panelRanges(
        lines.handles,
        board.visibility,
        _place,
        eyes: MenuPlayer.eyes,
      );
    }
    return lines;
  }

  /// Moves the panel [by] blocks of the stage from where [board] has it. One
  /// that follows a player has numbers in his directions.
  void _move(RuntimePanelDefinition board, Vector3 by, bool fine) {
    final RuntimePanelTransform at = board.transform;
    final bool turns =
        _goesAlong && board.follow.rotation != RuntimePanelFollowRotation.fixed;
    final Vector3 own = turns
        ? Matrix4.rotationY(_played.player.stands.yaw).apply(by)
        : by;
    final double step = fine ? .01 : .05;
    // One that did not go keeps the digits that somebody typed.
    num next(double from, double way) => WorldHandles.tidy(
      way.abs() < 1e-6 ? from : WorldHandles.stepped(from + way, step),
    );
    _part.document.writeAll(<JsonPath, Object?>{
      _path('x'): next(at.x, own.x),
      _path('y'): next(at.y, own.y),
      _path('z'): next(at.z, own.z),
    }, step: 'change position');
  }

  static JsonPath _path(String key) =>
      panelRoot.join(const JsonPath('transform')).key(key);

  String? _captionOf(
    StageSituation now,
    RuntimePanelDefinition board,
    String access, {
    required bool isSeen,
  }) {
    final double far = _played.player.eye.distanceTo(_place);
    return WorldShot.line(<String?>[
      if (!isSeen)
        huiText('Too far away to be seen')
      else ...<String?>[
        if (_run.id != board.rootMenuId) _run.id,
        if (_played.shown.over case final String id)
          huiText('over {component}', <String, Object?>{'component': id}),
        if (access != PanelStage._presses)
          huiText('May not press it')
        else
          huiText('{distance} of {most} blocks away', <String, Object?>{
            'distance': far.toStringAsFixed(1),
            'most': _number(board.visibility.interactionRange),
          }),
        _played.emptyList,
      ],
      _played.game.effects.saidAt(now.ms / 50),
    ]);
  }

  static String _number(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);

  // --- presses --------------------------------------------------------------------

  void _press(
    Ray3 ray,
    StageSituation now, {
    bool second = false,
    bool shift = false,
  }) {
    _played.player.steer();
    if (_meets(ray, _board!)) {
      if (!widget.edits) _played.game.press(ray, second: second, shift: shift);
      return;
    }
    final Vector3? to = WorldHandles.onLevel(ray, 0);
    if (now.asPlayer || to == null || second) return;
    _played.player.goTo(Vector3(to.x, 0, to.z), _run.place!.origin, now);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => MenuWorld(
    part: _part,
    played: _played,
    label: huiText('The panel in the world'),
    draw: _draw,
    home: (StageSituation _) => _played.home,
    onPress: (Ray3 ray, {bool shift = false}) {
      if (!widget.edits) _played.game.press(ray, shift: shift);
    },
    switches: widget.switches,
    tools: widget.tools,
    lines: panelLines,
  );
}
