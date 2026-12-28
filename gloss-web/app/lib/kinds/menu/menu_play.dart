import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';
import 'package:block_stage/block_stage.dart' hide StageFrame, TextRun;

import '../../l10n/hui_localizations.dart';
import '../../model/model.dart';
import '../../preview/menu_place.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../session/editor_session.dart';
import '../../session/open_workspace.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_shot.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../world/sample_change.dart';
import 'component_grips.dart' show componentsOf;
import 'menu_lines.dart';
import 'menu_run.dart';
import 'menu_things.dart' show MenuPart;
import 'menu_tour.dart';
import 'menu_world.dart';
import 'played_menu.dart';

/// The menu before a player, to be tried: a press does what his click does,
/// and the screen shows what comes of it.
class MenuPlay extends StatefulWidget {
  const MenuPlay(this.context, {super.key});

  final PropertyContext context;

  static const SampleSwitch dies = SampleSwitch('dies', Words('Dies')),
      teleports = SampleSwitch('teleports', Words('Teleports')),
      isPoor = SampleSwitch('isPoor', Words('Has too few items'));

  @override
  State<MenuPlay> createState() => _MenuPlayState();
}

class _MenuPlayState extends State<MenuPlay> {
  PropertyContext get _part => widget.context;
  OpenWorkspace get _open => _part.workspace;
  EditorStore get _store => _open.store;

  late PlayedMenu _played;
  MenuTour? _tour;
  String? _plays;
  MenuRun get _run => _played.run;

  @override
  void initState() {
    _part.session.playback.addListener(_guide);
    _start();
  }

  @override
  void didUpdateWidget(MenuPlay oldWidget) {
    if (_open.workspace.activeId == _plays) return;
    _played.dispose();
    _start();
  }

  @override
  void dispose() {
    _part.session.playback.removeListener(_guide);
    _played.dispose();
  }

  void _start() {
    _plays = _open.workspace.activeId;
    _died = _own(MenuPlay.dies);
    _teleported = _own(MenuPlay.teleports);
    _played = PlayedMenu(_part, first: () => _store.menuId);
    _tour = MenuTour.take(_store);
    _played.player.seeks = _tour?.component;
  }

  /// Presses what the tour is about, once he looks at it.
  void _guide() {
    final MenuTour? tour = _tour;
    if (tour == null || !_played.player.hasFound) return;
    _tour = null;
    _played.player.seeks = null;
    for (final MenuPart part in _run.parts) {
      if (part.item.authoringId != tour.component || !part.takes) continue;
      _played.game.pressPart(part.id, second: tour.second, shift: tour.shift);
      return;
    }
  }

  bool _own(SampleSwitch row) =>
      _part.session.sample.extra<bool>(WorkspaceDocKind.menu, row);

  bool _died = false, _teleported = false;

  void _follow() {
    final bool dies = _own(MenuPlay.dies), teleports = _own(MenuPlay.teleports);
    if (dies && !_died) _played.game.run.died();
    if (teleports && !_teleported) _played.game.run.teleported();
    _died = dies;
    _teleported = teleports;
    _played.game.isPoor = _own(MenuPlay.isPoor);
  }

  void _reopen() {
    _played
      ..game.reopen()
      ..begin();
    setState(() {});
  }

  // --- the picture --------------------------------------------------------------

  WorldShot _draw(StageSituation now) {
    if (_store.unread != null) return WorldShot.unreadable();
    final HuiMenu menu = _store.menu;
    if (menu.components.isEmpty && menu.variants.isEmpty) {
      return WorldShot(
        nothing: huiText('This menu is empty'),
        remedy: (
          label: huiText('Design'),
          run: () => _part.session.showView(EditorView.visual),
        ),
      );
    }
    _follow();
    final HuiMenu shown = _run.menu ?? menu;
    _played.look(
      now,
      follows: _run.isOpen && shown.followPlayer && !shown.lockPosition,
    );
    if (_played.shown.isHidden) return _hidden(now);
    return _played.shot(
      now,
      lines: _linesOf(now),
      onPress: (Ray3 ray, WorldPress press) =>
          _press(ray, second: press.second, shift: press.shift),
      meets: (Ray3 ray) => !_run.isOpen || _run.meets(ray),
      caption: _captionOf(now),
    );
  }

  WorldShot _hidden(StageSituation now) {
    final SampleChange? change = SampleChange.towards(<Object?>[
      _run.menu!.extras['show'],
    ], _part.session.sample);
    return WorldShot(
      nothing: WorldShot.hidden,
      moves: _played.movesAt(now),
      remedy: change == null
          ? null
          : (
              label: change.words,
              run: () => change.apply(_part.session.sample),
            ),
    );
  }

  MenuLines _linesOf(StageSituation now) {
    final MenuLines lines = MenuLines(now, _store.menu, _run.place!);
    final bool isOwn = _run.id == _store.menuId;
    _played.line(lines, now, isOwn ? _store.selectionIds : const <String>{});
    if (isOwn && _store.previewShowCenter) lines.center();
    if (isOwn && !now.asPlayer) _depthOf(lines);
    if (isOwn &&
        (_store.previewShowDistanceSphere ||
            now.asPlayer && _played.player.stepsAt(now.ms))) {
      lines.reach();
    }
    return lines;
  }

  void _depthOf(MenuLines lines) {
    final HuiComponent? chosen = _store.selected;
    if (chosen == null || _store.selectionIds.length != 1) return;
    for (final MenuPart part in _played.shown.parts) {
      if (part.item.authoringId != chosen.id) continue;
      final int index = _store.lookComponents.indexOf(chosen);
      lines
        ..depth(part, chosen, componentsOf(_store).at(index))
        ..culled(part, _played.shown.entitiesOf(part));
      return;
    }
  }

  String? _captionOf(StageSituation now) => WorldShot.line(<String?>[
    if (!_run.isOpen)
      _run.end == MenuEnd.distance
          ? huiText('Closed by walking away')
          : huiText('Closed')
    else ...<String?>[
      if (_run.id != _store.menuId) _run.id,
      if (_played.shown.over case final String id)
        huiText('over {component}', <String, Object?>{'component': id}),
      if (now.asPlayer) _away(),
      if (_run.menu!.variants.isNotEmpty)
        huiText('look {look}', <String, Object?>{
          'look': _run.look?.id ?? huiText('Default'),
        }),
      if (now.asPlayer && _run.holdsPlayer) huiText('held in place'),
      _played.emptyList,
    ],
    _played.game.effects.saidAt(now.ms / 50),
  ]);

  String _away() {
    final MenuPlace place = _run.place!;
    final String far = _played.player.stands.feet
        .distanceTo(place.origin)
        .toStringAsFixed(1);
    final double most = _run.menu!.maxDistance ?? huiMaxDistanceCeiling;
    return most >= huiMaxDistanceCeiling || _run.menu!.lockPosition
        ? huiText('{distance} blocks away', <String, Object?>{'distance': far})
        : huiText('{distance} of {most} blocks away', <String, Object?>{
            'distance': far,
            'most': menuReach(most, place.offset).toStringAsFixed(1),
          });
  }

  // --- presses ----------------------------------------------------------------------

  void _press(Ray3 ray, {bool second = false, bool shift = false}) {
    _played.player.steer();
    if (!_run.isOpen) return _reopen();
    _played.game.press(ray, second: second, shift: shift);
  }

  @override
  Widget build(BuildContext context) => MenuWorld(
    part: _part,
    played: _played,
    label: huiText('The menu in the world'),
    draw: _draw,
    home: (StageSituation _) => _played.home,
    onPress: _press,
    tools: <WorkTool>[
      WorkTool(
        huiText('Reopen here'),
        icon: ArcaneIcon.mapPin,
        onPressed: _reopen,
        priority: 2,
      ),
    ],
  );
}
