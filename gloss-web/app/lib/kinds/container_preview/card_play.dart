import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';
import 'package:block_stage/block_stage.dart' hide StageFrame, TextRun;

import '../../l10n/hui_localizations.dart';
import '../../logic/cards/card_place.dart';
import '../../logic/preview_card_scene.dart';
import '../../logic/preview_expr_functions.dart' show previewReadable;
import '../../logic/preview_sim.dart' show SimSlotItem;
import '../../logic/preview_sim_controls.dart';
import '../../model/preview_doc.dart';
import '../../preview/sound_mark.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../session/open_workspace.dart';
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/parts/hotbar.dart';
import '../../stage/hud/parts/item.dart';
import '../../stage/hud/stage_event.dart';
import '../../stage/slots.dart' show StageCursor;
import '../../stage/stage_situation.dart';
import '../../stage/stage_state.dart' show ViewSwitch;
import '../../stage/world_controller.dart' show WorldHome;
import '../../stage/world_creature.dart';
import '../../stage/world_meadow.dart';
import '../../stage/world_shot.dart';
import '../../stage/world_stage.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart';
import 'card_grips.dart';
import 'card_run.dart';
import 'card_target.dart';
import 'container_things.dart';
import 'open_card.dart';
import 'workspace_cards.dart';

/// The container in the world, and before the eyes of a player the card over
/// it. A press opens it, and a press on a slot moves the stack in his hand.
class CardPlay extends StatefulWidget {
  const CardPlay(this.context, {super.key});

  final PropertyContext context;

  /// Whether the container does not open for the player.
  static const SampleSwitch locked = SampleSwitch(
    'locked',
    Words('May not open'),
  );

  @override
  State<CardPlay> createState() => _CardPlayState();
}

class _CardPlayState extends State<CardPlay> {
  static const String _key = 'card', _player = 'player';

  /// Blocks between the eyes and the container.
  static const double _away = 3;
  static const double _eyes = 1.62;

  PropertyContext get _part => widget.context;
  EditorStore get _store => _part.workspace.store;

  late final OpenCard _open = OpenCard(_part.session, _store);
  late final CardRun _run = CardRun(_store.previewSim, key: _key);

  /// What the card of a locked container reads, which is told nothing.
  final PreviewSimController _untold = PreviewSimController();

  bool _range = false;
  int _changes = 0;
  ({String sound, double tick})? _heard;

  @override
  void initState() => _open.addListener(_changed);

  @override
  void dispose() {
    _open
      ..removeListener(_changed)
      ..dispose();
    _untold.dispose();
  }

  void _changed() {
    _changes++;
    // While it moves the world asks by itself.
    if (_open.moves && _part.session.playback.playing) return;
    setState(() {});
  }

  bool get _mayOpen =>
      _store.previewDoc?.match.special != 'locked' &&
      !_part.session.sample.extra<bool>(
        WorkspaceDocKind.containerPreview,
        CardPlay.locked,
      );

  /// Null for a document that is for no block.
  ContainerPlace? _placeOf(HuiPreviewDoc doc) {
    final String name = doc.match.special == 'locked'
        ? 'CHEST'
        : _open.sim.blockType;
    return name.isEmpty
        ? null
        : ContainerPlace(name, MeadowPlace.spawn, isEntity: _open.sim.isEntity);
  }

  // --- the camera ---------------------------------------------------------------

  /// A cube around the middle of the container that a view of 40 degrees sees
  /// from as far away as the player stands.
  static const double _held = .65;

  WorldHome _home(StageSituation now) {
    final HuiPreviewDoc? doc = _store.previewDoc;
    final ContainerPlace? place = doc == null ? null : _placeOf(doc);
    if (place == null) return WorldHome.empty;
    final Vector3 at = place.middle;
    if (_range && !now.asPlayer) {
      final double far = doc!.viewDistance + 1;
      return WorldHome(
        Bounds3(at - Vector3(far, .5, far), at + Vector3(far, 1.5, far)),
        side: 35,
        down: 24,
      );
    }
    final Vector3 half = _around(doc!, place);
    return WorldHome(
      Bounds3(at - half, at + half),
      side: 0,
      down: math.atan2(_eyes - at.y, _away) / math.pi * 180,
      away: _away,
    );
  }

  /// Half the width and height of a box around the container whose front hides
  /// the card. It only grows, so that a card with moving parts leaves the
  /// camera where it is.
  Vector3 _around(HuiPreviewDoc doc, ContainerPlace place) {
    if (_store.previewRevision != _sizedFor) {
      _sizedFor = _store.previewRevision;
      _size = (0, 0);
    }
    final (double x, double y) = _run.halves;
    _size = (math.max(_size.$1, x), math.max(_size.$2, y));
    final CardPlace card = CardTrail().follow(
      _eyesOf(place),
      place.middle,
      documentScale: doc.scale,
      ticks: 0,
      plays: false,
    );
    final double wider =
        card.pixel * (_stands - _held) / (_stands - card.away.length);
    return Vector3(
      math.max(_held, _size.$1 * wider),
      math.max(_held, _size.$2 * wider),
      _held,
    );
  }

  int _sizedFor = -1;
  (double, double) _size = (0, 0);

  /// The eyes of the player who stands in the picture.
  Eye _eyesOf(ContainerPlace place) =>
      Eye.towards(place.feet + const Vector3(0, _eyes, _away), place.middle);

  /// How far his eyes are from the middle of the container.
  static const double _stands = 3.2;

  /// Whose card it is. An orbit camera that is farther away shows the card of
  /// the player who would stand on its look, so that both keep their sizes.
  Eye _seenBy(StageSituation now, ContainerPlace place) {
    if (now.asPlayer) return now.eye;
    if (_range) return _eyesOf(place);
    final Vector3 to = now.eye.place - place.middle;
    return to.length <= _stands
        ? now.eye
        : Eye.towards(place.middle + to.normalized * _stands, place.middle);
  }

  // --- the picture --------------------------------------------------------------

  WorldShot _draw(StageSituation now) {
    final HuiPreviewDoc? own = _store.previewDoc;
    if (own == null) return WorldShot.unreadable();
    final ContainerPlace? place = _placeOf(own);
    if (place == null) {
      return WorldShot(nothing: huiText('Match names no block or entity'));
    }
    final OpenWorkspace open = _part.workspace;
    final WorkspaceCards cards = WorkspaceCards.of(open.workspace);
    final bool mayOpen = _mayOpen;
    final String? wins = _store.previewSim.categoryOverride != null
        ? _store.menuId
        : cards.chosen(place, mayOpen: mayOpen);
    final bool isOwn = wins == null || wins == _store.menuId;
    if (!isOwn && mayOpen) return _beaten(open, wins);
    final HuiPreviewDoc doc = isOwn ? own : cards.byId[wins]!;
    if (!mayOpen) {
      _untold.sync(doc, _changes, _store.catalogs.previewLang);
      _untold.sim.names = _store.workspaceNames;
    }
    final Eye eyes = _seenBy(now, place);
    final bool ring = _range && !now.asPlayer;
    final CardShot shot = _run.draw(
      now,
      doc,
      place: place,
      emoji: _store.workspaceEmoji,
      mayOpen: mayOpen,
      eyes: eyes,
      shows: mayOpen ? null : _untold.sim,
      of: (_store.previewRevision, _changes),
    );
    final bool points =
        now.aim != null && !now.asPlayer && _run.meets(now.aim!);
    final CardGrips grips = CardGrips(
      _part,
      own,
      shot,
      place,
      aim: isOwn && !now.asPlayer ? now.aim : null,
      range: ring,
    );
    return WorldShot(
      things: <StageThing>[
        ...shot.things,
        if (ring)
          creatureFigure(
            _player,
            'player',
            now,
            feet: place.feet + const Vector3(0, 0, _away),
            yaw: 180,
            headPitch: eyes.pitch,
            pressable: false,
          ),
        ...grips.things,
        if (_heard case final heard?)
          ...soundMark(
            'sound',
            heard.sound,
            place.middle + Vector3(place.width * .5, place.height * .5, 0),
            age: now.tick - heard.tick,
            eye: now.eye,
          ),
      ],
      words: <String, String>{
        '$_key/container': previewReadable(place.name),
        for (final (int at, CardItem item) in shot.scene.items.indexed)
          if (item is CardSlot && shot.card != null)
            '$_key/$at': _wordsOf(item),
      },
      presses: <String, void Function(WorldPress press)>{
        '$_key/container': (WorldPress _) => _tell(_run.use(), now),
        for (final (int at, CardItem item) in shot.scene.items.indexed)
          if (item is CardSlot && shot.card != null)
            '$_key/$at': (WorldPress press) =>
                _tell(_run.pressSlot(item, second: press.second), now),
      },
      onPress: (Ray3 ray, WorldPress press) =>
          _tell(_run.press(ray, second: press.second), now),
      cursor: points ? StageCursor.pointer : null,
      grips: grips.grips,
      caption: WorldShot.line(<String?>[
        if (!isOwn) wins,
        if (shot.card == null)
          _outOfReach(eyes, doc, place)
        else if (shot.scene.items.isEmpty)
          huiText('Nothing is drawn for {name}', <String, Object?>{
            'name': cardTargetName(_store),
          }),
      ]),
      moves: shot.moves || _open.moves || _sounds(now.tick),
    );
  }

  /// Another document takes this container.
  WorldShot _beaten(OpenWorkspace open, String wins) => WorldShot(
    nothing: huiText('{name} wins for this container', <String, Object?>{
      'name': wins,
    }),
    remedy: (
      label: huiText('Open {name}', <String, Object?>{'name': wins}),
      run: () {
        for (final WorkspaceDoc doc in open.workspace.docs) {
          if (doc.kind == WorkspaceDocKind.containerPreview &&
              doc.runtimeId == wins) {
            open.workspace.switchTo(doc.id);
          }
        }
      },
    ),
  );

  static String? _outOfReach(
    Eye eyes,
    HuiPreviewDoc doc,
    ContainerPlace place,
  ) {
    final double far = (eyes.place - place.middle).length;
    return far > doc.viewDistance
        ? huiText('Hidden beyond {blocks} blocks', <String, Object?>{
            'blocks': _plain(doc.viewDistance),
          })
        : null;
  }

  static String _plain(double value) =>
      value == value.roundToDouble() ? '${value.round()}' : '$value';

  static String _wordsOf(CardSlot slot) {
    final String place = huiText('Slot {slot}', <String, Object?>{
      'slot': slot.index + 1,
    });
    return switch (slot.item) {
      final SimSlotItem item when !item.isEmpty =>
        '$place, ${previewReadable(item.material)} ${item.count}',
      _ => place,
    };
  }

  // --- what a press does --------------------------------------------------------

  void _tell(List<StageEvent>? events, StageSituation now) {
    if (events == null) return;
    setState(() {
      _changes++;
      for (final StageEvent event in events) {
        if (event is SoundEvent) _heard = (sound: event.sound, tick: now.tick);
      }
    });
  }

  bool _sounds(double tick) => switch (_heard) {
    null => false,
    final ({String sound, double tick}) heard =>
      tick >= heard.tick && tick < heard.tick + soundMarkTicks,
  };

  HudState _screen(StageSituation now) {
    final SimSlotItem hand = _run.hand;
    return HudState(
      hotbar: HudHotbar.of(
        _part.session.sample,
        items: <HudItem?>[
          if (!hand.isEmpty)
            HudItem(
              hand.material,
              picture: now.catalogs.textureFor(hand.material),
              count: hand.count,
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => WorldStage(
    part: _part,
    label: huiText('Container preview in game'),
    everyFrame: true,
    followsEye: true,
    followsAim: true,
    home: _home,
    draw: _draw,
    screen: _screen,
    switches: <Widget>[CardTarget(_store)],
    view: <ViewSwitch>[
      ViewSwitch(
        huiText('View distance'),
        _range,
        (bool shown) => setState(() => _range = shown),
      ),
    ],
    tools: <WorkTool>[
      WorkTool(
        huiText('Step one second'),
        icon: ArcaneIcon.stepForward,
        onPressed: _store.previewSim.step,
        priority: 3,
      ),
    ],
  );
}
