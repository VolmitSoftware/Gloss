part of 'world_sight.dart';

/// What people have over their heads, and what creatures, items and containers
/// show.
extension _PeopleSight on WorldSight {
  void _overHeads() {
    _perPerson(
      documents.readingsOf<GlossNameplateDoc>(),
      nameplates,
      _Claim.of,
    );
    _perPerson(documents.readingsOf<GlossNametagDoc>(), nametags, _Claim.of);
    for (final DocumentReading it in documents.readingsOf<GlossNametagDoc>()) {
      final Iterable<String> has = nametags.keys.where(
        (String key) => nametags[key] == it,
      );
      if (has.isEmpty || !has.every(nameplates.containsKey)) continue;
      _put(
        Sighting(
          it,
          SightState.hidden,
          huiText('Behind the nameplate {name}', <String, Object?>{
            'name': nameplates[has.first]!.runtimeId,
          }),
        ),
      );
    }
    _bubbles();
  }

  /// Gives every person the strongest of [candidates] for him.
  void _perPerson(
    Iterable<DocumentReading> candidates,
    Map<String, DocumentReading> into,
    _Claim Function(DocumentReading it) claimOf,
  ) {
    final Map<DocumentReading, Sighting> reasons =
        <DocumentReading, Sighting>{};
    for (final SeenPerson person in view.people) {
      final Map<DocumentReading, _Claim> able = <DocumentReading, _Claim>{};
      for (final DocumentReading it in candidates) {
        final _Claim claim = claimOf(it);
        final Sighting? refused = _refused(
          it,
          show: claim.show,
          when: claim.when,
          permission: claim.permission,
          scope: person.scope,
        );
        if (refused == null) {
          able[it] = claim;
        } else {
          reasons[it] ??= refused;
        }
      }
      final DocumentReading? wins = WorldSight._first(able);
      if (wins == null) continue;
      into[person.key] = wins;
      for (final DocumentReading it in able.keys) {
        if (it == wins) {
          reasons[it] = Sighting.shown(it, place: person.feet);
        } else if (reasons[it]?.state != SightState.shown) {
          reasons[it] = WorldSight._behind(it, wins, able);
        }
      }
    }
    for (final DocumentReading it in candidates) {
      _put(
        reasons[it] ??
            Sighting(it, SightState.hidden, huiText('Nobody is there')),
      );
    }
  }

  void _bubbles() {
    final Map<String, GlossBubbleStyleDoc> styles = documents
        .of<GlossBubbleStyleDoc>();
    if (styles.isEmpty) return;
    final Map<String, Vector3> places = <String, Vector3>{};
    for (final SeenPerson person in view.people) {
      final String? id = bubbleStyle(styles, person.scope);
      if (documents.named<GlossBubbleStyleDoc>(id) case final it?) {
        bubbles[person.key] = it;
        places.putIfAbsent(it.runtimeId, () => person.feet);
      }
    }
    for (final DocumentReading it
        in documents.readingsOf<GlossBubbleStyleDoc>()) {
      final GlossBubbleStyleDoc style = styles[it.runtimeId]!;
      final Sighting? refused = _refused(it, show: it.json['show']);
      if (refused != null) {
        _put(refused);
        bubbles.removeWhere((String _, DocumentReading own) => own == it);
      } else if (style.blacklistWorlds.contains(view.viewer.world)) {
        _put(_notHere(it));
        bubbles.removeWhere((String _, DocumentReading own) => own == it);
      } else if (places[it.runtimeId] case final Vector3 place) {
        _put(
          Sighting(
            it,
            SightState.waits,
            huiText('On a message'),
            remedy: const ActRemedy(WorldAct.say),
            place: place,
          ),
        );
      } else if (style.select == null) {
        _put(Sighting(it, SightState.hidden, huiText('Chosen with a command')));
      } else {
        final Sighting? selects = _refused(it, when: style.select!.when);
        final String? other = bubbles.values.firstOrNull?.runtimeId;
        _put(
          selects ??
              Sighting(
                it,
                SightState.hidden,
                huiText('Lower priority than {name}', <String, Object?>{
                  'name': other ?? 'default',
                }),
              ),
        );
      }
    }
  }

  Sighting _notHere(DocumentReading it) => Sighting(
    it,
    SightState.hidden,
    huiText('Not in {world}', <String, Object?>{'world': view.viewer.world}),
  );

  Vector3? _near(List<Vector3> places) => nearest<Vector3>(
    places,
    1,
    distance: (Vector3 it) => (it - view.eyes).length,
    id: (Vector3 _) => '',
  ).firstOrNull;

  void _creatures() {
    final Vector3? creature = _near(<Vector3>[
      ...view.creatures,
      for (final SeenPerson person in view.people) person.feet,
    ]);
    for (final DocumentReading it
        in documents.readingsOf<GlossEntityOverlaysDoc>()) {
      final GlossEntityOverlaysDoc doc = it.model! as GlossEntityOverlaysDoc;
      final double far = creature == null
          ? double.infinity
          : (creature - view.eyes).length;
      final Sighting sighting = !doc.enabled
          ? WorldSight._switchedOff(it)
          : doc.blacklistWorlds.contains(view.viewer.world)
          ? _notHere(it)
          : far > doc.range
          ? Sighting(
              it,
              SightState.hidden,
              huiText('Nobody within {blocks} blocks', <String, Object?>{
                'blocks': doc.range.round(),
              }),
              remedy: creature == null ? null : const TravelRemedy(),
              place: creature,
            )
          : Sighting.shown(it, place: creature);
      _put(sighting);
      if (doc.enabled) overlays ??= it;
    }
    for (final DocumentReading it
        in documents.readingsOf<GlossDamageIndicatorsDoc>()) {
      final Sighting? refused = _refused(
        it,
        show: it.json['show'],
        when: WorldSight._audience(it),
        whenPath: WorldSight._audienceWhen,
      );
      _put(
        refused ??
            Sighting(
              it,
              SightState.waits,
              huiText('On a hit'),
              remedy: const ActRemedy(WorldAct.hit),
              place: creature,
            ),
      );
      if (refused == null) indicators ??= it;
    }
    for (final DocumentReading it
        in documents.readingsOf<GlossRealDropSettingsDoc>()) {
      final GlossRealDropSettingsDoc doc =
          it.model! as GlossRealDropSettingsDoc;
      final Sighting? refused = _refused(
        it,
        show: doc.show,
        when: WorldSight._audience(it),
        whenPath: WorldSight._audienceWhen,
      );
      _put(refused ?? Sighting.shown(it, place: _near(view.items)));
      if (refused == null) drops ??= it;
    }
    for (final DocumentReading it in documents.readingsOf<HuiPreviewDoc>()) {
      _card(it, it.model! as HuiPreviewDoc);
    }
  }

  void _card(DocumentReading it, HuiPreviewDoc card) {
    final ContainerPlace? place = view.containers[it.id];
    if (place != null) {
      _put(
        _refused(it, show: it.json['show'], place: place.middle) ??
            Sighting.shown(it, place: place.middle),
      );
    } else if (view.cards[it.id] case final String other) {
      _put(
        Sighting(
          it,
          SightState.hidden,
          huiText('Lower priority than {name}', <String, Object?>{
            'name': other,
          }),
        ),
      );
    } else {
      _put(
        Sighting(
          it,
          SightState.hidden,
          card.match.special == 'locked'
              ? huiText('For a locked container')
              : view.containers.length >= WorldSight.mostContainers
              ? huiText('Only {count} at once', const <String, Object?>{
                  'count': WorldSight.mostContainers,
                })
              : huiText('Match names no block or entity'),
        ),
      );
    }
  }
}
