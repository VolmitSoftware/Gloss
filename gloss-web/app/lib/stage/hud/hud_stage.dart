import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../kinds/scoreboard/game_text.dart';
import '../../l10n/hui_localizations.dart';
import '../../property/property_context.dart';
import '../../session/editor_session.dart';
import '../../session/watch.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';
import '../playback.dart';
import '../sample_popover.dart';
import '../stage_frame.dart';
import '../stage_state.dart';
import '../world_controller.dart';
import 'hud_mark.dart';
import 'hud_state.dart';
import 'hud_view.dart';
import 'hud_world.dart';

/// What the player sees in one tick of the game.
final class HudDrawing {
  const HudDrawing(
    HudState Function(double tick) this.at, {
    this.caption = const <String?>[],
  }) : nothing = null,
       _way = _Way.none;

  /// Nothing is drawn, for a reason that the sample decides.
  const HudDrawing.hidden(
    String this.nothing, {
    this.caption = const <String?>[],
  }) : at = null,
       _way = _Way.sample;

  /// Nothing is drawn, for a reason that stands in the document.
  const HudDrawing.none(String this.nothing, {this.caption = const <String?>[]})
    : at = null,
      _way = _Way.none;

  const HudDrawing._(String this.nothing, this._way)
    : at = null,
      caption = const <String?>[];

  /// The document has another shape than its kind.
  static HudDrawing get unreadable =>
      HudDrawing._(huiText('This file cannot be read'), _Way.code);

  /// The hidden document of every kind.
  static HudDrawing get notShown => HudDrawing.hidden(
    huiText('The show condition is false for this sample.'),
  );

  /// The screen at a moment of the run, `Playback.tick`. It is asked with
  /// every frame, so the texts are made before.
  final HudState Function(double tick)? at;
  final List<String?> caption;
  final String? nothing;
  final _Way _way;

  String? get _line {
    final String line = caption.nonNulls.join(' · ');
    return line.isEmpty ? null : line;
  }
}

enum _Way { none, sample, code }

/// The stage of a kind on the player's screen. [draw] says what is on it and is
/// asked again with every tick of the game while something moves.
class HudStage extends StatefulWidget {
  const HudStage({
    required this.part,
    required this.label,
    required this.draw,
    this.on = const <Listenable>[],
    this.world,
    this.crosshair = true,
    this.switches = const <Widget>[],
    this.tools = const <WorkTool>[],
    this.onPress,
    this.onGrab,
    this.onDrag,
    this.onRelease,
    this.onLost,
    this.onScroll,
    this.over,
    this.onKey,
    super.key,
  });

  final PropertyContext part;

  /// Describes the picture.
  final String label;
  final HudDrawing Function(GameText text) draw;

  /// What the kind keeps beside the document, such as the lines in chat.
  final List<Listenable> on;

  /// The world of other kinds is one that stands still, for all of them.
  final WorldController? world;
  final bool crosshair;
  final List<Widget> switches;
  final List<WorkTool> tools;
  final void Function(HudPress press)? onPress, onDrag;
  final bool Function(HudPress press)? onGrab;
  final void Function()? onRelease, onLost;
  final void Function(HudPress press, double way)? onScroll;
  final List<Widget> Function(HudSheet sheet, double gui)? over;
  final KeyHandler? onKey;

  @override
  State<HudStage> createState() => _HudStageState();
}

class _HudStageState extends State<HudStage> {
  int? _tick;
  late GameText _text;
  late HudDrawing _drawn;

  EditorSession get _session => widget.part.session;
  Playback get _playback => _session.playback;

  @override
  void didUpdateWidget(HudStage oldWidget) => _tick = null;

  @override
  void dispose() => _playback.moves(this, false);

  /// What shows in this tick. The bar and the picture ask for it, so it is
  /// kept.
  HudDrawing _now() {
    final int ms = _playback.ms;
    if (_tick != ms ~/ 50) {
      _tick = ms ~/ 50;
      _text = GameText(widget.part, ms);
      _drawn = widget.draw(_text);
      _playback.moves(this, _text.settles);
    }
    return _drawn;
  }

  /// Something of the kind changed within the tick.
  HudDrawing _again() {
    _tick = null;
    return _now();
  }

  @override
  Widget build(BuildContext context) {
    final WorldController world = widget.world ?? HudWorld.meadow;
    final HudScale scale = HudScale.of(_session);
    return Watch<(String?, String?, bool, int)>(
      on: <Listenable>[_playback, scale, ...widget.on],
      pick: () {
        final HudDrawing drawn = widget.on.isEmpty ? _now() : _again();
        return (
          drawn._line,
          drawn.nothing,
          _text.moves || _playback.length != null,
          scale.asked,
        );
      },
      builder: (BuildContext context, (String?, String?, bool, int) seen) =>
          StageFrame(
            world: world,
            switches: widget.switches,
            tools: widget.tools,
            caption: seen.$1,
            plays: seen.$3,
            onKey: widget.onKey,
            viewItems: _scales(scale),
            state: switch (seen.$2) {
              null => const StageReady(),
              final String nothing => StageEmpty(
                nothing,
                actions: <Widget>[?_way(_drawn._way)],
              ),
            },
            picture: StyledBox(
              styles: const <BoxStyle>[_column],
              children: <Widget>[
                HudView(
                  label: widget.label,
                  world: world,
                  crosshair: widget.crosshair,
                  on: <Listenable>[_playback, ...widget.on],
                  now: () =>
                      _now().at?.call(_playback.tick) ?? const HudState(),
                  onPress: widget.onPress,
                  onGrab: widget.onGrab,
                  onDrag: widget.onDrag,
                  onRelease: widget.onRelease,
                  onLost: widget.onLost,
                  onScroll: widget.onScroll,
                  over: widget.over,
                ),
              ],
            ),
          ),
    );
  }

  static const BoxStyle _column = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    grow: 1,
    minWidth: Length.zero,
    minHeight: Length.zero,
  );

  static List<ArcaneMenuItem> _scales(HudScale scale) => <ArcaneMenuItem>[
    MenuItemLabel(label: huiText('GUI scale')),
    for (final int each in const <int>[0, 2, 3, 4])
      MenuItemRadio(
        label: each == 0 ? huiText('Auto') : '$each',
        group: 'gui-scale',
        value: '$each',
        selected: each == scale.asked,
        onChanged: (String next) => scale.asked = int.parse(next),
      ),
  ];

  Widget? _way(_Way way) => switch (way) {
    _Way.none => null,
    _Way.sample => WorkPopover(
      label: huiText('Sample'),
      width: 340,
      closeLabel: huiText('Close'),
      position: FloatingPosition.bottom,
      trigger: Button.outline(
        label: huiText('Open Sample'),
        size: ButtonSize.sm,
      ),
      builder: (VoidCallback _) => const SampleRows(),
    ),
    _Way.code => Button.outline(
      label: huiText('Open Code'),
      size: ButtonSize.sm,
      onPressed: () => _session.showView(EditorView.code),
    ),
  };
}
