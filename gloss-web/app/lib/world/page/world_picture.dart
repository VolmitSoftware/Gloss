import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../commands/key_table.dart';
import '../../frame/document_header.dart' show DocumentHeader;
import '../../frame/places.dart';
import '../../l10n/hui_localizations.dart';
import '../../logic/number_value.dart' show formatNumber;
import '../../session/editor_scope.dart';
import '../../session/editor_session.dart';
import '../../stage/hud/hud_view.dart';
import '../../stage/playback.dart' show playSpeeds;
import '../../stage/stage_frame.dart';
import '../../stage/stage_state.dart';
import '../../stage/world_stage_view.dart' show WorldStageView;
import '../../state/notifier.dart';
import '../world_play.dart';
import 'world_page.dart' show WorldPage;

/// The meadow with its bar: how it is looked at, how fast it goes, and once
/// more from the start.
class WorldPicturePane extends StatefulWidget {
  const WorldPicturePane(
    this.play, {
    required this.said,
    this.tools,
    this.over,
    this.leads = false,
    super.key,
  });

  final WorldPlay play;

  /// What the bar names: the document that was pressed, or what ran last.
  final String? Function() said;

  /// More tools, before those for the time.
  final List<WorkTool> Function()? tools;

  /// What lies over the picture.
  final Widget? Function()? over;

  /// Whether the keys go to the world as soon as the player comes in.
  final bool leads;

  @override
  State<WorldPicturePane> createState() => _WorldPicturePaneState();
}

class _WorldPicturePaneState extends State<WorldPicturePane> {
  EditorSession? _session;
  final StageNote _note = StageNote(room: 140);
  bool _taken = false;
  int _joins = 0;
  double _speed = 1;

  WorldPlay get _play => widget.play;

  @override
  void initState() => _play.addListener(_changed);

  @override
  void didUpdateWidget(WorldPicturePane oldWidget) {
    if (identical(oldWidget.play, _play)) return;
    oldWidget.play.removeListener(_changed);
    _play.addListener(_changed);
  }

  @override
  void dispose() {
    _play.removeListener(_changed);
    _session
      ?..ui.removeListener(_tell)
      ..playback.removeListener(_sped);
    _note.dispose();
  }

  void _changed() {
    if (!mounted) return;
    final bool takes = _play.hud.takesPointer;
    if (_taken && !takes) _giveBack();
    _taken = takes;
    if (_play.run.joins != _joins) {
      _joins = _play.run.joins;
      if (widget.leads) _lead();
    }
    _tell();
    setState(() {});
  }

  /// Takes the keys from the row that opened the page, or from the page that
  /// somebody has just come to, and from nobody else.
  void _lead() {
    final PageWindow window = PageWindow.of(context);
    if (!window.hovers) return;
    window.afterBuild(() {
      if (!mounted || !_isIdle(window)) return;
      window.focus(WorldStageView.keys, scrolls: false);
    });
  }

  /// Whether nobody uses what has the focus. The middle has it itself after a
  /// way from another page.
  static bool _isIdle(PageWindow window) {
    bool only(String place, List<String> parts) =>
        window.holdsFocus(place) && !parts.any(window.holdsFocus);
    return !window.hasFocus ||
        only(Places.side, const <String>[Places.librarySearch]) ||
        only(Places.middle, const <String>[
          Places.stage,
          WorldPage.tabsId,
          DocumentHeader.dockButton,
        ]);
  }

  /// The keys go to the world again after a field or a window over it closed.
  void _giveBack() {
    final PageWindow window = PageWindow.of(context);
    if (!window.hovers) return;
    window.afterBuild(() {
      if (mounted && (!window.hasFocus || window.holdsFocus(Places.stage))) {
        window.focus(WorldStageView.keys, scrolls: false);
      }
    });
  }

  void _sped() {
    final double speed = _session!.playback.speed;
    if (!mounted || speed == _speed) return;
    setState(() => _speed = speed);
  }

  /// What an action does that cannot be drawn, or else what the page names.
  void _tell() {
    if (!mounted) return;
    _note.say(_play.run.effects.saidAt(_play.run.now) ?? widget.said());
  }

  void _look(bool asPlayer) {
    setState(() => _play.asPlayer = asPlayer);
  }

  @override
  Widget build(BuildContext context) {
    final PageWindow window = PageWindow.of(context);
    if (_session == null) {
      final EditorSession session = _session = EditorScope.of(context);
      session.ui.addListener(_tell);
      session.playback.addListener(_sped);
      _speed = session.playback.speed;
      _play.hand.frames = window.everyFrame;
      window.afterBuild(_tell);
    }
    _play.hud.isTouched = !window.hovers;
    final bool takes = _play.hud.takesPointer;
    return StageFrame(
      world: _play.world,
      camera: _play.asPlayer ? null : _play.camera,
      plays: true,
      note: _note,
      onKey: _play.hand.beside,
      switches: <Widget>[
        WorkChoice<bool>(
          label: huiText('Camera'),
          value: _play.asPlayer,
          options: <WorkOption<bool>>[
            WorkOption<bool>(true, huiText('Player')),
            WorkOption<bool>(false, huiText('Orbit')),
          ],
          onChanged: _look,
        ),
      ],
      tools: <WorkTool>[
        ...?widget.tools?.call(),
        WorkTool(
          huiText('Again'),
          icon: ArcaneIcon.refreshCw,
          shortcut: KeyTable.of('again').key,
          onPressed: _play.run.join,
          priority: 2,
        ),
        WorkTool(
          huiText('Speed, {rate}', <String, Object?>{
            'rate': '${formatNumber(_speed)}x',
          }),
          icon: ArcaneIcon.gauge,
          priority: 1,
          menu: <ArcaneMenuItem>[
            for (final double each in playSpeeds)
              MenuItemRadio(
                label: '${formatNumber(each)}x',
                group: 'speed',
                value: '$each',
                selected: each == _speed,
                onChanged: (String next) =>
                    _session!.playback.speed = double.parse(next),
              ),
          ],
        ),
      ],
      view: <ViewSwitch>[
        ViewSwitch(
          huiText('Press boxes'),
          _play.showsBoxes,
          (bool shown) => _play.showsBoxes = shown,
        ),
        ViewSwitch(
          huiText('Block grid'),
          _play.showsGrid,
          (bool shown) => _play.showsGrid = shown,
        ),
      ],
      picture: StyledBox(
        styles: const <BoxStyle>[_whole],
        children: <Widget>[
          HudView(
            label: huiText('World'),
            world: _play.world,
            on: <Listenable>[_play.screen],
            now: () => _play.hud.now,
            onPress: takes ? _play.hand.onScreen : null,
            onDrag: takes ? _play.hand.onScreenDrag : null,
            onRelease: takes ? _nothing : null,
            onScroll: takes ? _play.hand.onScreenScroll : null,
            crosshair: _play.asPlayer,
            input: _play.hand.input,
            over: _play.hud.over,
          ),
          ?widget.over?.call(),
        ],
      ),
    );
  }

  static const BoxStyle _whole = BoxStyle(
    position: BoxPosition.relative,
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    grow: 1,
    minHeight: Length.zero,
  );

  static void _nothing() {}
}
