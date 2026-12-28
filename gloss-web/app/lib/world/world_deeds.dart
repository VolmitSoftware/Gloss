part of 'world_run.dart';

typedef _Asks = void Function(ScreenAnswer answer, double tick);

/// Something that the player does as soon as he is there.
final class _Errand {
  _Errand(this.at, this.reach, this.deed);

  final Vector3 Function() at;
  final double reach;
  final void Function() deed;

  /// How often he sets out again for something that has walked on.
  int left = 4;

  /// How near he walks.
  double get stop => reach * .8;
}

/// The list of actions of a hologram, and the page that it was turned to.
final class _Clicks {
  _Clicks(this.run);

  final ActionRun run;
  List<String> pages = const <String>[];
  String? shown, turned;
}

/// What the player does in the meadow.
extension WorldDeeds on WorldRun {
  /// How far a player reaches to creatures and to blocks, in blocks from his
  /// eyes, and to a hologram
  /// (`InteractionHitboxService.INTERACTION_RANGE`).
  static const double creatureReach = 3, blockReach = 4.5, hologramReach = 8;

  Vector3 get eyes => walk.feet + Vector3(0, walk.sneaks ? 1.27 : 1.62, 0);

  MenuViewer get by => (feet: walk.feet, yaw: walk.eye.yaw);

  // --- ways -----------------------------------------------------------------------

  /// Does [deed] when [at] is within [reach] of his eyes, and walks there first
  /// when it is not. Seen from outside nothing is too far away.
  void within(double reach, Vector3 Function() at, void Function() deed) {
    _errand = _faces = null;
    final _Errand errand = _Errand(at, reach, deed);
    if (!isBound || _reaches(errand)) return deed();
    _errand = errand;
    walk.walkTo(at(), stop: errand.stop);
    notifyListeners();
  }

  /// Half a creature is nearer than its middle.
  bool _reaches(_Errand errand) =>
      (errand.at() - eyes).length <= errand.reach + .3;

  /// Whether he is on his way to something.
  bool get isUnderway => _errand != null;

  /// Does what he set out for once he is there. [tick] calls it; a world that
  /// stands asks for it with every step.
  void goOn() {
    if (_faces case final Vector3 Function() at when walk.wanted == null) {
      _faces = null;
      if (walk.input.idle) lookAt(at());
    }
    final _Errand? errand = _errand;
    if (errand == null) return;
    if (_reaches(errand)) {
      _errand = null;
      _faces = errand.at;
      return errand.deed();
    }
    if (!walk.input.idle || walk.wanted == null && errand.left-- == 0) {
      _errand = null;
    } else if (walk.wanted == null) {
      walk.walkTo(errand.at(), stop: errand.stop);
    }
  }

  static const double _far = 32, _before = 6;

  /// Turns to [place], or takes the player there when that is far away.
  void lookAt(Vector3 place) {
    _errand = _faces = null;
    if (WorldPlaces.distance(place, walk.feet) > _far) return _visit(place);
    walk.walkTo(place, stop: double.infinity);
    notifyListeners();
  }

  /// A few blocks before [place], on the side that he comes from.
  void _visit(Vector3 place) {
    final Vector3 way = walk.feet - place;
    final double far = math.max(.01, math.sqrt(way.x * way.x + way.z * way.z));
    Vector3 feet = Vector3(place.x, 0, place.z + _before);
    for (int turn = 0; turn < 12; turn++) {
      final double angle =
          math.atan2(way.x / far, way.z / far) + turn * math.pi / 6;
      final Vector3 spot = Vector3(
        place.x + math.sin(angle) * _before,
        0,
        place.z + math.cos(angle) * _before,
      );
      if (!_isFree(spot)) continue;
      feet = spot;
      break;
    }
    final Eye eye = Eye.towards(feet + const Vector3(0, 1.62, 0), place);
    walk.stand(feet, yaw: eye.yaw, pitch: eye.pitch.clamp(-60, 60));
    look();
  }

  /// Takes the player to the document, into another world if that is where it
  /// stands.
  void goTo(DocumentReading reading) {
    final WrittenPlace? written = WrittenPlace.of(reading);
    if (written != null && written.world != viewer.world) {
      _near = reading.id;
      viewer.world = written.world;
      return;
    }
    final Vector3? place =
        sight[reading.id]?.place ?? places.standing[reading.id];
    if (place != null) _visit(place);
  }

  /// Takes him where an action sent him. [tick] calls it; a world that stands
  /// asks for it before it is drawn.
  void arrive() {
    final TeleportEvent? to = _sent;
    if (to == null || _again && !clock.playing) return;
    final String world = worldFolder(to.world);
    final bool leaves = world != viewer.world;
    _sent = null;
    _lands = to;
    menus.teleported(leaves: leaves);
    if (chest?.document?.closeOnTeleport ?? true) _dropChest();
    if (leaves) {
      viewer.world = world;
    } else {
      _land(to);
      look();
    }
    _lands = null;
  }

  /// The meadow is flat, so he always comes to its ground.
  void _land(TeleportEvent to) {
    final Vector3 place = places.toMeadow(Vector3(to.x, to.y, to.z));
    _errand = _faces = null;
    walk.stand(
      Vector3(place.x, 0, place.z),
      yaw: to.yaw,
      pitch: to.pitch.clamp(-90, 90).toDouble(),
    );
  }

  /// The document that decides what lies around the place, if one is near.
  String? _nearestTo(TeleportEvent to) {
    final String world = worldFolder(to.world);
    final Vector3 place = Vector3(to.x, to.y, to.z);
    String? near;
    double least = _far;
    for (final WrittenPlace written in _written) {
      final double far = WorldPlaces.distance(written.at, place);
      if (written.world != world || far > least) continue;
      near = written.id;
      least = far;
    }
    return near;
  }

  // --- creatures --------------------------------------------------------------------

  static const Map<String, String> _loot = <String, String>{
    'pig': 'porkchop',
    'zombie': 'rotten_flesh',
    'sheep': 'mutton',
  };

  /// Hits the creature or the player [key]. False for anything else.
  bool hit(String key) {
    for (final WorldMob mob in cast.mobs) {
      if (mob.key != key) continue;
      within(
        creatureReach,
        () => mob.at(now, walk.feet).feet + const Vector3(0, .6, 0),
        () => _hit(
          key,
          mob.type,
          previewReadable(mob.type),
          mob.life,
          mob.maxHealth,
          mob.at(now, walk.feet).feet,
        ),
      );
      return true;
    }
    for (final WorldPerson person in cast.people) {
      if (person.key != key) continue;
      within(
        creatureReach,
        () => person.feet + const Vector3(0, 1.2, 0),
        () => _hit(
          key,
          'player',
          person.who.name,
          person.life,
          person.who.maxHealth,
          person.feet,
        ),
      );
      return true;
    }
    return false;
  }

  void _hit(
    String key,
    String type,
    String name,
    CreatureLife life,
    double whole,
    Vector3 feet,
  ) {
    if (!life.hit(whole, clock.ms)) return;
    final CreatureState state = life.at(whole, clock.ms);
    fight.hit(
      key,
      (
        type: type,
        name: name,
        by: viewer.name,
        feet: feet,
        isCritical: isBound && !walk.grounded,
      ),
      state.damage,
      now.floor(),
    );
    behaviors.fire(BehaviorEvent.damage(state.damage, 'entity_attack'), now);
    if (state.health <= 0) {
      behaviors.fire(BehaviorEvent.kill('minecraft:$type'), now);
      if (_loot[type] case final String loot) {
        items.fall(stackNamed(loot), feet, tick: now.floor(), eyes: .5);
      }
    }
    look();
  }

  /// The nearest creature, else the nearest player.
  String? get nearestTarget {
    String? key;
    double least = double.infinity;
    void try_(String name, Vector3 feet) {
      final double far = (feet - walk.feet).length;
      if (far >= least) return;
      least = far;
      key = name;
    }

    for (final WorldMob mob in cast.mobs) {
      try_(mob.key, mob.at(now, walk.feet).feet);
    }
    if (key != null) return key;
    for (final WorldPerson person in cast.people) {
      try_(person.key, person.feet);
    }
    return key;
  }

  // --- items and blocks ----------------------------------------------------------------

  /// Throws one of the stack in his hand.
  void throwItem() {
    final LyingItem? item = items.drop(
      walk.feet,
      yaw: walk.eye.yaw,
      pitch: walk.eye.pitch,
      eyes: walk.sneaks ? 1.27 : 1.62,
      tick: now.floor(),
    );
    if (item == null) return;
    behaviors.fire(
      BehaviorEvent.item('drop', 'minecraft:${item.stack.material}', 1),
      now,
    );
    look();
  }

  static Vector3 _middleOf(BlockCell cell) =>
      WorldWall.boxOf(cell).center - const Vector3(0, .2, 0);

  void breakBlock(BlockCell cell) {
    if (!wall.blocks.containsKey(cell)) return;
    within(blockReach, () => _middleOf(cell), () {
      final String? material = wall.take(cell);
      if (material == null) return;
      behaviors.fire(
        BehaviorEvent.block('block_break', 'minecraft:$material'),
        now,
      );
      items.fall(
        stackNamed(material),
        Vector3(cell.x + .5, 0, cell.z + .5),
        tick: now.floor(),
        eyes: cell.y + .5,
      );
      look();
    });
  }

  /// Puts the block in his hand into [cell]. False when he holds none.
  bool placeBlock(BlockCell cell) {
    final ShowcaseDrop? held = items.held;
    if (held == null || !held.block) return false;
    within(blockReach, () => _middleOf(cell), () {
      final Vector3 feet = walk.feet;
      final Bounds3 body = Bounds3(
        feet - const Vector3(.3, 0, .3),
        feet + const Vector3(.3, 1.8, .3),
      );
      if (!wall.put(cell, held.material, body: body)) return;
      items.remove(held.material, 1);
      behaviors.fire(
        BehaviorEvent.block('block_place', 'minecraft:${held.material}'),
        now,
      );
      look();
    });
    return true;
  }

  // --- words ----------------------------------------------------------------------------

  /// What somebody in the meadow says.
  void speak(WorldPerson person, String message) {
    final ({HudLine? line, String? heard}) said = talk.say(
      message,
      key: person.key,
      name: person.who.name,
      who: person.who,
      reader: viewer.name,
      channel: _channel,
      text: _talkText,
    );
    _hear(said.line, sight.channel);
  }

  GameText get _talkText => textOf(sight.channel ?? documents.all.first);

  /// What the player writes into the chat: words, or a command.
  void say(String typed) {
    final String message = typed.trim();
    if (message.isEmpty) return;
    if (message.startsWith('/')) return _command(message.substring(1).trim());
    final ({HudLine? line, String? heard}) said = talk.say(
      message,
      key: 'player',
      name: viewer.name,
      who: null,
      reader: viewer.name,
      channel: _channel,
      text: _talkText,
    );
    _hear(said.line, sight.channel);
    if (said.heard case final String heard) {
      behaviors.fire(BehaviorEvent.chat(heard), now);
    }
    look();
  }

  /// A line in chat. A press on it finds [of].
  void _hear(HudLine? line, DocumentReading? of) {
    if (line == null) return;
    live.say(
      of == null
          ? line
          : HudLine(<HudRun>[
              for (final HudRun run in line.runs)
                run.tag == null ? run.tagged(SpotOf(of.id)) : run,
            ]),
      now,
    );
  }

  /// A command starts a behavior, or opens the menu or the chest of its name.
  void _command(String line) {
    if (line.isEmpty) return;
    final int space = line.indexOf(' ');
    final String name = space < 0 ? line : line.substring(0, space);
    final int heard = behaviors.fire(
      BehaviorEvent.command(
        name,
        behaviorArguments(space < 0 ? '' : line.substring(space)),
      ),
      now,
    );
    if (heard > 0) return look();
    final DocumentReading? opens =
        documents.named<HuiMenu>(name) ??
        documents.named<GlossInventoryDoc>(name);
    if (opens != null) return open(opens);
    // The answer of the game.
    live
      ..say(
        HudLine.plain(
          'Unknown or incomplete command, see below for error',
          color: _red,
        ),
        now,
      )
      ..say(
        HudLine(<HudRun>[
          HudRun(line, color: _red, underlined: true),
          const HudRun('<--[HERE]', color: _red, italic: true),
        ]),
        now,
      );
  }

  static const int _red = 0xFF5555;

  /// The commands of the workspace, for the chat to suggest.
  Iterable<String> get commands => <String>{
    for (final NamedBehavior behavior in _behaviors)
      for (final GlossBehaviorEntry entry in behavior.doc.on)
        if (entry.trigger == 'command' && entry.name != null) '/${entry.name}',
    for (final String menu in documents.of<HuiMenu>().keys) '/$menu',
    for (final String chest in documents.of<GlossInventoryDoc>().keys)
      '/$chest',
  };

  // --- what opens -------------------------------------------------------------------------

  void open(DocumentReading reading) {
    switch (reading.model) {
      case HuiMenu():
        menus.open(reading.runtimeId, by);
      case GlossInventoryDoc():
        _openChest(reading.runtimeId);
      default:
        return;
    }
    look();
  }

  /// Whether the menu or the inventory lies open before him.
  bool isOpen(DocumentReading reading) => switch (reading.model) {
    HuiMenu() => menus.own.id == reading.runtimeId,
    GlossInventoryDoc() =>
      (chest?.isOpen ?? false) && chest?.opens == reading.runtimeId,
    _ => false,
  };

  void _openChest(
    String id, [
    Map<String, Object?> args = const <String, Object?>{},
  ]) {
    if (documents.named<GlossInventoryDoc>(id) == null) return;
    _dropChest();
    chest = ChestRun(
      session,
      store,
      read,
      opens: id,
      args: args,
      onWorld: behaviors.happens,
      onPressed: (String chest, int slot) => behaviors.fire(
        BehaviorEvent.menu('inventory_click', chest, '$slot'),
        now,
      ),
      onTeleport: _teleport,
      live: live,
    )..addListener(notifyListeners);
  }

  void _dropChest() {
    chest
      ?..removeListener(notifyListeners)
      ..dispose();
    chest = null;
  }

  /// Closes the topmost thing that is open: a screen, a chest, the menu. False
  /// when nothing is.
  bool closeTop() {
    if (chest != null) {
      _dropChest();
    } else if (screens.isOpen) {
      screens.close();
    } else if (menus.own.isOpen) {
      menus.close();
    } else {
      return false;
    }
    notifyListeners();
    return true;
  }

  // --- presses with actions -----------------------------------------------------------------

  /// The page that somebody turned the hologram to.
  String? pageOf(DocumentReading hologram) => _clicks[hologram.id]?.turned;

  /// Runs the [actions] of a hologram while [shown] of its [pages] is there.
  void click(
    DocumentReading hologram,
    List<Object?> actions, {
    required String trigger,
    required List<String> pages,
    required String? shown,
  }) {
    final _Clicks clicks = _clicks[hologram.id] ??= _clicksOf(hologram);
    clicks
      ..pages = pages
      ..shown = shown
      ..run.name = viewer.name
      ..run.start(actions, owner: 'hologram', trigger: trigger, tick: now);
    notifyListeners();
  }

  _Clicks _clicksOf(DocumentReading hologram) {
    late final _Clicks clicks;
    final ActionRun run = ActionRun(
      scope: (Map<String, Object> more) => viewer.condition(
        more: <String, Object>{
          ...GameText.knownOf(session, store),
          ...behaviors.state,
          ...more,
        },
      ),
      texts: (Map<String, Object> more) =>
          GameText.samplesOf(session, store, more: more),
      name: viewer.name,
      answer: (StageEvent event, double tick) {
        if (event case NavigateEvent(
          :final String mode,
          :final String? target,
        )) {
          // From here only its own pages can be turned
          // (`HologramActionContext.navigate`).
          if (mode != 'page') return;
          clicks.turned =
              HologramRun.turned(clicks.pages, clicks.shown, target) ??
              clicks.turned;
          clicks.shown = clicks.turned;
          return;
        }
        _answer(event, tick, clicks.run.follow);
      },
      onWorld: behaviors.happens,
    );
    return clicks = _Clicks(run);
  }

  /// A press on a menu or a panel. False when [ray] meets none.
  bool pressMenu(Ray3 ray, {bool second = false, bool shift = false}) {
    final MenuRun? run = menus.along(ray, eyes: eyes);
    if (run == null) return false;
    _answerAll(menus.press(run, ray, second: second, shift: shift), run);
    look();
    return true;
  }

  /// A press along [ray] on a container or on the card before it. False when it
  /// meets none. The stack in his hand goes in, or what lies there comes out.
  bool pressCard(Ray3 ray, {bool second = false}) {
    for (final WorldContainer container in containers.standing.values) {
      final CardRun card = container.run;
      if (!card.meets(ray)) continue;
      final CardSlot? slot = card.slotAt(ray);
      within(blockReach, () => container.place.middle, () {
        final ShowcaseDrop? held = items.held;
        card.hand = SimSlotItem(
          0,
          (held?.material ?? '').toUpperCase(),
          held?.amount ?? 0,
        );
        final List<StageEvent> events = slot == null
            ? card.use()
            : card.pressSlot(slot, second: second);
        if (slot != null) items.hold(card.hand.material, card.hand.count);
        for (final StageEvent event in events) {
          _answer(event, now);
        }
        look();
      });
      // The card hangs there only while he looks at the container.
      if (slot == null && !isUnderway) lookAt(container.place.middle);
      return true;
    }
    return false;
  }

  void _answerAll(List<StageEvent> events, MenuRun run) {
    for (final StageEvent event in events) {
      _answer(
        event,
        now,
        (ScreenAnswer answer, double tick) =>
            _answerAll(run.follow(answer, tick), run),
      );
    }
  }

  /// A press on the window of the chest.
  void pressChest(HudPress press) {
    final ChestRun? open = chest;
    if (open == null) return;
    open.press(press);
    if (identical(chest, open) && !open.isOpen && !open.screens.isOpen) {
      _dropChest();
    }
    look();
  }

  // --- what actions do ----------------------------------------------------------------------

  /// Everything that comes to the player, from wherever it does. [asks] goes on
  /// with what he answers.
  void _answer(StageEvent event, double tick, [_Asks? asks]) {
    switch (event) {
      case SurfaceEvent(:final String id):
        send(id, tick);
      case InventoryEvent(:final String id, :final Map<String, Object?> args):
        _openChest(id, args);
      case CloseEvent() || NavigateEvent(mode: 'close'):
        menus.close();
      case NavigateEvent(:final String? target):
        if (target != null) menus.open(target, by);
      case BookEvent() || PromptEvent() || DialogEvent():
        _asks = asks;
        screens.open(event);
      case WorldEvent():
        behaviors.happens(event, tick);
      case TeleportEvent():
        _teleport(event);
      case SoundEvent(:final String sound):
        _heard = (
          sound: sound,
          tick: tick,
          at: pressedAt ?? eyes + walk.eye.forward * 2,
        );
        pressedAt = null;
      default:
        live.answer(event, tick);
    }
  }

  void _teleport(TeleportEvent to) {
    _again = _lands != null;
    _sent = to;
    notifyListeners();
  }

  bool _onWorld(WorldEvent event, double tick) => effects.answer(
    event,
    tick,
    scope: viewer.condition(
      more: <String, Object>{
        ...GameText.knownOf(session, store),
        ...behaviors.state,
      },
    ),
    items: items,
    at: walk.feet,
    time: viewer.time,
    tell: (String message) => live.say(read(message), tick),
  );

  // --- the one press that helps ----------------------------------------------------------------

  /// Does what the list offers for a document. False for what is not to be seen
  /// in the world, such as the server list.
  bool act(Sighting sighting) {
    final DocumentReading reading = sighting.reading;
    switch (sighting.remedy) {
      case SampleRemedy(:final SampleChange change):
        change.apply(viewer);
      case DocumentRemedy(:final JsonPath path):
        store.openDocument(reading.id);
        workspace.document.write(
          path,
          path.last == 'when' ? 'true' : true,
          step: huiText('Show'),
        );
      case TravelRemedy():
        goTo(reading);
      case ActRemedy(:final WorldAct act):
        return _act(act, reading);
      case null:
        return false;
    }
    return true;
  }

  bool _act(WorldAct act, DocumentReading reading) {
    switch (act) {
      case WorldAct.open:
        if (reading.model is! HuiMenu && reading.model is! GlossInventoryDoc) {
          return false;
        }
        open(reading);
      case WorldAct.join:
        _guest = !_guest;
        _announce(_guest ? 'join' : 'leave', 'Robin');
      case WorldAct.say:
        final WorldPerson? person =
            cast.people.where((WorldPerson it) {
              return sight.bubbles[it.key]?.id == reading.id;
            }).firstOrNull ??
            _speaker;
        if (person == null) return true;
        speak(person, WorldTalk.sentence(_sentences++, viewer.name, _channel));
        if (sight.bubbles[person.key]?.id == reading.id) {
          lookAt(person.feet + const Vector3(0, 2, 0));
        }
      case WorldAct.hit:
        if (nearestTarget case final String key) hit(key);
      case WorldAct.write:
        writesIn = reading.runtimeId;
        look();
      case WorldAct.tab:
        showsTab = !showsTab;
      case WorldAct.run:
        run(reading);
    }
    notifyListeners();
    return true;
  }

  /// Starts what a document does: the surface, or the entry [at] of a behavior
  /// as if its trigger had happened.
  void run(DocumentReading reading, [int at = 0]) {
    if (reading.model case final GlossBehaviorDoc doc) {
      if (at >= doc.on.length) return;
      behaviors.run(
        (id: reading.runtimeId, doc: doc),
        at,
        BehaviorEvent.sampleOf(doc.on[at], viewer.world),
        now,
      );
    } else {
      send(reading.runtimeId, now);
    }
    look();
  }
}
