import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart' hide TextRun;
import 'package:block_stage/block_stage.dart' hide StageFrame;

import '../../l10n/hui_localizations.dart';
import '../../logic/bubble_preview.dart';
import '../../model/gloss_bubble_style.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../stage/ground_walk.dart';
import '../../stage/hud/chat_room.dart';
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/hud_text.dart';
import '../../stage/hud/parts/chat.dart';
import '../../stage/hud/parts/hotbar.dart';
import '../../stage/playback.dart';
import '../../stage/sample.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_controller.dart';
import '../../stage/world_creature.dart';
import '../../stage/world_handles.dart';
import '../../stage/world_meadow.dart';
import '../../stage/world_shot.dart';
import '../../stage/world_stage.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';
import 'bubble_handles.dart';
import 'bubble_things.dart';

/// A player says three things one after the other. A press lets him say the
/// next one, Enter in the chat what was typed there, and a press on the ground
/// sends him to that place.
class BubbleStyleStage extends StatefulWidget {
  const BubbleStyleStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<BubbleStyleStage> createState() => _BubbleStyleStageState();
}

class _BubbleStyleStageState extends State<BubbleStyleStage> {
  static const int _first = 3;
  static const String _speaker = 'player', _ground = '';

  List<BubbleMessage> _said = glossBubbleTalk(_first);

  /// How many sentences there were before, and how many runs.
  int _next = _first, _runs = 0;

  GroundWalk _walk = const GroundWalk(MeadowPlace.spawn);
  late final ChatRoom<String> _chat = ChatRoom<String>(
    _playback,
    opening: const <String>[],
    onSend: _say,
  );

  GlossBubblePreviewTimeline? _talk;
  Object? _talkOf;

  PropertyContext get _part => widget.context;
  Playback get _playback => _part.session.playback;
  EditorStore get _store => _part.workspace.store;

  /// The bubbles of everything said, worked out anew after an edit.
  GlossBubblePreviewTimeline _talkFor(GlossBubbleStyleDoc style) {
    final Object wanted = (style, _said);
    if (_talk case final GlossBubblePreviewTimeline talk
        when _talkOf == wanted) {
      return talk;
    }
    _talkOf = wanted;
    return _talk = GlossBubblePreviewTimeline(style, said: _said);
  }

  void _press(WorldPress _) => _say(
    glossBubblePreviewMessages[_next++ % glossBubblePreviewMessages.length],
  );

  bool get _goesOn {
    final double? length = _playback.length;
    return _playback.playing && length != null && _playback.tick < length;
  }

  void _go(WorldPress press) {
    if (!_goesOn) _press(press);
    setState(() => _walk = _walk.sent(_playback.tick, press.at));
  }

  /// Joins the talk while it goes on, or starts another one.
  void _say(String text) {
    final bool goesOn = _goesOn;
    setState(() {
      if (goesOn) {
        _said = <BubbleMessage>[
          ..._said,
          (at: (_playback.tick * 50).floor(), text: text),
        ];
      } else {
        _runs++;
        _walk = GroundWalk(_walk.at(_playback.tick).feet);
        _said = <BubbleMessage>[(at: 0, text: text)];
      }
    });
    if (!goesOn) _playback.again();
  }

  StageRun? _run() {
    final GlossBubbleStyleDoc? style = _store.bubbleStyleDoc;
    if (style == null) return null;
    final int alive = style.effectiveMaxAliveMs;
    return StageRun(
      (math.max(1, _talkFor(style).endMs) / 50).ceilToDouble(),
      // When the last one has come and the others are still there.
      best: (_said.last.at + math.min(800, alive ~/ 3)) / 50,
      of: (_part.workspace.workspace.activeId, _runs),
      marks: <PlayMark>[
        for (final BubbleMessage message in _said)
          PlayMark(message.at / 50, message.text, PlayTone.speech),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => WorldStage(
    part: _part,
    label: huiText('Chat bubbles in game'),
    everyFrame: true,
    followsEye: true,
    hasPlayer: true,
    home: _home,
    run: _run(),
    draw: _draw,
    screen: _screen,
    on: <Listenable>[_chat],
    over: _chat.field,
    onKey: _chat.key,
  );

  @override
  void dispose() => _chat.dispose();

  Sample get _sample => _part.session.sample;

  /// The eyes of the player, which are lower when he sneaks.
  Vector3 _eyesAt(double tick) =>
      _walk.at(tick).feet + Vector3(0, _sample.sneaks ? 1.27 : 1.62, 0);

  /// The chat has everything that was said until now. Beside the view of the
  /// player only its field stays, since the lines would cover him.
  HudState _screen(StageSituation now) => HudState(
    hotbar: now.asPlayer ? HudHotbar.of(_sample) : null,
    chat: HudChat(<HudChatLine>[
      for (final BubbleMessage message in _said)
        if (now.asPlayer && message.at / 50 <= now.tick)
          HudChatLine(
            _isNamed.hasMatch(message.text)
                ? HudLine.of(now.text.line(message.text))
                : HudLine.plain('<${_sample.name}> ')
                      .followedBy(now.text.typed(message.text)),
            age: now.tick - message.at / 50,
          ),
    ], typed: _chat.typed),
  );

  /// The sentences of the stage say who speaks.
  static final RegExp _isNamed = RegExp(r'^§.\w+: ');

  /// The field of the chat covers this much of the lower edge.
  static const double _field = 36;

  WorldHome _home(StageSituation now) {
    final GlossBubbleStyleDoc? style = _store.bubbleStyleDoc;
    if (style == null) return WorldHome.empty;
    final ({double width, double height}) room = now.memory.keep('room', (
      style,
      _said,
      now.models,
    ), () => _Room(bubbleRoom(style, now, _talkFor(style)))).size;
    final double half = math.max(.6, room.width / 2);
    return WorldHome(
      Bounds3(
        MeadowPlace.spawn + Vector3(-half, 1.2, -.3),
        MeadowPlace.spawn + Vector3(half, 1.62 + math.max(.8, room.height), .3),
      ),
      below: _field,
    );
  }

  WorldShot _draw(StageSituation now) {
    final GlossBubbleStyleDoc? style = _store.bubbleStyleDoc;
    if (style == null) return WorldShot.unreadable();
    final bool shows = now.text.shows(style.extras['show']);
    final bool isOwn = style.hideOwn && now.fromBehind;
    final GroundStep step = _walk.at(now.tick);
    final GlossBubblePreviewTimeline talk = _talkFor(style);
    final List<StageThing> bubbles = shows && !isOwn
        ? bubbleThings(
            style,
            now,
            talk,
            tick: now.tick,
            eyes: _eyesAt,
            pressable: !now.asPlayer,
          )
        : const <StageThing>[];
    final WorldHandles handles = bubbleHandles(
      style,
      now,
      talk,
      eyes: _eyesAt(now.tick),
    );
    return WorldShot(
      things: <StageThing>[
        creatureFigure(
          _speaker,
          'player',
          now,
          feet: step.feet,
          yaw: step.yaw,
          walk: step.walk,
          sneaks: _sample.sneaks,
        ),
        if (!now.fromBehind)
          WorldText.nameTag(
            'name',
            place: step.feet + Vector3(0, (_sample.sneaks ? 1.5 : 1.8) + .5, 0),
            rows: <List<TextRun>>[
              <TextRun>[TextRun(_sample.name)],
            ],
            sneaks: _sample.sneaks,
            pressable: false,
          ),
        ...bubbles,
        if (bubbles.isNotEmpty) ...handles.things,
      ],
      grips: bubbles.isEmpty ? const <String, WorldGrip>{} : handles.grips,
      words: <String, String>{_speaker: _sample.name},
      presses: <String, void Function(WorldPress press)>{
        _speaker: _press,
        if (!now.asPlayer) _ground: _go,
        if (!now.asPlayer)
          for (final StageThing bubble in bubbles)
            if (bubble is WorldText)
              bubble.key: (WorldPress _) =>
                  now.openRow(const JsonPath('format')),
      },
      caption: isOwn ? huiText('Not seen by the sender') : null,
      nothing: shows ? null : WorldShot.hidden,
      moves: true,
    );
  }
}

final class _Room {
  const _Room(this.size);
  final ({double width, double height}) size;
}
