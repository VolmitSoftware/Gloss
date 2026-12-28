import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../kinds/bubble_style/bubble_things.dart';
import '../kinds/container_preview/card_run.dart';
import '../kinds/damage_indicators/damage_things.dart';
import '../kinds/entity_overlays/overlay_things.dart';
import '../kinds/hologram/hologram_boxes.dart';
import '../kinds/hologram/hologram_things.dart';
import '../kinds/marker/marker_things.dart';
import '../kinds/nameplate/nameplate_stage.dart';
import '../kinds/nameplate/person_stage.dart';
import '../kinds/nametag/nametag_stage.dart';
import '../kinds/real_drops/drop_things.dart';
import '../l10n/hui_localizations.dart';
import '../logic/entity_overlay_preview.dart';
import '../logic/preview_expr_functions.dart' show previewReadable;
import '../logic/tablist_skins.dart' show playerSkinOf;
import '../mc/assets/mc_display_pose.dart';
import '../model/model.dart';
import '../preview/sound_mark.dart';
import '../stage/stage_situation.dart';
import '../stage/world_controller.dart';
import '../stage/world_creature.dart';
import '../stage/world_icon.dart' show iconMoves, placedParts;
import '../stage/world_life.dart';
import '../stage/world_text.dart';
import '../state/document_reading.dart';
import 'world_cast.dart';
import 'world_containers.dart';
import 'world_items.dart';
import 'world_places.dart';
import 'world_run.dart';
import 'world_target.dart';
import 'world_wall.dart';

part 'world_movers.dart';

/// Everything that stands in the meadow as things of its picture.
///
/// What a document shows is made again only when something of it is another
/// one: with every tick while its texts move, with the eye when it turns to
/// it. Creatures, items and numbers are made for every picture.
final class WorldThings {
  WorldThings(this._run, this._world);

  final WorldRun _run;
  final WorldController _world;
  final Map<String, _Kept> _kept = <String, _Kept>{};

  /// What a press on the thing with this key meets.
  final Map<String, WorldTarget> targets = <String, WorldTarget>{};

  /// What each thing says, by the key of one of its parts.
  final Map<String, String> words = <String, String>{};

  /// The holograms and the markers as they were drawn last, by the id of their
  /// documents.
  final Map<String, HologramPicture> holograms = <String, HologramPicture>{};
  final Map<String, MarkerPicture> markers = <String, MarkerPicture>{};

  /// The boxes that take the presses of a hologram are drawn.
  bool showsBoxes = false;

  /// How long the documents may take of one picture while everything moves.
  static const Duration _most = Duration(milliseconds: 2);

  List<StageThing> _things = const <StageThing>[];
  late Eye _eye;
  late Vector3 _eyes;
  late double _tick;
  late bool _plays;
  Ray3? _aim;

  /// The card that is read, by the id of its document.
  String? _read;

  /// All of it at this moment. [aim] is where the player points.
  List<StageThing> draw({required Ray3? aim}) {
    _things = <StageThing>[];
    targets.clear();
    words.clear();
    _aim = aim;
    _eye = _world.eye;
    _eyes = _run.eyes;
    _tick = _run.now;
    _plays = _run.clock.playing;
    _documents();
    _hanging();
    _containers();
    _blocks();
    _regions();
    _movers();
    if (_run.heard case (
      :final String sound,
      :final double tick,
      :final Vector3 at,
    )) {
      _things.addAll(
        soundMark('sound', sound, at, age: _tick - tick, eye: _eye),
      );
    }
    _things.addAll(_run.effects.particlesAt(_tick));
    return _things;
  }

  /// The creature that [ray] meets first. A number that flies before it does not
  /// keep the hit away.
  String? creatureAlong(Ray3 ray) {
    String? found;
    double least = double.infinity;
    for (final StageThing thing in _things) {
      if (thing is! Figure || targets[thing.key] is! CreatureTarget) continue;
      final Vector3 at = thing.place.translation;
      final Bounds3 box = thing.press!;
      final double? far = ray.meets(Bounds3(at + box.min, at + box.max));
      if (far == null || far >= least) continue;
      least = far;
      found = thing.key;
    }
    return found;
  }

  /// Whether a sound still shows.
  bool get moves => switch (_run.heard) {
    (sound: _, :final double tick, at: _) => _run.now < tick + soundMarkTicks,
    null => false,
  };

  StageSituation _now(
    DocumentReading reading,
    StageMemory memory,
    Vector3 place,
  ) => StageSituation(
    _run.contextOf(reading),
    ms: _run.clock.ms,
    tick: _tick,
    eye: _eye,
    models: _world.models,
    memory: memory,
    seed: _run.clock.seed,
    distance: (place - _eyes).length,
    plays: _plays,
    asPlayer: _world.asPlayer,
    aim: _aim,
    stands: _world.asPlayer ? null : _eyes,
    values: _run.behaviors.state,
  );

  // --- documents with a place ---------------------------------------------------

  void _documents() {
    final List<_Due> due = <_Due>[];
    final Set<String> there = <String>{};
    void ask(
      DocumentReading reading,
      _Shot Function(
        DocumentReading reading,
        StageSituation now,
        String key,
        Vector3 place,
      )
      make,
    ) {
      final Vector3? place = _run.sight[reading.id]?.place;
      if (place == null) return;
      there.add(reading.id);
      final _Kept kept = _kept[reading.id] ??= _Kept();
      final Object of = (
        reading,
        _run.viewer.revision,
        _run.documents.revision,
        _world.models,
        _run.pageOf(reading),
        place,
        DistanceTier.of((place - _eyes).length),
        showsBoxes,
        _world.asPlayer,
      );
      if (kept.of != of ||
          kept.shot.turns && kept.eye != _eye ||
          kept.shot.moves && kept.tick != _tick.floor()) {
        due.add(_Due(kept, reading, of, place, make));
      }
    }

    for (final DocumentReading it in _run.sight.holograms) {
      ask(it, _hologram);
    }
    for (final DocumentReading it in _run.sight.markers) {
      ask(it, _marker);
    }
    _kept.removeWhere(
      (String id, _Kept kept) => kept.shot.isPlaced && !there.contains(id),
    );
    // The one that waits longest comes first.
    due.sort((_Due a, _Due b) => a.kept.tick.compareTo(b.kept.tick));
    final Stopwatch spent = Stopwatch()..start();
    for (final _Due it in due) {
      if (_plays && it.kept.tick >= 0 && spent.elapsed > _most) break;
      final String key = '${it.reading.type.kind.name}-${it.reading.id}';
      it.kept
        ..shot = it.make(
          it.reading,
          _now(it.reading, it.kept.memory, it.place),
          key,
          it.place,
        )
        ..of = it.of
        ..eye = _eye
        ..tick = _tick.floor();
    }
    for (final String id in there) {
      final _Kept kept = _kept[id]!;
      if (_run.documents.byId(id) case final DocumentReading reading) {
        _add(reading, kept.shot.things, kept.shot.words);
      }
    }
  }

  /// Puts [things] of a document into the picture.
  void _add(DocumentReading reading, List<StageThing> things, String said) {
    if (things.isEmpty) return;
    _things.addAll(things);
    final DocumentTarget target = DocumentTarget(reading);
    for (final StageThing thing in things) {
      targets[thing.key] = target;
    }
    if (said.isNotEmpty) words[things.first.key] = said;
  }

  _Shot _hologram(
    DocumentReading reading,
    StageSituation now,
    String key,
    Vector3 place,
  ) {
    final GlossHologramDoc doc = reading.model! as GlossHologramDoc;
    final HologramPicture picture = HologramPicture.of(
      doc,
      now,
      key: key,
      turned: _run.pageOf(reading),
      anchor: place,
    );
    final HologramBoxes boxes = HologramBoxes(doc);
    holograms[reading.id] = picture;
    final List<StageThing> things = picture.things;
    final bool presses = things.isNotEmpty && boxes.actions.isNotEmpty;
    return _Shot(
      <StageThing>[
        ...things,
        if (presses)
          for (final (int row, Bounds3 box)
              in boxes.around(place).indexed) ...<StageThing>[
            HologramBoxes.figure(HologramBoxes.keyOf(key, row), box),
            if (showsBoxes)
              StageLines.box(
                '$key/box-lines-$row',
                box,
                colour: 0xFFFFFFFF,
                width: 1,
              ),
          ],
      ],
      words: picture.words,
      moves: now.text.moves,
      turns: picture.hasObjects || doc.particleLayers.isNotEmpty,
      isPlaced: true,
    );
  }

  _Shot _marker(
    DocumentReading reading,
    StageSituation now,
    String key,
    Vector3 place,
  ) {
    final GlossMarkerDoc doc = reading.model! as GlossMarkerDoc;
    final MarkerPicture picture = MarkerPicture(
      doc,
      now,
      key: key,
      anchor: place,
    );
    markers[reading.id] = picture;
    final List<StageThing> things = picture.things;
    return _Shot(
      things,
      words: doc.label.trim().isEmpty
          ? huiText('Marker')
          : now.text.read(doc.label).plain,
      moves:
          now.text.moves ||
          doc.trail.enabled ||
          (picture.icon == null ? false : iconMoves(picture.icon!)),
      turns: true,
      isPlaced: true,
    );
  }

  // --- menus, panels and cards --------------------------------------------------

  final Map<String, StageMemory> _memories = <String, StageMemory>{};

  void _hanging() {
    final Map<DocumentReading, List<StageThing>> hanging = _run.menus.draw(
      (DocumentReading reading) => _now(
        reading,
        _memories[reading.id] ??= StageMemory(),
        _run.sight[reading.id]?.place ?? _eyes,
      ),
      places: <DocumentReading, Vector3?>{
        for (final DocumentReading it in _run.sight.panels)
          it: _run.sight[it.id]?.place,
      },
      by: _run.by,
      pitch: _run.walk.eye.pitch,
      eyes: _eyes,
      aim: _aim,
    );
    for (final MapEntry<DocumentReading, List<StageThing>> it
        in hanging.entries) {
      _add(it.key, it.value, it.key.runtimeId);
    }
  }

  void _containers() {
    final (String, Eye)? read = _cardRead();
    _read = read?.$1;
    for (final WorldContainer it in _run.containers.standing.values) {
      final DocumentReading? reading = _run.documents.byId(it.id);
      if (reading?.model case final HuiPreviewDoc card) {
        final StageSituation now = _now(
          reading!,
          _memories[it.id] ??= StageMemory(),
          it.place.middle,
        );
        final CardShot shot = it.run.draw(
          now,
          card,
          place: it.place,
          emoji: _run.store.workspaceEmoji,
          looked: it.id == _read,
          eyes: it.id == _read ? read!.$2 : null,
          of: (
            _run.documents.revision,
            _run.viewer.revision,
            _run.clock.ms ~/ 50,
          ),
        );
        _add(reading, shot.things, previewReadable(it.place.name));
      }
    }
  }

  /// The container whose card the player reads, and the eye that he reads it
  /// with. The pointer looks for him: the card stays before the container while
  /// the pointer goes over it.
  (String, Eye)? _cardRead() {
    final Eye own = Eye(
      _eyes,
      yaw: _run.walk.eye.yaw,
      pitch: _run.walk.eye.pitch,
      fieldOfView: _eye.fieldOfView,
    );
    (String, Eye)? found;
    double least = double.infinity;
    for (final WorldContainer it in _run.containers.standing.values) {
      final Object? card = _run.documents.byId(it.id)?.model;
      if (card is! HuiPreviewDoc) continue;
      final double? straight = CardRun.reach(own, card, it.place);
      final Eye there = Eye.towards(_eyes, it.place.middle);
      final Eye? eye = _aim != null && _points(it)
          ? there
          : straight == null
          ? null
          : own;
      if (eye == null) continue;
      final double? far = CardRun.reach(eye, card, it.place);
      if (far == null || far >= least) continue;
      least = far;
      found = (it.id, eye);
    }
    return found;
  }

  bool _points(WorldContainer it) =>
      _aim!.meets(it.place.box) != null ||
      _read == it.id && it.run.meets(_aim!);

  // --- the wall and the regions ---------------------------------------------------

  final StageMemory _ground = StageMemory();

  void _blocks() {
    for (final MapEntry<BlockCell, String> it in _run.wall.blocks.entries) {
      final BlockCell cell = it.key;
      final List<FigurePart> parts = _world.models.block(it.value);
      if (parts.isEmpty) continue;
      final String key = 'block-${cell.x},${cell.y},${cell.z}';
      _things.add(
        _ground.keep(
          key,
          parts,
          () => Figure(
            key,
            place: Matrix4.translation(
              Vector3(cell.x + .5, cell.y + .5, cell.z + .5),
            ),
            parts: parts,
          ),
        ),
      );
      targets[key] = BlockTarget(cell);
    }
  }

  void _regions() {
    for (final WorldRegion it in _run.cast.regions) {
      final String key = 'region-${it.name}';
      const double half = WorldRegion.half;
      _things
        ..add(
          _ground.keep(key, it, () {
            final Vector3 a = it.middle + const Vector3(-half, .02, -half);
            final Vector3 c = it.middle + const Vector3(half, .02, half);
            final Vector3 b = Vector3(c.x, a.y, a.z);
            final Vector3 d = Vector3(a.x, a.y, c.z);
            return StageLines(
              key,
              ends: StageLines.endsOf(<Vector3>[a, b, b, c, c, d, d, a]),
              colour: 0xFFFFFFFF,
              width: 2,
            );
          }),
        )
        ..add(
          _ground.keep(
            '$key/name',
            it,
            () => WorldText(
              '$key/name',
              place: it.middle + const Vector3(0, .3, 0),
              rows: <List<TextRun>>[
                <TextRun>[TextRun(it.name)],
              ],
              billboard: Billboard.center,
              pressable: false,
            ),
          ),
        );
    }
  }
}

/// What a document put into the world the last time.
final class _Kept {
  final StageMemory memory = StageMemory();
  Object? of;
  Eye? eye;
  int tick = -1;
  _Shot shot = const _Shot(<StageThing>[], isPlaced: true);
}

final class _Shot {
  const _Shot(
    this.things, {
    this.words = '',
    this.moves = false,
    this.turns = false,
    this.isPlaced = false,
  });

  final List<StageThing> things;
  final String words;

  /// Whether they are others with the next tick, and with another eye.
  final bool moves, turns;

  /// Whether the document has a place of its own.
  final bool isPlaced;
}

final class _Due {
  const _Due(this.kept, this.reading, this.of, this.place, this.make);

  final _Kept kept;
  final DocumentReading reading;
  final Object of;
  final Vector3 place;
  final _Shot Function(
    DocumentReading reading,
    StageSituation now,
    String key,
    Vector3 place,
  )
  make;
}
