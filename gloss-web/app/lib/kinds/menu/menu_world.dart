import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';
import 'package:block_stage/block_stage.dart' show Ray3;

import '../../property/property_context.dart';
import '../../session/watch.dart';
import '../../stage/stage_situation.dart';
import '../../stage/stage_state.dart' show ViewSwitch;
import '../../stage/world_controller.dart' show WorldHome;
import '../../stage/world_shot.dart';
import '../../stage/world_stage.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';
import 'canvas_menus.dart' show uiScaleMenu;
import 'menu_game.dart';
import 'menu_lines.dart';
import 'played_menu.dart';

/// The stage around a menu that somebody plays with: his screen, the keys and
/// the switches for the lines.
class MenuWorld extends StatefulWidget {
  const MenuWorld({
    required this.part,
    required this.played,
    required this.label,
    required this.draw,
    required this.home,
    required this.onPress,
    this.tools = const <WorkTool>[],
    this.switches = const <Widget>[],
    this.lines = menuLines,
    super.key,
  });

  final PropertyContext part;
  final PlayedMenu played;
  final String label;
  final WorldShot Function(StageSituation now) draw;
  final WorldHome Function(StageSituation now) home;

  /// Enter, in the view from his eyes.
  final void Function(Ray3 ray, {bool shift}) onPress;
  final List<WorkTool> tools;
  final List<Widget> switches;

  /// What can be drawn over it, in the order of the digits.
  final List<ViewSwitch> Function(EditorStore store) lines;

  @override
  State<MenuWorld> createState() => _MenuWorldState();
}

class _MenuWorldState extends State<MenuWorld> {
  EditorStore get _store => widget.part.workspace.store;
  MenuGame get _game => widget.played.game;

  late MenuGame _heard;
  bool _moves = false;
  Ray3? _aim;

  @override
  void initState() => _listen();

  @override
  void didUpdateWidget(MenuWorld oldWidget) {
    if (identical(_heard, _game)) return;
    _heard.removeListener(_changed);
    _listen();
  }

  @override
  void dispose() => _heard.removeListener(_changed);

  void _listen() => _heard = _game..addListener(_changed);

  /// While something moves the stage asks by itself.
  void _changed() {
    if (!mounted || _moves && widget.part.session.playback.playing) return;
    setState(() {});
  }

  WorldShot _draw(StageSituation now) {
    _aim = now.asPlayer ? now.aim : null;
    final WorldShot shot = widget.draw(now);
    _moves = shot.moves;
    return shot;
  }

  /// What the lines and the size follow besides the document.
  Object get _shown => (
    _store.previewShowPlanes,
    _store.previewShowNormals,
    _store.previewShowAnchors,
    _store.previewShowCenter,
    _store.previewShowDistanceSphere,
    _store.previewUiScale,
    _store.selectionIds.join('\n'),
  );

  @override
  Widget build(BuildContext context) => Watch<Object>(
    on: <Listenable>[_store],
    pick: () => _shown,
    builder: (BuildContext _, Object _) => WorldStage(
      part: widget.part,
      label: widget.label,
      everyFrame: true,
      followsEye: true,
      followsAim: true,
      home: widget.home,
      draw: _draw,
      screen: _game.screenAt,
      onScreen: _game.onScreen,
      onScreenDrag: _game.onScreenDrag,
      onScreenRelease: () {},
      onScreenScroll: _game.onScreenScroll,
      over: _game.over,
      on: <Listenable>[_game],
      onKey: (KeyPress press) => widget.played.key(
        press,
        aim: _aim,
        lines: widget.lines(_store),
        onPress: widget.onPress,
      ),
      tools: widget.tools,
      switches: widget.switches,
      view: <ViewSwitch>[
        for (final (int index, ViewSwitch each) in widget.lines(_store).indexed)
          ViewSwitch(
            each.label,
            each.value,
            each.onChanged,
            shortcut: WorkShortcut('${index + 1}', each.label),
          ),
      ],
      viewItems: <ArcaneMenuItem>[uiScaleMenu(widget.part.session, _store)],
    ),
  );
}
