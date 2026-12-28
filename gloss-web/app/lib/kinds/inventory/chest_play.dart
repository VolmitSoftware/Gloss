import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../logic/mc_text.dart';
import '../../model/gloss_inventory.dart';
import '../../property/property_context.dart';
import '../../session/watch.dart';
import '../../stage/hud/hud_mark.dart';
import '../../stage/hud/hud_stage.dart';
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/hud_view.dart';
import '../../stage/hud/parts/hotbar.dart';
import '../../stage/hud/parts/window.dart';
import '../../state/notifier.dart';
import '../scoreboard/game_text.dart';
import 'chest_run.dart';
import 'chest_view.dart';

/// The chest as a player has it in front of him. A press runs the actions of a
/// slot, and what they do shows on the same screen.
class ChestPlay extends StatefulWidget {
  const ChestPlay(this.context, {super.key});

  final PropertyContext context;

  @override
  State<ChestPlay> createState() => _ChestPlayState();
}

class _ChestPlayState extends State<ChestPlay> {
  static const String _world = 'world';

  PropertyContext get _part => widget.context;
  late final ChestRun _run = ChestRun(
    _part.session,
    _part.workspace.store,
    (String text, {int color = mcDefaultTextColor}) =>
        GameText(_part, _part.session.playback.ms).read(text, color: color),
  );

  @override
  void dispose() => _run.dispose();

  @override
  Widget build(BuildContext context) => Watch<bool>(
    on: <Listenable>[_run.screens],
    pick: () => _run.screens.hasWindow,
    builder: (BuildContext context, bool window) => HudStage(
      part: _part,
      label: huiText('Chest window'),
      on: <Listenable>[_run],
      draw: _draw,
      onPress: _press,
      // A stage that drags has no long press, which is the right button of a
      // finger in the chest.
      onDrag: window ? _run.screens.drag : null,
      onScroll: window ? _run.screens.scroll : null,
      over: _run.screens.over,
      onKey: _run.key,
    ),
  );

  void _press(HudPress press) =>
      press.id == _world ? _run.reopen() : _run.press(press);

  HudDrawing _draw(GameText text) {
    final GlossInventoryDoc? document = _run.document;
    if (document == null) return HudDrawing.unreadable;
    if (!text.shows(document.extras['show'])) return HudDrawing.notShown;
    final HudWindow? window = _run.windowFor(text);
    final HudState standing = HudState(
      hotbar: HudHotbar.of(
        _part.session.sample,
        items: sampleItems(_part.session.catalogs),
      ),
      behind: <HudPart>[if (window == null) const _Again(_world)],
      window: window,
    );
    text.settles = _run.moves;
    final double tick = _part.session.playback.ticks;
    return HudDrawing(
      (double _) => _run.screens.on(
        _run.live.over(standing, _part.session.playback.ticks),
      ),
      caption: <String?>[
        _run.other,
        if (_run.live.soundAt(tick) case final String sound)
          huiText('Sound {sound}', <String, Object?>{'sound': sound}),
      ],
    );
  }
}

/// The world, where a press opens the chest again.
final class _Again implements HudPart {
  const _Again(this.id);

  final Object id;

  @override
  void lay(HudSheet sheet) => sheet.spot(
    id,
    0,
    0,
    sheet.width,
    sheet.height,
    label: huiTextKey('action.open', 'Open'),
  );

  @override
  Iterable<String> get spoken => const <String>[];
}
