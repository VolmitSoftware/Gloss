part of 'world_things.dart';

/// Creatures, people and what is over their heads, items, bubbles and numbers.
extension _Movers on WorldThings {
  void _movers() {
    final DocumentReading? any = _run.documents.all.firstOrNull;
    if (any == null) return;
    final StageSituation now = _now(any, _ground, _eyes);
    for (final WorldMob mob in _run.cast.mobs) {
      _mob(mob, now);
    }
    for (final WorldPerson person in _run.cast.people) {
      _person(person, now);
    }
    if (!_world.asPlayer) _self(now);
    _items(now);
    _numbers();
  }

  // --- creatures ----------------------------------------------------------------

  void _mob(WorldMob mob, StageSituation now) {
    final MobStep step = mob.at(_tick, _run.walk.feet);
    final CreatureState life = mob.life.at(
      mob.maxHealth,
      now.ms,
      plays: _plays,
    );
    _things.add(
      creatureFigure(
        mob.key,
        mob.type,
        now,
        feet: step.feet,
        yaw: step.yaw,
        walk: step.walk,
        hurt: life.isHurt,
        dying: life.dying,
      ),
    );
    _name(mob.key, previewReadable(mob.type));
    _overlay(
      mob.key,
      mob.type,
      previewReadable(mob.type),
      step.feet,
      life,
      mob.maxHealth,
    );
  }

  void _name(String key, String said) {
    targets[key] = CreatureTarget(key);
    words[key] = said;
  }

  /// How far away somebody still looks at the player, and how far he turns his
  /// head for that.
  static const double _notices = 8, _neck = 50;

  void _person(WorldPerson person, StageSituation now) {
    final CreatureState life = _run.healthOf(person);
    final bool sneaks = _run.sneaks(person);
    final Vector3 way =
        _eyes - person.feet - Vector3(0, sneaks ? 1.27 : 1.62, 0);
    final bool looks = way.length <= _notices;
    final double turn = WorldPlaces.yawTo(person.feet, _eyes) - person.yaw;
    _things.add(
      creatureFigure(
        person.key,
        'player',
        now,
        feet: person.feet,
        yaw: person.yaw,
        headYaw: looks ? ((turn + 540) % 360 - 180).clamp(-_neck, _neck) : 0,
        headPitch: looks
            ? (-math.atan2(way.y, math.sqrt(way.x * way.x + way.z * way.z)) *
                      180 /
                      math.pi)
                  .clamp(-40, 40)
            : 0,
        sneaks: sneaks,
        hurt: life.isHurt,
        dying: life.dying,
        skin: playerSkinOf(person.who.name),
      ),
    );
    _name(person.key, person.who.name);
    final DocumentReading? plate = _run.sight.nameplates[person.key];
    _overHead(person, life, sneaks, plate);
    if (plate == null) {
      _overlay(
        person.key,
        'player',
        person.who.name,
        person.feet,
        life,
        person.who.maxHealth,
      );
    }
    _bubbles(person);
  }

  void _self(StageSituation now) => _things.add(
    creatureFigure(
      'player',
      'player',
      now,
      feet: _run.walk.feet,
      yaw: _run.walk.eye.yaw,
      headPitch: _run.walk.eye.pitch,
      sneaks: _run.viewer.sneaks,
      glow: _run.effects.glowOf('player', _tick),
      skin: playerSkinOf(_run.viewer.name),
      pressable: false,
    ),
  );

  // --- over their heads -----------------------------------------------------------

  /// What [make] made the last time, unless something of it is another one.
  _Shot _madeFor(
    String id,
    DocumentReading reading,
    Object of,
    Vector3 place,
    _Shot Function(StageSituation now) make,
  ) {
    final _Kept kept = _kept[id] ??= _Kept();
    final Object all = (
      reading,
      _run.viewer.revision,
      _run.documents.revision,
      _world.models,
      DistanceTier.of((place - _eyes).length),
      of,
    );
    if (kept.of != all ||
        kept.shot.turns && kept.eye != _eye ||
        kept.shot.moves && kept.tick != _tick.floor()) {
      kept
        ..shot = make(_now(reading, kept.memory, place))
        ..of = all
        ..eye = _eye
        ..tick = _tick.floor();
    }
    return kept.shot;
  }

  /// A box that takes the press on a text over a head: the text itself has
  /// none, as in the game.
  static Figure _pressOver(
    String key,
    Vector3 low, {
    required double width,
    required double height,
  }) => Figure(
    '$key/press',
    place: Matrix4.translation(low),
    billboard: Billboard.vertical,
    press: Bounds3(
      Vector3(-width / 2, 0, -.05),
      Vector3(width / 2, height, .05),
    ),
  );

  void _overHead(
    WorldPerson person,
    CreatureState life,
    bool sneaks,
    DocumentReading? plate,
  ) {
    final DocumentReading? shown = plate ?? _run.sight.nametags[person.key];
    final Vector3 head = person.feet + Vector3(0, sneaks ? 1.5 : 1.8, 0);
    if (shown == null) {
      _things.add(
        WorldText.nameTag(
          '${person.key}/name',
          place: head + const Vector3(0, .5, 0),
          rows: <List<TextRun>>[
            <TextRun>[TextRun(person.who.name)],
          ],
          sneaks: sneaks,
          pressable: false,
        ),
      );
      return;
    }
    final String key = '${person.key}/over';
    final _Shot shot = _madeFor(
      key,
      shown,
      (sneaks, life.health, person),
      person.feet,
      (StageSituation now) {
        final PersonNow him = PersonNow(
          now,
          life,
          sneaks: sneaks,
          feet: person.feet,
          who: person.who,
          key: key,
        );
        final OverHead over = switch (shown.model) {
          final GlossNameplateDoc doc => nameplateOver(doc, him),
          final Object? other => nametagOver(other! as GlossNametagDoc, him),
        };
        return _Shot(
          over.refusal != null || over.things.isEmpty
              ? const <StageThing>[]
              : <StageThing>[
                  ...over.things,
                  _pressOver(key, head, width: over.width, height: over.top),
                ],
          words: over.words,
          moves: over.moves || now.text.moves,
        );
      },
    );
    _add(shown, shot.things, shot.words);
  }

  void _overlay(
    String key,
    String type,
    String name,
    Vector3 feet,
    CreatureState life,
    double whole,
  ) {
    final DocumentReading? reading = _run.sight.overlays;
    if (reading == null) return;
    final double far = (feet - _eyes).length;
    final _Shot shot = _madeFor(
      '$key/overlay',
      reading,
      // Whatever it writes about the distance is whole blocks.
      (feet, life.health, life.isHurt, far.round()),
      feet,
      (StageSituation now) {
        final OverlayPicture picture = OverlayPicture.of(
          reading.model! as GlossEntityOverlaysDoc,
          now,
          EntityOverlaySample(
            name: name,
            entityType: type.toUpperCase(),
            world: _run.viewer.world,
            health: life.health,
            maxHealth: whole,
            distance: far,
            damage: life.damage,
            sinceHitMs: life.sinceHit.isFinite
                ? (life.sinceHit * 50).round()
                : 1 << 30,
            player: type == 'player',
            stackCount: 1,
          ),
          feet: feet,
          key: '$key/overlay',
        );
        final ({double height, double width}) size = sizeOfRows(
          rowsOf(picture.preview.rows),
          now.models.font,
          picture.doc.style,
        );
        return _Shot(
          <StageThing>[
            for (final StageThing thing in picture.things)
              // Nobody gave them a name, and a player has his own.
              if (thing.key != '$key/overlay/name') thing,
            if (picture.preview.visible)
              _pressOver(
                '$key/overlay',
                picture.anchor,
                width: size.width,
                height: size.height,
              ),
          ],
          words: picture.preview.lines.join(' '),
          moves: true,
          turns: picture.doc.particleLayers.isNotEmpty,
        );
      },
    );
    _add(reading, shot.things, shot.words);
  }

  void _bubbles(WorldPerson person) {
    final DocumentReading? style = _run.sight.bubbles[person.key];
    if (style == null) return;
    final int ms = _run.clock.ms;
    if (_run.talk.over(person.key, style, ms) case (
      :final talk,
      :final since,
    )) {
      final String key = '${person.key}/bubble';
      _add(
        style,
        bubbleThings(
          style.model! as GlossBubbleStyleDoc,
          _now(style, _memories[key] ??= StageMemory(), person.feet),
          talk,
          tick: (ms - since) / 50,
          eyes: (double _) => person.feet + const Vector3(0, 1.62, 0),
          key: key,
          pressable: true,
        ),
        person.who.name,
      );
    }
  }

  // --- items and numbers ------------------------------------------------------------

  void _items(StageSituation now) {
    final DocumentReading? drops = _run.sight.drops;
    for (final LyingItem item in _run.items.lying) {
      final Vector3 at = item.placeAt(_tick);
      final List<StageThing> things = switch (item.look) {
        final GlossRealDropPresentation look when drops != null => dropThings(
          look,
          _now(drops, _memories[item.key] ??= StageMemory(), at),
          item.stack,
          item.frameAt(_tick),
          feet: item.feetAt(_tick),
          yaw: item.yaw,
          key: item.key,
        ),
        _ => _plain(item, at, now),
      };
      _things.addAll(things);
      final ItemTarget target = ItemTarget(item);
      for (final StageThing thing in things) {
        targets[thing.key] = target;
      }
    }
    _memories.removeWhere(
      (String key, StageMemory _) =>
          key.startsWith('item-') &&
          !_run.items.lying.any((LyingItem it) => it.key == key),
    );
  }

  /// The copies that the client draws of a stack, up to so many each
  /// (`ItemEntityRenderer`).
  static int _copies(int amount) => switch (amount) {
    <= 1 => 1,
    <= 16 => 2,
    <= 32 => 3,
    <= 48 => 4,
    _ => 5,
  };

  /// An item without Gloss: it floats and turns.
  List<StageThing> _plain(LyingItem item, Vector3 at, StageSituation now) {
    final List<FigurePart> one = now.models.item(
      item.stack.material,
      pose: McDisplayPose.ground,
    );
    if (one.isEmpty) return const <StageThing>[];
    final double age = _tick - item.since;
    final double start = item.number * 1.7;
    final double bob = math.sin(age / 10 + start) * .1 + .1;
    final bool isFlat = !item.stack.block;
    final int copies = _copies(item.stack.amount);
    final double low = <double>[
      for (final FigurePart part in one)
        part.matrix.applyBounds(part.mesh.bounds).min.y,
    ].reduce(math.min);
    final Seeded random = Seeded(item.number);
    double off() => (random.nextDouble() * 2 - 1) * .15;
    return <StageThing>[
      Figure(
        item.key,
        place:
            Matrix4.translation(at + Vector3(0, bob + .0625 - low, 0)) *
            Matrix4.rotationY((age / 20 + start) * 180 / math.pi),
        parts: <FigurePart>[
          for (int copy = 0; copy < copies; copy++)
            ...placedParts(
              one,
              Matrix4.translation(
                isFlat
                    ? Vector3(0, 0, (copy - (copies - 1) / 2) * .09375)
                    : copy == 0
                    ? Vector3.zero
                    : Vector3(off(), off(), off()),
              ),
            ),
        ],
        press: const Bounds3(Vector3(-.25, -.2, -.25), Vector3(.25, .35, .25)),
        shadow: .15,
        shadowStrength: .75,
      ),
    ];
  }

  void _numbers() {
    final DocumentReading? reading = _run.sight.indicators;
    if (reading == null) return;
    for (final (int number, DamageNumber shown) in _run.fight.numbers) {
      _add(
        reading,
        damageThings(
          reading.model! as GlossDamageIndicatorsDoc,
          _now(reading, _memories[reading.id] ??= StageMemory(), shown.feet),
          shown,
          key: 'number-$number',
        ),
        '',
      );
    }
  }
}
