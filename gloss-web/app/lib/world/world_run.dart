import 'dart:convert';
import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../config/showcase_flavor.dart' show ShowcaseDrop;
import '../kinds/connections/connection_line.dart';
import '../kinds/container_preview/card_run.dart' show CardRun;
import '../kinds/container_preview/container_things.dart' show ContainerPlace;
import '../kinds/hologram/hologram_run.dart' show HologramRun;
import '../kinds/inventory/chest_run.dart';
import '../kinds/menu/menu_run.dart' show MenuRun, MenuViewer;
import '../kinds/nameplate/shown_name.dart' show NameSubject;
import '../kinds/scoreboard/game_text.dart';
import '../kinds/surface/surface_event.dart';
import '../kinds/surface/surface_shot.dart';
import '../l10n/hui_localizations.dart';
import '../logic/behavior_triggers.dart';
import '../logic/mc_text.dart' show mcDefaultTextColor;
import '../logic/preview_card_scene.dart' show CardSlot;
import '../logic/preview_expr_functions.dart' show previewReadable;
import '../logic/preview_sim.dart' show SimSlotItem;
import '../logic/real_drop_selection.dart' show dropLook;
import '../logic/scoreboard_selection.dart' show GlossConditionContext;
import '../logic/surface_run.dart';
import '../logic/world/config_defaults.dart';
import '../model/gloss_surface_subscription.dart';
import '../model/model.dart';
import '../property/json_path.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../stage/hud/action_run.dart';
import '../stage/hud/hud_text.dart';
import '../stage/hud/hud_view.dart' show HudPress;
import '../stage/hud/live_hud.dart';
import '../stage/hud/screens/screen_run.dart';
import '../stage/hud/stage_event.dart';
import '../stage/playback.dart';
import '../stage/sample.dart';
import '../stage/world_life.dart';
import '../state/document_reading.dart';
import '../state/editor_store.dart';
import '../state/notifier.dart';
import '../state/workspace.dart' show WorkspaceDoc;
import 'reading_context.dart';
import 'sample_change.dart';
import 'world_behaviors.dart';
import 'world_cast.dart';
import 'world_containers.dart';
import 'world_documents.dart';
import 'world_effects.dart';
import 'world_fight.dart';
import 'world_items.dart';
import 'world_menus.dart';
import 'world_places.dart';
import 'world_sight.dart';
import 'world_talk.dart';
import 'world_wall.dart';

part 'world_deeds.dart';

/// Everything that happens in the meadow: the player who walks through it, the
/// others, the items, and what the documents of the workspace do about it.
/// Knows no widget; the page draws what stands here.
///
/// ```dart
/// final WorldRun run = WorldRun(session, workspace, walk: () => rig)..join();
/// run.tick();               // Whenever the clock went on.
/// run.press('pig');         // Hits it, or walks there first.
/// ```
final class WorldRun extends ChangeNotifier {
  /// [only] leaves documents out, for a stage of one of them.
  WorldRun(
    this.session,
    this.workspace, {
    required this._walk,
    this._isFree = _everywhere,
    this._only,
  }) {
    session.sample.addListener(_sampled);
    store.addListener(_edited);
    store.workspace.addListener(_edited);
    live.addListener(notifyListeners);
    screens.addListener(notifyListeners);
  }

  final EditorSession session;
  final OpenWorkspace workspace;
  final WalkRig Function() _walk;
  final bool Function(Vector3 feet) _isFree;
  final bool Function(WorkspaceDoc document)? _only;
  static bool _everywhere(Vector3 _) => true;

  EditorStore get store => workspace.store;
  Playback get clock => session.playback;
  Sample get viewer => session.sample;
  WalkRig get walk => _walk();

  late final WorldDocuments documents = WorldDocuments(store, only: _only);
  final WorldItems items = WorldItems();
  final WorldTalk talk = WorldTalk();
  final WorldFight fight = WorldFight();
  final WorldContainers containers = WorldContainers();
  final WorldEffects effects = WorldEffects();
  final WorldWall wall = WorldWall();

  late WorldPlaces places;
  late WorldCast cast;
  late WorldSight sight;

  late final LiveHud live = LiveHud(read);
  late final ScreenRun screens = ScreenRun(
    session,
    read: read,
    say: live.say,
    onAnswer: (ScreenAnswer answer, double tick) => _asks?.call(answer, tick),
  );
  late final WorldBehaviors behaviors = WorldBehaviors(
    session: session,
    store: store,
    documents: () => _behaviors,
    answer: (StageEvent event, double tick) => _answer(
      event,
      tick,
      (ScreenAnswer answer, double tick) =>
          behaviors.asked?.follow(answer, tick),
    ),
    onWorld: _onWorld,
    ran: (String id, int entry) => ranLast = (id: id, entry: entry),
  );

  late final WorldMenus menus = WorldMenus(
    documents: documents,
    tell: (BehaviorEvent event) => behaviors.fire(event, now),
    onWorld: behaviors.happens,
  );
  final Map<String, _Clicks> _clicks = <String, _Clicks>{};

  /// Goes on with what the player answers.
  _Asks? _asks;

  /// The chest that is open.
  ChestRun? chest;

  /// Whether what he does needs him near. False while the camera is elsewhere.
  bool isBound = true;

  /// Whether the player list is open.
  bool showsTab = false;

  _Errand? _errand;

  /// What he turns to as soon as he stands.
  Vector3 Function()? _faces;

  /// The document to stand at after a way into another world.
  String? _near;

  /// Where an action sent him. He gets there with the next tick, as on the
  /// server, so two that send him back and forth never stop the page.
  TeleportEvent? _sent;

  /// The place he is taken to right now, and whether another one follows from
  /// that.
  TeleportEvent? _lands;
  bool _again = false;

  /// Whether the guest who comes and goes is there.
  bool _guest = false;

  /// Which entry of a behavior ran last.
  ({String id, int entry})? ranLast;

  /// The channel that the player chose to write in.
  String? writesIn;

  /// The world that everything was laid out for.
  late String _world;
  Set<String> _inside = <String>{};
  int _last = 0, _joined = 0, _sentences = 0;
  bool _stands = false;

  /// Whether the player has come in.
  bool get isJoined => _stands;

  /// How often he has come in.
  int joins = 0;

  double get now => clock.ticks;

  // --- the documents ------------------------------------------------------------

  final Map<String, ReadingContext> _contexts = <String, ReadingContext>{};

  /// What the things of a document are made for.
  ReadingContext contextOf(DocumentReading reading) {
    final ReadingContext? known = _contexts[reading.id];
    return known != null && identical(known.reading, reading)
        ? known
        : _contexts[reading.id] = ReadingContext(session, workspace, reading);
  }

  /// The texts of a document at this moment, with what the behaviors know.
  GameText textOf(DocumentReading reading) =>
      GameText(contextOf(reading), clock.ms, values: behaviors.state);

  /// A text that no document of its own has.
  HudLine read(String text, {int color = mcDefaultTextColor}) =>
      switch (documents.all.firstOrNull) {
        null => HudLine.plain(text, color: color),
        final DocumentReading any => textOf(any).read(text, color: color),
      };

  late List<NamedBehavior> _behaviors = _readBehaviors();

  /// The surfaces with triggers are behaviors too (`SurfaceService`).
  List<NamedBehavior> _readBehaviors() => <NamedBehavior>[
    for (final MapEntry<String, GlossBehaviorDoc> it
        in documents.of<GlossBehaviorDoc>().entries)
      (id: it.key, doc: it.value),
    for (final MapEntry<String, GlossSurfaceDoc> it
        in documents.of<GlossSurfaceDoc>().entries)
      if (it.value.on case final List<GlossSurfaceSubscription> on
          when on.isNotEmpty)
        (
          id: 'surface:${it.key}',
          doc: GlossBehaviorDoc(
            on: <GlossBehaviorEntry>[
              for (final GlossSurfaceSubscription event in on)
                GlossBehaviorEntry(
                  trigger: event.trigger ?? '',
                  everyTicks: event.everyTicks,
                  when: '(${it.value.select.when}) && (${event.when ?? true})',
                  actions: <Map<String, Object?>>[
                    if ((event.delayTicks ?? 0) > 0)
                      <String, Object?>{
                        'type': 'delay',
                        'ticks': event.delayTicks,
                      },
                    <String, Object?>{'type': 'surface', 'surface': it.key},
                  ],
                ),
            ],
          ),
        ),
  ];

  Iterable<WrittenPlace> get _written =>
      documents.all.map(WrittenPlace.of).nonNulls;

  void _edited() {
    if (!_stands || !documents.refresh()) return;
    // The first ones with a place decide where the meadow lies.
    if (places.standing.isEmpty &&
        _written.any((WrittenPlace it) => it.world == viewer.world)) {
      return join();
    }
    _allow();
    _behaviors = _readBehaviors();
    places = places.following(_written);
    final WorldNeeds needs = WorldNeeds.of(documents);
    if (needs == cast.needs) {
      cast.follow(documents);
    } else {
      final bool lay = needs.items && !cast.needs.items;
      cast = WorldCast.of(documents, places);
      if (lay) items.reset(cast.items, now.floor());
    }
    _layContainers();
    look();
  }

  /// The person of the sample may do what every player may.
  void _allow() {
    for (final String permission in ConfigDefaults.everyone) {
      final bool asked = documents.all.any(
        (DocumentReading it) => it.document.json.contains("'$permission'"),
      );
      if (asked) viewer.begin(permission);
    }
  }

  void _layContainers() => containers
    ..lay(documents, places)
    ..follow(documents);

  void _sampled() {
    if (!_stands) return;
    final String world = viewer.world;
    if (world == _world) return look();
    final String before = _world;
    final TeleportEvent? lands = _lands;
    _lay(near: lands == null ? _near : _nearestTo(lands));
    if (lands != null) {
      _land(lands);
    } else if (_near case final String near) {
      _near = null;
      if (places.standing[near] case final Vector3 place) _visit(place);
    }
    _inside = <String>{};
    look();
    behaviors.fire(BehaviorEvent.worldChange(before, world), now);
  }

  // --- coming in ------------------------------------------------------------------

  /// The player comes in anew, and everything is as it was before him. One who
  /// [returns] is not told about it.
  void join({bool isFirst = true, bool returns = false}) {
    documents.refresh();
    _allow();
    _behaviors = _readBehaviors();
    live.clear();
    talk.clear();
    fight.clear();
    effects.clear();
    behaviors.clear();
    containers.clear();
    screens.close();
    _dropChest();
    menus.clear();
    _clicks.clear();
    showsTab = _guest = false;
    ranLast = null;
    writesIn = null;
    _errand = null;
    _sent = null;
    _titled = null;
    _held.clear();
    _heard = null;
    _inside = <String>{};
    _last = _joined = now.floor();
    _sentences = 0;
    _stands = true;
    joins++;
    _lay();
    look();
    if (returns) return notifyListeners();
    _announce(isFirst ? 'firstJoin' : 'join', viewer.name);
    behaviors
      ..fire(const BehaviorEvent('join'), now)
      ..fire(const BehaviorEvent('first_join'), now);
  }

  /// Puts everything on its place, and the player at its start. [near] is a
  /// document that he wants to see.
  void _lay({String? near}) {
    _world = viewer.world;
    places = WorldPlaces.of(
      _written,
      world: _world,
      near: near,
      isFree: _isFree,
    );
    cast = WorldCast.of(documents, places);
    items.reset(cast.items, now.floor());
    wall.build(cast.wall, places.heading, materials: cast.needs.blocks);
    _layContainers();
    final Eye eye = Eye.towards(
      places.start + const Vector3(0, 1.62, 0),
      places.middle,
    );
    walk.stand(places.start, yaw: eye.yaw, pitch: eye.pitch.clamp(-20, 20));
  }

  void _announce(String event, String name) {
    final DocumentReading? reading = sight.connections;
    final HudLine? line = reading == null
        ? HudLine.plain('$name joined the game', color: 0xFFFF55)
        : connectionLine(
            reading.model! as GlossConnectionsDoc,
            event,
            name,
            textOf(reading),
          );
    _hear(line, reading);
  }

  // --- time -------------------------------------------------------------------------

  /// How many ticks it makes up for after a pause of the page.
  static const int _most = 20;

  void tick() {
    if (!_stands) return;
    final int next = now.floor();
    if (next == _last) return;
    if (next < _last || next - _last > _most) _last = next - 1;
    while (_last < next) {
      _step(++_last);
    }
    notifyListeners();
  }

  /// Whether the player sneaked with the last tick.
  bool _sneaked = false;

  void _step(int tick) {
    arrive();
    goOn();
    final bool skips = walk.sneaks && !_sneaked;
    _sneaked = walk.sneaks;
    _watchRegions();
    for (final ShowcaseDrop taken in items.take(walk.feet, tick)) {
      behaviors.fire(
        BehaviorEvent.item(
          'pickup',
          'minecraft:${taken.material}',
          taken.amount,
        ),
        tick.toDouble(),
      );
    }
    fight.step(
      sight.indicators?.model as GlossDamageIndicatorsDoc?,
      tick,
      seed: clock.seed,
      names: store.workspaceNames,
    );
    containers.tick();
    behaviors.step(tick, skips: skips);
    for (final _Clicks clicks in _clicks.values.toList()) {
      if (clicks.run.waits) clicks.run.reach(tick.toDouble());
    }
    for (final (MenuRun run, List<StageEvent> events) in menus.reach(
      tick.toDouble(),
      skips: skips,
    )) {
      _answerAll(events, run);
    }
    if ((tick - _joined) % _pause == _pause ~/ 2 && _speaker != null) {
      speak(_speaker!, WorldTalk.sentence(_sentences++, viewer.name, _channel));
    }
    if (tick % _lookEvery == 0) look();
    _armTitle(tick);
  }

  /// Every eight seconds somebody says something.
  static const int _pause = 160, _lookEvery = 5;

  WorldPerson? get _speaker => cast.people.firstOrNull;
  GlossChannelDoc? get _channel => sight.channel?.model as GlossChannelDoc?;

  void _watchRegions() {
    final Set<String> inside = <String>{
      for (final WorldRegion region in cast.regions)
        if (region.holds(walk.feet)) region.name,
    };
    for (final String region in _inside.difference(inside)) {
      behaviors.fire(BehaviorEvent.region('region_leave', region), now);
    }
    for (final String region in inside.difference(_inside)) {
      behaviors.fire(BehaviorEvent.region('region_enter', region), now);
    }
    _inside = inside;
  }

  // --- what he sees -------------------------------------------------------------------

  /// Decides anew which documents the player meets.
  void look() {
    final double tick = now;
    final DocumentReading? any = documents.all.firstOrNull;
    sight = WorldSight.of(
      documents,
      SightView(
        viewer: viewer,
        places: places,
        eyes: walk.feet + const Vector3(0, 1.62, 0),
        people: <SeenPerson>[
          if (any != null)
            for (final WorldPerson person in cast.people)
              (key: person.key, scope: scopeOf(person), feet: person.feet),
        ],
        creatures: <Vector3>[
          for (final WorldMob mob in cast.mobs) mob.at(tick, walk.feet).feet,
        ],
        items: <Vector3>[
          for (final LyingItem item in items.lying) item.placeAt(tick),
        ],
        containers: <String, ContainerPlace>{
          for (final WorldContainer it in containers.standing.values)
            it.id: it.place,
        },
        cards: containers.beaten,
        writesIn: writesIn,
        heldBars: <String>{
          for (final MapEntry<String, _Held> it in _held.entries)
            if (it.key.startsWith(_barSlot) && tick < it.value.until)
              it.key.substring(_barSlot.length),
        },
        ms: clock.ms,
      ),
    );
    items.follow(_dropLook, store.workspaceNames);
    notifyListeners();
  }

  bool sneaks(WorldPerson person) =>
      person.sneaks(now.floor() - _joined) || person.life.sneaks(clock.ms);

  /// Another player as conditions see him.
  GlossConditionContext scopeOf(WorldPerson person) => NameSubject(
    contextOf(documents.all.first),
    who: person.who,
    isSneaking: sneaks(person),
    health: healthOf(person).health,
  ).scope;

  CreatureState healthOf(WorldPerson person) =>
      person.life.at(person.who.maxHealth, clock.ms, plays: clock.playing);

  GlossRealDropPresentation? _dropLook(
    ShowcaseDrop stack, {
    required bool isInWater,
  }) {
    final GlossRealDropSettingsDoc? doc =
        sight.drops?.model as GlossRealDropSettingsDoc?;
    return doc == null
        ? null
        : dropLook(doc, stack, world: viewer.world, isInWater: isInWater);
  }

  // --- surfaces that were sent -----------------------------------------------------------

  static const String _barSlot = 'bossbar:';

  /// Who has the title, the text over the hotbar and each group of boss bars
  /// until it ends.
  final Map<String, _Held> _held = <String, _Held>{};

  /// The document of what was sent to [slot] and still shows.
  String? sentTo(String slot) => switch (_held[slot]) {
    final _Held held when now < held.until => held.id,
    _ => null,
  };

  /// Whether the text of [slot] was sent, so that the automatic one waits.
  bool isHeld(String slot) => sentTo(slot) != null;

  /// Sends a surface as an action does.
  void send(String name, double tick) {
    final DocumentReading? reading = documents.named<GlossSurfaceDoc>(name);
    final StageEvent? event = surfaceEvent(name, store, session);
    if (reading == null || event == null) return;
    final GlossSurfaceDoc doc = reading.model! as GlossSurfaceDoc;
    final String slot = switch (doc.resolvedSurface) {
      glossSurfaceKindBossbar =>
        '$_barSlot${doc.extras['group'] as String? ?? 'main'}',
      final String kind => kind,
    };
    _held[slot] = _Held(
      reading.id,
      tick +
          SurfaceRun.showTicks(
            doc.resolvedSurface,
            surfaceShown(doc, textOf(reading)),
          ),
    );
    live.answer(event, tick);
  }

  /// `TitleTrigger`: what the automatic title was sent for, and when.
  (String, int)? _titled;

  void _armTitle(int tick) {
    final DocumentReading? reading = sight.title;
    if (reading == null) {
      _titled = null;
      return;
    }
    final String? held = sentTo(glossSurfaceKindTitle);
    if (held != null && held != reading.id) return;
    final GlossSurfacePresentation shown = surfaceShown(
      reading.model! as GlossSurfaceDoc,
      textOf(reading),
    );
    final String key = '${reading.id}/${jsonEncode(shown.toJson())}';
    final (String, int)? before = _titled;
    final bool repeats =
        shown.trigger == 'repeat' &&
        before != null &&
        tick - before.$2 >= SurfaceRun.repeatEvery(shown);
    if (before?.$1 == key && !repeats) return;
    _titled = (key, tick);
    send(reading.runtimeId, tick.toDouble());
  }

  /// The sound that was played last, and where it came from.
  ({String sound, double tick, Vector3 at})? get heard => _heard;
  ({String sound, double tick, Vector3 at})? _heard;

  /// Where somebody pressed last, for the sound of it.
  Vector3? pressedAt;

  /// Whether something still comes or goes by itself, apart from what always
  /// moves in a world that plays.
  bool get moves =>
      live.movesAt(now) ||
      screens.moves ||
      behaviors.waits ||
      _sent != null ||
      menus.moves ||
      _clicks.values.any((_Clicks it) => it.run.waits) ||
      effects.movesAt(now) ||
      (chest?.moves ?? false);

  @override
  void dispose() {
    session.sample.removeListener(_sampled);
    store.removeListener(_edited);
    store.workspace.removeListener(_edited);
    _dropChest();
    containers.clear();
    screens.dispose();
    live.dispose();
    super.dispose();
  }
}

final class _Held {
  const _Held(this.id, this.until);

  final String id;
  final double until;
}

/// The tag of everything on the screen that a document put there.
final class SpotOf {
  const SpotOf(this.id);

  final String id;

  @override
  bool operator ==(Object other) => other is SpotOf && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
