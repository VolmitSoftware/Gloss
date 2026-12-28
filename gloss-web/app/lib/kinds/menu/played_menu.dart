import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart' show BoxKey, KeyPress;
import 'package:block_stage/block_stage.dart' hide StageFrame, TextRun;

import '../../l10n/hui_localizations.dart';
import '../../model/model.dart';
import '../../preview/menu_place.dart';
import '../../property/property_context.dart';
import '../../stage/slots.dart' show StageCursor;
import '../../stage/stage_situation.dart';
import '../../stage/stage_state.dart' show ViewSwitch;
import '../../stage/world_controller.dart' show WorldHome;
import '../../stage/world_shot.dart';
import '../../state/editor_store.dart';
import 'menu_game.dart';
import 'menu_lines.dart';
import 'menu_player.dart';
import 'menu_run.dart';
import 'menu_things.dart';

/// A menu in the world with the player before it: of its own document, or on
/// a panel. The stage around it says where it hangs and what else is there.
///
/// ```dart
/// final PlayedMenu played = PlayedMenu(part, first: () => store.menuId);
/// played.look(now, follows: false);
/// return played.shot(now, more: things, grips: grips, caption: words);
/// ```
final class PlayedMenu {
  PlayedMenu(
    PropertyContext part, {
    required String Function() first,
    MenuPlace Function(HuiMenu menu)? hangs,
    MenuViewer start = MenuPlayer.start,
  }) : _store = part.workspace.store,
       game = MenuGame(part, first: first, hangs: hangs),
       player = MenuPlayer(from: start);

  final EditorStore _store;
  final MenuGame game;
  final MenuPlayer player;
  MenuRun get run => game.run;

  // --- one moment ---------------------------------------------------------------

  /// What the last [look] saw: what hangs there, the part under the look, and
  /// the look itself.
  MenuShot shown = const MenuShot();
  MenuPart? over;
  Ray3? aim;

  /// Whether he was near enough to press something at the last [look].
  bool reaches = true;

  /// Lets the player do what he does by himself, and draws the menu for him.
  /// [isNear] is asked where he stands then: further away he points at nothing.
  void look(
    StageSituation now, {
    required bool follows,
    bool Function()? isNear,
  }) {
    player.pass(now, follows: follows);
    reaches = isNear?.call() ?? true;
    final Ray3? glance = run.isOpen
        ? player.glance(run.parts, run.place!.origin)
        : null;
    // On the way to a component the pointer does not take his look away.
    aim = player.seeks != null && !now.asPlayer
        ? glance ?? now.aim
        : now.aim ?? glance;
    shown = game.draw(now, by: player.stands, aim: reaches ? aim : null);
    over = shown.parts
        .where((MenuPart part) => part.id == shown.over)
        .firstOrNull;
  }

  bool movesAt(StageSituation now) =>
      shown.moves ||
      game.moves ||
      player.goes ||
      player.seeks != null ||
      now.plays && (player.glances || player.walks || player.stepsAt(now.ms));

  /// Where the look meets the part under it.
  Vector3? get seen {
    final double? far = aim == null ? null : over?.hit(aim!);
    return far == null ? null : aim!.at(far);
  }

  void begin() {
    player.begin();
    _covers = null;
  }

  // --- the picture --------------------------------------------------------------

  /// The lines over the parts that the switches of View ask for. A part whose
  /// component is [chosen] has its box in any case.
  void line(MenuLines lines, StageSituation now, Set<String> chosen) {
    final Vector3 eyes = now.eye.place;
    for (final MenuPart part in shown.parts) {
      if (_store.previewShowPlanes || chosen.contains(part.item.authoringId)) {
        lines.box(part, eyes);
      }
      if (_store.previewShowNormals) lines.normal(part, eyes);
      if (_store.previewShowAnchors) lines.anchor(part);
    }
    if (_store.previewShowPlanes && !now.asPlayer) {
      if (seen case final Vector3 at) lines.look(player.eye, at);
    }
  }

  /// The menu, the player, and what the last presses brought about. [onPress]
  /// hears of every press that [meets] takes. A menu that he does not see is
  /// not there, and without [fires] its parts only show.
  WorldShot shot(
    StageSituation now, {
    required MenuLines lines,
    required void Function(Ray3 ray, WorldPress press) onPress,
    required bool Function(Ray3 ray) meets,
    required String? caption,
    bool isSeen = true,
    bool fires = true,
  }) => WorldShot(
    things: <StageThing>[
      if (isSeen) ...shown.things,
      if (!now.asPlayer)
        player.figure('player', now, seen ?? run.place!.origin),
      ...lines.handles.things,
      ...game.soundAt(now),
      ...game.effects.particlesAt(now.ms / 50),
    ],
    grips: lines.handles.grips,
    words: <String, String>{
      if (isSeen)
        for (final MenuPart part in shown.parts)
          if (shown.keys[part.id] case final String key) key: _wordsOf(part),
    },
    presses: <String, void Function(WorldPress press)>{
      for (final MenuPart part
          in isSeen && fires && reaches ? shown.parts : const <MenuPart>[])
        if (part.takes)
          if (shown.keys[part.id] case final String key)
            key: (WorldPress press) => game.pressPart(
              part.id,
              second: press.second,
              shift: press.shift,
            ),
    },
    onPress: onPress,
    meets: meets,
    cursor: over == null || now.asPlayer ? null : StageCursor.pointer,
    caption: caption,
    moves: movesAt(now),
    holds: run.holdsPlayer,
  );

  static String _wordsOf(MenuPart part) {
    final String words = part.item.text?.plainLines.join(' ').trim() ?? '';
    return words.isEmpty ? part.id : words;
  }

  /// The words for a list without entries, which nobody sees otherwise.
  String? get emptyList {
    final Set<String?> filled = <String?>{
      for (final MenuPart part in shown.parts) part.item.authoringId,
    };
    for (final HuiComponent component
        in run.look?.components ?? run.menu!.components) {
      if (component.data is HuiListData && !filled.contains(component.id)) {
        return huiText('{component} has no entries here', <String, Object?>{
          'component': component.id,
        });
      }
    }
    return null;
  }

  // --- the camera -----------------------------------------------------------------

  /// The menu fills this much of the width or of the height.
  static const double _wide = .62, _tall = .45;

  /// The camera stands this far to his right, so that he is at the left edge
  /// and covers nothing.
  static const double _side = 32;

  /// A single button does not come nearer than a menu of this size, in blocks.
  static const double _leastWide = 2.4, _leastTall = 1.4;

  /// Everything that the menu has covered since it opened, so that a text that
  /// changes its length leaves the camera where it is.
  ({Object of, Bounds3 bounds})? _covers;

  WorldHome get home {
    if (run.place == null) return WorldHome.empty;
    final Bounds3 menu = _bounds;
    final Vector3 half = menu.size * .5;
    final Vector3 room = Vector3(
      math.max(half.x, _leastWide / 2) * WorldHome.fill / _wide,
      math.max(half.y, _leastTall / 2) * WorldHome.fill / _tall,
      half.z * WorldHome.fill / _wide,
    );
    return WorldHome(
      Bounds3(menu.center - room, menu.center + room),
      beside: player.bounds,
      side: 180 - player.opened.yaw + _side,
      at: player.from.feet,
      away: 0,
      look: menu.center,
    );
  }

  Bounds3 get _bounds {
    final List<MenuPart> parts = _atRest;
    final Object of = (run.id, run.look?.id, _store.documentRevision);
    if (parts.isEmpty) {
      return _covers?.bounds ??
          Bounds3(
            run.place!.origin - const Vector3(1, .5, 0),
            run.place!.origin + const Vector3(1, .5, 0),
          );
    }
    final Bounds3 bounds = Bounds3.around(<Vector3>[
      for (final MenuPart part in parts)
        ...part.box.corners(part.item.box.w, part.item.box.h),
    ]);
    final Bounds3 all = switch (_covers) {
      (of: final Object before, bounds: final Bounds3 covered)
          when before == of =>
        covered.union(bounds),
      _ => bounds,
    };
    _covers = (of: of, bounds: all);
    return all;
  }

  /// The parts where they hung before they followed anybody.
  List<MenuPart> get _atRest =>
      run.hangs == null && (player.walks || run.menu!.followPlayer)
      ? <MenuPart>[
          for (final MenuPart part in run.parts)
            MenuPart(
              part.item,
              part.place.moved(player.opened.feet, player.opened.yaw),
            ),
        ]
      : run.parts;

  // --- the keyboard -----------------------------------------------------------------

  /// Enter presses along [aim], the digits turn the lines on.
  bool key(
    KeyPress press, {
    required Ray3? aim,
    required List<ViewSwitch> lines,
    required void Function(Ray3 ray, {bool shift}) onPress,
  }) {
    if (game.key(press)) return true;
    if (press.control || press.meta || press.alt) return false;
    if (press.key == BoxKey.enter) {
      if (aim == null) return false;
      onPress(aim, shift: press.shift);
      return true;
    }
    // Some keyboards type the digits with Shift, so the place of the key
    // counts.
    final int? number = int.tryParse(press.place ?? press.character ?? '');
    if (number == null || number < 1 || number > lines.length) return false;
    final ViewSwitch line = lines[number - 1];
    line.onChanged(!line.value);
    return true;
  }

  void dispose() => game.dispose();
}
