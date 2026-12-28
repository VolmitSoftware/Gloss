import 'package:arcane_ui/arcane_ui.dart';
import 'package:block_stage/block_stage.dart'
    show Bounds3, Ray3, StageThing, Vector3;

import '../../l10n/hui_localizations.dart';
import '../../logic/number_value.dart';
import '../../model/gloss_hologram.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/parts/hotbar.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_controller.dart';
import '../../stage/world_handles.dart';
import '../../stage/world_shot.dart';
import '../../stage/world_stage.dart';
import '../../state/editor_store.dart' show StoreOpenDocument;
import '../scoreboard/game_text.dart';
import 'hologram_boxes.dart';
import 'hologram_ground.dart';
import 'hologram_handles.dart';
import 'hologram_run.dart';
import 'hologram_things.dart';

/// A hologram in the world. From the eyes of the player a click runs its
/// actions, and before him stands what they do.
class HologramStage extends StatefulWidget {
  const HologramStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<HologramStage> createState() => _HologramStageState();
}

class _HologramStageState extends State<HologramStage> {
  PropertyContext get _part => widget.context;

  late HologramRun _run;
  HologramGround? _ground;
  String? _runs;

  @override
  void initState() => _start();

  @override
  void didUpdateWidget(HologramStage oldWidget) {
    if (_part.workspace.workspace.activeId == _runs) return;
    _stop();
    _start();
  }

  @override
  void dispose() => _stop();

  void _start() {
    _runs = _part.workspace.workspace.activeId;
    _ground = null;
    _run = HologramRun(_part)..addListener(_changed);
  }

  void _stop() => _run
    ..removeListener(_changed)
    ..dispose();

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) => WorldStage(
    part: _part,
    label: huiText('Hologram in game'),
    followsEye: true,
    person: true,
    hasBoxes: _doc != null && HologramBoxes(_doc!).actions.isNotEmpty,
    home: _home,
    screen: _screen,
    onScreen: _run.onScreen,
    onKey: _run.key,
    over: _run.over,
    draw: _draw,
  );

  GlossHologramDoc? get _doc => _part.workspace.store.hologramDoc;

  HudState _screen(StageSituation now) => now.asPlayer
      ? _run.on(HudState(hotbar: HudHotbar.of(now.viewer)), now.text)
      : const HudState();

  HologramGround _groundOf(GlossHologramDoc doc) =>
      _ground = HologramGround.of(doc.anchor.position, _ground);

  HologramPicture _pictureOf(GlossHologramDoc doc, StageSituation now) =>
      HologramPicture.of(
        doc,
        now,
        look: DrawnLook.openIn(_part),
        page: DrawnLook.openIn(_part, 'pages'),
        turned: _run.page,
        anchor: _groundOf(doc).placeOf(doc.anchor.position),
      );

  WorldHome _home(StageSituation now) {
    final GlossHologramDoc? doc = _doc;
    if (doc == null) return WorldHome.empty;
    final HologramPicture picture = _pictureOf(doc, now);
    // Letters are read first, so they are seen from nearly before them.
    return WorldHome(picture.bounds, side: picture.hasObjects ? 20 : 8);
  }

  WorldShot _draw(StageSituation now) {
    final GlossHologramDoc? doc = _doc;
    if (doc == null) return WorldShot.unreadable();
    final HologramPicture picture = _pictureOf(doc, now);
    final String? caption = _captionOf(doc, picture);
    final bool moves = now.text.moves || _run.moves;
    if (picture.shown.isHidden) {
      return WorldShot(
        caption: caption,
        nothing: WorldShot.hidden,
        moves: moves,
      );
    }
    if (picture.lines.isEmpty &&
        _hasLines(doc, DrawnLook.openIn(_part, 'pages'))) {
      return WorldShot(
        caption: caption,
        nothing: huiText('No lines are visible for this sample.'),
        moves: moves,
      );
    }
    final WorldHandles handles = hologramHandles(
      picture,
      _groundOf(doc),
      look: picture.shown.look,
      boxes: now.boxes,
    );
    final List<(String, Bounds3)> clicks = _clicksOf(doc, picture);
    return WorldShot(
      things: <StageThing>[
        ...picture.things,
        for (final (String key, Bounds3 box) in clicks)
          HologramBoxes.figure(key, box),
        ...handles.things,
      ],
      grips: handles.grips,
      words: <String, String>{
        picture.key: picture.words,
        for (final (int row, (String key, _)) in clicks.indexed)
          key: clicks.length == 1
              ? huiText('Hitbox')
              : '${huiText('Hitbox')} ${row + 1}',
      },
      presses: <String, void Function(WorldPress press)>{
        for (final (String key, _) in clicks)
          key: (WorldPress press) => _click(doc, picture, press),
        for (final StageThing thing in picture.things)
          if (thing.key == picture.key ||
              thing.key.startsWith('${picture.key}/line-'))
            if (!now.asPlayer)
              thing.key: (WorldPress press) {
                final JsonPath? line = picture.placeAt(thing.key, press.at);
                if (line != null) now.openRow(line);
              }
            // Letters that show through walls are met before the box is.
            else if (clicks.isNotEmpty)
              thing.key: (WorldPress press) {
                final Vector3 eye = now.eye.place;
                final Ray3 ray = Ray3(eye, (press.at - eye).normalized);
                if (clicks.any(
                  ((String, Bounds3) it) => ray.meets(it.$2) != null,
                )) {
                  _click(doc, picture, press);
                }
              },
      },
      caption: WorldShot.line(<String?>[
        caption,
        huiText('Height {blocks}', <String, Object?>{
          'blocks': formatNumber(WorldHandles.stepped(picture.anchor.y, .01)),
        }),
        // A hologram that does not turn is not there from behind.
        if (!picture.isFaced) huiText('It cannot be seen from behind.'),
        picture.particleNoteLine,
        now.gone(doc.viewDistance.toDouble()),
      ]),
      moves: moves,
    );
  }

  /// The boxes that take clicks, while the player is near enough
  /// (`InteractionHitboxService.INTERACTION_RANGE`).
  static List<(String, Bounds3)> _clicksOf(
    GlossHologramDoc doc,
    HologramPicture picture,
  ) {
    final HologramBoxes boxes = HologramBoxes(doc);
    if (!picture.now.asPlayer ||
        boxes.actions.isEmpty ||
        picture.now.distance > 8) {
      return const <(String, Bounds3)>[];
    }
    return <(String, Bounds3)>[
      for (final (int row, Bounds3 box) in boxes.around(picture.anchor).indexed)
        (HologramBoxes.keyOf(picture.key, row), box),
    ];
  }

  void _click(GlossHologramDoc doc, HologramPicture picture, WorldPress press) {
    _run.press(
      HologramBoxes(doc).actions,
      trigger:
          '${press.shift || _part.session.sample.sneaks ? 'shift_' : ''}'
          '${press.second ? 'right' : 'left'}_click',
      pages: picture.shown.pages,
      shown: picture.shown.page,
    );
  }

  String? _captionOf(GlossHologramDoc doc, HologramPicture picture) {
    final String? openPage = DrawnLook.openIn(_part, 'pages');
    if (openPage != null || _run.page != null) {
      return DrawnLook(
        picture.shown.page ?? openPage ?? '',
        open: true,
      ).caption(any: true);
    }
    return DrawnLook(
      picture.shown.look ?? '',
      open: DrawnLook.openIn(_part) != null,
    ).caption(any: doc.variants.isNotEmpty);
  }

  static bool _hasLines(GlossHologramDoc doc, String? page) =>
      page != null || doc.lines.isNotEmpty || doc.extras['pages'] is List;
}
