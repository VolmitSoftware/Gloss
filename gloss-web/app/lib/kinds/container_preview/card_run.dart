import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../logic/cards/card_place.dart';
import '../../logic/gloss_text.dart' show GlossEmojiResolver, GlossNoEmoji;
import '../../logic/preview_card_scene.dart';
import '../../logic/preview_sim.dart';
import '../../logic/preview_sim_controls.dart';
import '../../model/preview_doc.dart';
import '../../stage/hud/stage_event.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_icon.dart';
import 'card_things.dart';
import 'container_things.dart';

/// A container in a world and the card of [HuiPreviewDoc] that a player sees
/// when he looks at it. Knows no widget: a stage and a whole world use it the
/// same way.
///
/// ```dart
/// final CardRun run = CardRun(PreviewSimController()..sync(doc, 0, lang));
/// final CardShot shot = run.draw(now, doc, place: place);
/// final List<StageEvent>? events = run.press(ray, second: false);
/// ```
final class CardRun {
  CardRun(this.sim, {this.key = 'card'});

  /// What lies in the container. A press changes it.
  final PreviewSimController sim;
  final String key;

  final CardTrail _trail = CardTrail();
  PreviewCardScene _scene = PreviewCardScene.empty;
  Object? _builtFor;
  CardPlace? _shown;
  ContainerPlace? _place;
  bool _mayOpen = true, _wasSeen = false;
  double _tick = 0;

  /// The stack in the hand of the player, empty for none.
  SimSlotItem hand = const SimSlotItem(0, 'DIAMOND', 16);

  bool get isOpen => _isOpen;
  bool _isOpen = false;

  /// How far the lid was up when somebody last pressed, and when that was.
  ({double from, double tick}) _lidAt = (from: 0, tick: 0);
  final List<_Fall> _falls = <_Fall>[];

  /// Ticks that the lid takes to go up.
  static const double _lidTicks = 10;

  /// How far [eye] looks before it meets the container. Null when the card of
  /// [doc] is out of reach or beside the look.
  static double? reach(Eye eye, HuiPreviewDoc doc, ContainerPlace place) {
    if ((place.middle - eye.place).length > doc.viewDistance + _slack) {
      return null;
    }
    final double? far = Ray3(eye.place, eye.forward).meets(place.box);
    return far == null || far > doc.viewDistance ? null : far;
  }

  /// `ContainerPreview.VIEW_DISTANCE_SLACK`.
  static const double _slack = .9;

  /// What stands in the world at the moment. [looked] false hides the card
  /// although the look meets the container, when something else is before it.
  /// Hand in another [of] whenever the document or its sample changed. The card
  /// hangs before [eyes], which are the camera for null, and reads [shows]
  /// where that is not the container itself, as on a locked one.
  CardShot draw(
    StageSituation now,
    HuiPreviewDoc doc, {
    required ContainerPlace place,
    GlossEmojiResolver emoji = const GlossNoEmoji(),
    bool mayOpen = true,
    bool looked = true,
    Eye? eyes,
    PreviewSim? shows,
    Object? of,
  }) {
    final PreviewSim sample = sim.sim;
    if (now.tick < _tick) {
      _settle();
      _lidAt = (from: 0, tick: now.tick);
    }
    _tick = now.tick;
    _place = place;
    _mayOpen = mayOpen;
    _land(now.tick);
    final Eye eye = eyes ?? now.eye;
    final bool seen = looked && reach(eye, doc, place) != null;
    if (!seen || !_wasSeen) _trail.forget();
    _wasSeen = seen;
    final List<StageThing> things = <StageThing>[
      ...containerThings(
        '$key/container',
        place,
        sample,
        now,
        isOpen: isOpen,
        open: _lid(now.tick),
      ),
      for (final _Fall fall in _falls) ?fall.draw('$key/fall', place, now),
    ];
    if (!seen) {
      _shown = null;
      return CardShot(things, moves: _isBusy(now.tick));
    }
    _build(doc, shows ?? sample, emoji, now, of);
    final CardPlace card = _trail.follow(
      eye,
      place.middle,
      documentScale: doc.scale,
      ticks: now.tick,
      plays: now.plays,
    );
    _shown = card;
    return CardShot(
      <StageThing>[...things, ...cardThings(_scene, card, now, key: key)],
      scene: _scene,
      card: card,
      moves: _isBusy(now.tick) || _trail.glides(now.tick),
    );
  }

  /// Half the width and half the height in pixels of what is drawn, texts apart.
  (double, double) get halves {
    double x = 0, y = 0;
    for (final CardItem item in _scene.items) {
      final (int width, int height) = switch (item) {
        CardPanel(:final int width, :final int height) => (width, height),
        CardCell(:final int size) || CardSlot(:final int size) => (size, size),
        CardLabel() => (0, 0),
      };
      x = math.max(x, item.x.abs() + width / 2);
      y = math.max(y, item.y.abs() + height / 2);
    }
    return (x, y);
  }

  /// The server reads the content anew every few ticks. A clock that stands
  /// shows every change at once.
  void _build(
    HuiPreviewDoc doc,
    PreviewSim sample,
    GlossEmojiResolver emoji,
    StageSituation now,
    Object? of,
  ) {
    final int every = math.max(1, doc.contentRefreshTicks ?? 4);
    final Object made = now.plays
        ? (doc, of, now.tick ~/ every, _changes)
        : (doc, of, sample.time, _changes);
    if (made == _builtFor) return;
    _builtFor = made;
    _scene = buildCardScene(doc, sample, emoji: emoji);
  }

  int _changes = 0;

  // --- presses ----------------------------------------------------------------

  /// Presses along [ray]. The nearest slot of the card takes the stack in the
  /// hand or gives its own; the container opens and closes. Null when it meets
  /// neither.
  List<StageEvent>? press(Ray3 ray, {bool second = false}) {
    if (slotAt(ray) case final CardSlot slot) {
      return _swap(slot, half: second);
    }
    final ContainerPlace? place = _place;
    return place == null || ray.meets(place.box) == null ? null : use();
  }

  bool meets(Ray3 ray) =>
      slotAt(ray) != null || _place != null && ray.meets(_place!.box) != null;

  /// The slot of the card that [ray] goes through.
  CardSlot? slotAt(Ray3 ray) {
    final CardPlace? card = _shown;
    if (card == null) return null;
    CardSlot? found;
    for (final CardItem item in _scene.items) {
      if (item is! CardSlot || found != null && item.z < found.z) continue;
      final (double, double)? at = card.pixelAt(ray, item.z);
      if (at == null) continue;
      final (double x, double y) = at;
      final double half = item.size / 2;
      if ((x - item.x).abs() <= half && (y - item.y).abs() <= half) {
        found = item;
      }
    }
    return found;
  }

  /// What a press on [slot] does.
  List<StageEvent> pressSlot(CardSlot slot, {bool second = false}) =>
      _swap(slot, half: second);

  List<StageEvent> _swap(CardSlot slot, {required bool half}) {
    if (slot.index < 0 || slot.index >= sim.sim.inventorySize) {
      return const <StageEvent>[];
    }
    final SimSlotItem? lies = previewSimSlotAt(sim.sim.slotItems, slot.index);
    _changes++;
    if (lies != null && !lies.isEmpty) {
      final int taken = half ? (lies.count + 1) ~/ 2 : lies.count;
      hand = SimSlotItem(0, lies.material, taken);
      sim.setSlot(
        slot.index,
        material: lies.material,
        count: lies.count - taken,
      );
    } else if (!hand.isEmpty) {
      final int given = half ? 1 : hand.count;
      sim.setSlot(slot.index, material: hand.material, count: given);
      hand = SimSlotItem(0, hand.material, hand.count - given);
    }
    return const <StageEvent>[];
  }

  /// What a press on the container does.
  List<StageEvent> use() {
    _changes++;
    final String id = _place?.id ?? '';
    if (!_mayOpen) {
      return const <StageEvent>[SoundEvent('block.chest.locked')];
    }
    if (sim.use() case final String sound) {
      return <StageEvent>[SoundEvent(sound)];
    }
    if (isOpen) {
      _lidAt = (from: _lid(_tick), tick: _tick);
      _settle();
      return <StageEvent>[?_soundOf(id, 'close')];
    }
    if (sim.sim.inventorySize == 0) return const <StageEvent>[];
    _lidAt = (from: _lid(_tick), tick: _tick);
    _isOpen = true;
    _falls.addAll(<_Fall>[
      for (final (int at, SimSlotItem item) in sim.sim.slotItems.indexed)
        _Fall(item, _tick + 4 + at * 5.0),
    ]);
    sim.empty();
    return <StageEvent>[?_soundOf(id, 'open')];
  }

  static StageEvent? _soundOf(String id, String what) => switch (id) {
    'barrel' => SoundEvent('block.barrel.$what'),
    'ender_chest' => SoundEvent('block.ender_chest.$what'),
    'chest' ||
    'trapped_chest' ||
    'chest_minecart' => SoundEvent('block.chest.$what'),
    _ when id.endsWith('shulker_box') => SoundEvent('block.shulker_box.$what'),
    _ => null,
  };

  // --- what falls in ----------------------------------------------------------

  void _land(double tick) {
    if (_falls.isEmpty) return;
    for (final _Fall fall in _falls.toList()) {
      if (tick < fall.lands) continue;
      _falls.remove(fall);
      _put(fall.item);
    }
  }

  void _put(SimSlotItem item) {
    _changes++;
    sim.setSlot(item.slot, material: item.material, count: item.count);
  }

  /// Shut, with everything inside.
  void _settle() {
    _isOpen = false;
    _falls
      ..forEach((_Fall fall) => _put(fall.item))
      ..clear();
  }

  /// A lid that starts to go up is a little open at once, so that a press
  /// shows while the clock stands.
  double _lid(double tick) {
    final double part = (tick - _lidAt.tick) / _lidTicks;
    return _isOpen
        ? (_lidAt.from + part).clamp(.01, 1).toDouble()
        : (_lidAt.from - part).clamp(0, 1).toDouble();
  }

  bool _isBusy(double tick) =>
      _falls.isNotEmpty || _lid(tick) != (_isOpen ? 1 : 0);
}

/// What a container and its card show at one moment.
final class CardShot {
  const CardShot(
    this.things, {
    this.scene = PreviewCardScene.empty,
    this.card,
    this.moves = false,
  });

  final List<StageThing> things;
  final PreviewCardScene scene;

  /// Where the card hangs, null while nobody looks at the container.
  final CardPlace? card;

  /// Whether it looks different a moment later, apart from what the simulation
  /// itself does.
  final bool moves;
}

/// A stack on its way into the container.
final class _Fall {
  const _Fall(this.item, this.starts);

  final SimSlotItem item;
  final double starts;

  static const double _high = 1.4, _ticks = 8;

  double get lands => starts + _ticks;

  Figure? draw(String key, ContainerPlace place, StageSituation now) {
    final double part = (now.tick - starts) / _ticks;
    if (part < 0 || part >= 1) return null;
    final double y = place.height + _high * (1 - part * part);
    return Figure(
      '$key-${item.slot}',
      place: Matrix4.placed(
        place.feet + Vector3(0, y, 0),
        yaw: now.tick * 9 % 360,
      ),
      parts: placedParts(
        now.models.item(item.material),
        Matrix4.scale(.4, .4, .4),
      ),
      pressable: false,
    );
  }
}
