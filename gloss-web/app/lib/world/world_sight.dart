import 'dart:math' as math;

import 'package:block_stage/block_stage.dart' show Vector3;

import '../kinds/behavior/trigger_kind.dart';
import '../kinds/container_preview/container_things.dart' show ContainerPlace;
import '../kinds/surface/surface_spec.dart' show SurfaceSpec;
import '../l10n/hui_localizations.dart';
import '../logic/gloss_show.dart';
import '../logic/player_identity_preview.dart' show identityRuleMatches;
import '../logic/scoreboard_selection.dart';
import '../logic/world/config_defaults.dart';
import '../logic/world_choice.dart';
import '../model/gloss_surface_subscription.dart';
import '../model/model.dart';
import '../model/runtime_panel_definition.dart';
import '../property/json_path.dart';
import '../stage/sample.dart';
import '../state/document_reading.dart';
import '../state/workspace_panel.dart';
import 'sample_change.dart';
import 'sighting.dart';
import 'world_documents.dart';
import 'world_places.dart';

export 'sighting.dart';

part 'sight_people.dart';

/// Somebody who can have a name, a tag and a bubble over the head.
typedef SeenPerson = ({String key, GlossConditionContext scope, Vector3 feet});

/// What decides which documents the player meets.
final class SightView {
  const SightView({
    required this.viewer,
    required this.places,
    required this.eyes,
    this.people = const <SeenPerson>[],
    this.creatures = const <Vector3>[],
    this.items = const <Vector3>[],
    this.containers = const <String, ContainerPlace>{},
    this.cards = const <String, String>{},
    this.writesIn,
    this.heldBars = const <String>{},
    this.ms = 0,
  });

  final Sample viewer;
  final WorldPlaces places;

  /// In blocks of the meadow.
  final Vector3 eyes;
  final List<SeenPerson> people;

  /// Where creatures and items stand and lie.
  final List<Vector3> creatures, items;

  /// The container that stands there for a card, by the id of its document, and
  /// the name of another card that takes it.
  final Map<String, ContainerPlace> containers;
  final Map<String, String> cards;

  /// The channel that somebody chose to write in.
  final String? writesIn;

  /// The groups of boss bars that a sent one holds.
  final Set<String> heldBars;
  final int ms;
}

/// Which documents the player meets, and for every other one why he does not.
///
/// ```dart
/// final WorldSight sight = WorldSight.of(documents, view);
/// sight.all.where((it) => it.state == SightState.hidden).first.reason;
/// ```
final class WorldSight {
  WorldSight._(this.documents, this.view);

  factory WorldSight.of(WorldDocuments documents, SightView view) =>
      WorldSight._(documents, view).._look();

  final WorldDocuments documents;
  final SightView view;

  final Map<String, Sighting> _byId = <String, Sighting>{};

  /// What is there first, then what waits, then what is kept away. Within these
  /// by the names of their files.
  late final List<Sighting> all = <Sighting>[
    for (final SightState state in SightState.values)
      for (final DocumentReading reading in documents.all)
        if (_byId[reading.id] case final Sighting it when it.state == state) it,
  ];

  Sighting? operator [](String id) => _byId[id];
  bool shows(DocumentReading reading) =>
      _byId[reading.id]?.state == SightState.shown;

  /// What stands in the world, the nearest first.
  final List<DocumentReading> holograms = <DocumentReading>[];
  final List<DocumentReading> markers = <DocumentReading>[];
  final List<DocumentReading> waypoints = <DocumentReading>[];
  final List<DocumentReading> panels = <DocumentReading>[];

  /// The menus that they show, with their places.
  final Map<String, (DocumentReading, Vector3?)> _onPanels =
      <String, (DocumentReading, Vector3?)>{};

  /// What is on the screen of the player. One of each, but a boss bar for each
  /// group.
  DocumentReading? sidebar, title, actionBar, tablist, connections, motd;
  DocumentReading? channel, overlays, indicators, drops;
  final List<DocumentReading> bossBars = <DocumentReading>[];

  /// By the key of the person.
  final Map<String, DocumentReading> nameplates = <String, DocumentReading>{};
  final Map<String, DocumentReading> nametags = <String, DocumentReading>{};
  final Map<String, DocumentReading> bubbles = <String, DocumentReading>{};

  static const int _mostHolograms = 48;

  /// How many containers stand in the meadow.
  static const int mostContainers = 8;

  late final GlossConditionContext _viewer = view.viewer.condition();

  void _put(Sighting sighting) => _byId[sighting.reading.id] = sighting;

  void _look() {
    for (final DocumentReading reading in documents.all) {
      if (reading.unread != null) {
        _put(
          Sighting(
            reading,
            SightState.hidden,
            huiText('This file cannot be read'),
          ),
        );
      }
    }
    _standing();
    _screen();
    _overHeads();
    _creatures();
    _rest();
  }

  // --- conditions ---------------------------------------------------------------

  /// Why [reading] does not belong to [scope], or null when it does. Only what
  /// the player himself decides has a remedy in the sample.
  Sighting? _refused(
    DocumentReading reading, {
    Object? show = true,
    Object? when = true,
    String permission = '',
    JsonPath whenPath = const JsonPath('select.when'),
    GlossConditionContext? scope,
    Vector3? place,
  }) {
    final GlossConditionContext who = scope ?? _viewer;
    Sighting hidden(String reason, [SightRemedy? remedy]) => Sighting(
      reading,
      SightState.hidden,
      reason,
      remedy: remedy,
      place: place,
    );
    bool holds(Object? condition) =>
        glossShowMatches(condition, scope: who, nowMs: view.ms);
    if (_isOff(show)) {
      return hidden(
        huiText('Switched off'),
        const DocumentRemedy(JsonPath('show')),
      );
    }
    if (_isOff(when)) {
      return hidden(huiText('Condition is false'), DocumentRemedy(whenPath));
    }
    final bool lacks = !identityRuleMatches(permission, true, who);
    if (!lacks && holds(show) && holds(when)) return null;
    final SampleChange? change = scope == null
        ? SampleChange.towards(
            <Object?>[show, when],
            view.viewer,
            permission: permission,
          )
        : null;
    return hidden(
      lacks
          ? huiText('Needs {permission}', <String, Object?>{
              'permission': permission,
            })
          : huiText('Condition is false'),
      change == null ? null : SampleRemedy(change),
    );
  }

  static bool _isOff(Object? condition) =>
      condition == false || condition is String && condition.trim() == 'false';

  static Sighting _switchedOff(DocumentReading reading) => Sighting(
    reading,
    SightState.hidden,
    huiText('Switched off'),
    remedy: const DocumentRemedy(JsonPath('enabled')),
  );

  // --- what has a place ------------------------------------------------------------

  void _standing() {
    final List<(DocumentReading, Vector3, double)> holograms =
        <(DocumentReading, Vector3, double)>[];
    final List<(DocumentReading, Vector3, double)> markers =
        <(DocumentReading, Vector3, double)>[];
    final List<(DocumentReading, Vector3, double)> waypoints =
        <(DocumentReading, Vector3, double)>[];
    for (final DocumentReading reading in documents.all) {
      if (reading.unread != null) continue;
      final WrittenPlace? written = WrittenPlace.of(reading);
      if (written == null) {
        if (WorldDocuments.boardOf(reading) case final board?) {
          _panel(reading, board, null);
        }
        continue;
      }
      final Vector3? at = view.places.standing[reading.id];
      if (at == null) {
        _put(
          Sighting(
            reading,
            SightState.hidden,
            huiText('In {world}', <String, Object?>{'world': written.world}),
            remedy: const TravelRemedy(),
          ),
        );
        continue;
      }
      final double far = (at - view.eyes).length;
      switch (reading.model) {
        case final GlossHologramDoc doc:
          if (_away(reading, at, far, doc.viewDistance.toDouble())) continue;
          if (_refused(reading, show: reading.json['show'], place: at)
              case final Sighting refused) {
            _put(refused);
          } else {
            holograms.add((reading, at, far));
          }
        case final GlossMarkerDoc doc:
          if (_away(reading, at, far, math.min(doc.maxDistance, 128))) continue;
          if (far < doc.hideWithin) {
            _put(
              Sighting(
                reading,
                SightState.hidden,
                huiText('Hidden within {blocks} blocks', <String, Object?>{
                  'blocks': doc.hideWithin.round(),
                }),
                place: at,
              ),
            );
            continue;
          }
          if (_refused(
                reading,
                show: reading.json['show'],
                when: _audience(reading),
                whenPath: _audienceWhen,
                place: at,
              )
              case final Sighting refused) {
            _put(refused);
          } else {
            markers.add((reading, at, far));
          }
        case final GlossWaypointDoc doc:
          if (_refused(
                reading,
                show: doc.show,
                when: doc.audience,
                whenPath: _audienceWhen,
                place: at,
              )
              case final Sighting refused) {
            _put(refused);
          } else {
            waypoints.add((reading, at, far));
          }
        case WorkspacePanelData():
          _panel(reading, WorldDocuments.boardOf(reading)!, (at, far));
      }
    }
    _nearest(holograms, _mostHolograms, this.holograms);
    _nearest(markers, ConfigDefaults.markers, this.markers);
    _nearest(waypoints, ConfigDefaults.waypoints, this.waypoints);
  }

  static const JsonPath _audienceWhen = JsonPath('audience.when');
  static Object? _audience(DocumentReading reading) =>
      _audienceWhen.read(reading.json) ?? true;

  /// Notes that it is farther away than [limit].
  bool _away(DocumentReading reading, Vector3 at, double far, double limit) {
    if (far <= limit) return false;
    _put(
      Sighting(
        reading,
        SightState.hidden,
        Sighting.away(far),
        remedy: const TravelRemedy(),
        place: at,
      ),
    );
    return true;
  }

  void _nearest(
    List<(DocumentReading, Vector3, double)> found,
    int most,
    List<DocumentReading> into,
  ) {
    final List<(DocumentReading, Vector3, double)> near =
        nearest<(DocumentReading, Vector3, double)>(
          found,
          most,
          distance: ((DocumentReading, Vector3, double) it) => it.$3,
          id: ((DocumentReading, Vector3, double) it) => it.$1.runtimeId,
        );
    for (final (DocumentReading, Vector3, double) it in found) {
      if (near.contains(it)) {
        _put(Sighting.shown(it.$1, place: it.$2));
      } else {
        _put(
          Sighting(
            it.$1,
            SightState.hidden,
            huiText('Only {count} at once', <String, Object?>{'count': most}),
            remedy: const TravelRemedy(),
            place: it.$2,
          ),
        );
      }
    }
    into.addAll(near.map(((DocumentReading, Vector3, double) it) => it.$1));
  }

  void _panel(
    DocumentReading reading,
    RuntimePanelDefinition board,
    (Vector3, double)? at,
  ) {
    if (at case (final Vector3 place, final double far)
        when _away(reading, place, far, board.visibility.viewRange)) {
      return;
    }
    final Sighting? refused = _refused(
      reading,
      show: board.show,
      place: at?.$1,
    );
    _put(
      refused ??
          Sighting.shown(
            reading,
            place: at?.$1,
            reason: at == null
                ? huiText('Follows {name}', <String, Object?>{
                    'name': view.viewer.name,
                  })
                : null,
          ),
    );
    if (refused != null) return;
    panels.add(reading);
    _onPanels.putIfAbsent(board.rootMenuId, () => (reading, at?.$1));
  }

  // --- the screen ---------------------------------------------------------------

  void _screen() {
    sidebar = _strongest(
      documents.readingsOf<GlossScoreboardDoc>(),
      (DocumentReading it) => _Claim.of(it),
    );
    final List<DocumentReading> surfaces = <DocumentReading>[];
    for (final DocumentReading it in documents.readingsOf<GlossSurfaceDoc>()) {
      final GlossSurfaceDoc surface = it.model! as GlossSurfaceDoc;
      if (surface.extras['automatic'] != false) {
        surfaces.add(it);
        continue;
      }
      final String causes = <String>{
        for (final GlossSurfaceSubscription event
            in surface.on ?? const <GlossSurfaceSubscription>[])
          SurfaceSpec.eventNames[event.trigger]?.text ?? event.trigger ?? '',
      }.join(', ');
      // Both conditions have to hold for a trigger (`SurfaceService`).
      final Sighting? refused = causes.isEmpty
          ? null
          : _refused(it, when: surface.select.when);
      _put(
        refused ??
            Sighting(
              it,
              SightState.waits,
              causes.isEmpty
                  ? huiText('By a surface action')
                  : huiText('Waits for {event}', <String, Object?>{
                      'event': causes,
                    }),
              remedy: const ActRemedy(WorldAct.run),
            ),
      );
    }
    Iterable<DocumentReading> ofKind(String kind) => surfaces.where(
      (DocumentReading it) =>
          (it.model! as GlossSurfaceDoc).resolvedSurface == kind,
    );
    title = _strongest(ofKind(glossSurfaceKindTitle), _Claim.of);
    actionBar = _strongest(ofKind(glossSurfaceKindActionbar), _Claim.of);
    _bars(ofKind(glossSurfaceKindBossbar));

    connections = documents.readingsOf<GlossConnectionsDoc>().firstOrNull;
    if (connections case final DocumentReading it) {
      _put(
        _refused(it, show: it.json['show']) ??
            Sighting(
              it,
              SightState.waits,
              huiText('On a join'),
              remedy: const ActRemedy(WorldAct.join),
            ),
      );
    }
    motd = documents.readingsOf<GlossMotdDoc>().firstOrNull;
    if (motd case final DocumentReading it) {
      _put(
        Sighting(
          it,
          SightState.waits,
          huiText('In the server list'),
          remedy: const ActRemedy(WorldAct.open),
        ),
      );
    }
    tablist = documents.readingsOf<GlossTablistDoc>().firstOrNull;
    if (tablist case final DocumentReading it) {
      final Sighting? refused = _refused(it, show: it.json['show']);
      _put(
        refused ??
            Sighting(
              it,
              SightState.waits,
              huiText('While Tab is held'),
              remedy: const ActRemedy(WorldAct.tab),
            ),
      );
      if (refused != null) tablist = null;
    }
    _channels();
  }

  /// The winner of [candidates]. Every other one says what is before it.
  DocumentReading? _strongest(
    Iterable<DocumentReading> candidates,
    _Claim Function(DocumentReading it) claimOf,
  ) {
    final Map<DocumentReading, _Claim> able = <DocumentReading, _Claim>{};
    for (final DocumentReading it in candidates) {
      final _Claim claim = claimOf(it);
      if (_refused(
            it,
            show: claim.show,
            when: claim.when,
            permission: claim.permission,
          )
          case final Sighting refused) {
        _put(refused);
      } else {
        able[it] = claim;
      }
    }
    final DocumentReading? wins = _first(able);
    for (final DocumentReading it in able.keys) {
      _put(it == wins ? Sighting.shown(it) : _behind(it, wins!, able));
    }
    return wins;
  }

  static DocumentReading? _first(Map<DocumentReading, _Claim> able) =>
      strongest<DocumentReading>(
        able.keys,
        priority: (DocumentReading it) => able[it]!.priority,
        id: (DocumentReading it) => it.runtimeId,
        holds: (DocumentReading _) => true,
      );

  static Sighting _behind(
    DocumentReading it,
    DocumentReading wins,
    Map<DocumentReading, _Claim> claims,
  ) => Sighting(
    it,
    SightState.hidden,
    huiText(
      claims[it]!.priority == claims[wins]!.priority
          ? 'Same priority as {name}'
          : 'Lower priority than {name}',
      <String, Object?>{'name': wins.runtimeId},
    ),
  );

  void _bars(Iterable<DocumentReading> bars) {
    final Map<String, List<DocumentReading>> groups =
        <String, List<DocumentReading>>{};
    for (final DocumentReading it in bars) {
      (groups[_groupOf(it)] ??= <DocumentReading>[]).add(it);
    }
    for (final MapEntry<String, List<DocumentReading>> group
        in groups.entries) {
      final DocumentReading? wins = _strongest(group.value, _Claim.of);
      if (wins == null) continue;
      if (view.heldBars.contains(group.key)) {
        _put(
          Sighting(wins, SightState.hidden, huiText('Another boss bar shows')),
        );
      } else if (bossBars.length >= ConfigDefaults.bossBars) {
        _put(
          Sighting(
            wins,
            SightState.hidden,
            huiText('Only {count} at once', const <String, Object?>{
              'count': ConfigDefaults.bossBars,
            }),
          ),
        );
      } else {
        bossBars.add(wins);
      }
    }
  }

  static String _groupOf(DocumentReading bar) =>
      (bar.model! as GlossSurfaceDoc).extras['group'] as String? ?? 'main';

  void _channels() {
    final Map<String, GlossChannelDoc> known = documents.of<GlossChannelDoc>();
    final String? active = activeChannel(known, _viewer, chosen: view.writesIn);
    channel = documents.named<GlossChannelDoc>(active);
    for (final DocumentReading it in documents.readingsOf<GlossChannelDoc>()) {
      if (it.runtimeId == active) {
        _put(Sighting.shown(it, remedy: const ActRemedy(WorldAct.say)));
        continue;
      }
      final GlossChannelDoc doc = known[it.runtimeId]!;
      _put(
        _refused(it, show: doc.show, permission: doc.channel.permission) ??
            Sighting(
              it,
              SightState.waits,
              huiText('You write in {name}', <String, Object?>{'name': active}),
              remedy: const ActRemedy(WorldAct.write),
            ),
      );
    }
  }

  // --- what comes by a press or stands in texts ---------------------------------------

  Sighting _onPanel(DocumentReading menu) {
    final (DocumentReading panel, Vector3? place) = _onPanels[menu.runtimeId]!;
    return Sighting.shown(
      menu,
      place: place,
      reason: huiText('On the panel {name}', <String, Object?>{
        'name': panel.runtimeId,
      }),
    );
  }

  void _rest() {
    for (final DocumentReading it in documents.all) {
      if (_byId.containsKey(it.id)) continue;
      final Object? model = it.model;
      _put(switch (model) {
        HuiMenu() when _onPanels.containsKey(it.runtimeId) => _onPanel(it),
        HuiMenu() || GlossInventoryDoc() =>
          _refused(it, show: it.json['show'] ?? true) ??
              Sighting(
                it,
                SightState.waits,
                huiText('Opens by a command'),
                remedy: const ActRemedy(WorldAct.open),
              ),
        final GlossBehaviorDoc doc when !doc.enabled => _switchedOff(it),
        final GlossBehaviorDoc doc => _behavior(it, doc),
        WorkspacePanelData() => Sighting(
          it,
          SightState.hidden,
          huiText('No world panel'),
        ),
        _ => Sighting(it, SightState.waits, huiText('Used in texts')),
      });
    }
  }

  static Sighting _behavior(DocumentReading it, GlossBehaviorDoc doc) {
    final Set<String> causes = <String>{
      for (final GlossBehaviorEntry entry in doc.on)
        TriggerKind.named(entry.trigger)?.label.text ?? entry.trigger,
    };
    return Sighting(
      it,
      SightState.waits,
      causes.isEmpty
          ? huiText('Nothing starts it')
          : huiText('Runs on {event}', <String, Object?>{
              'event': causes.join(', '),
            }),
      remedy: causes.isEmpty ? null : const ActRemedy(WorldAct.run),
    );
  }
}

/// What a document asks for before somebody gets it.
final class _Claim {
  const _Claim(this.show, this.when, this.permission, this.priority);

  factory _Claim.of(DocumentReading reading) {
    final Map<String, Object?> json = reading.json;
    final Map<String, Object?> select = switch (json['select']) {
      final Map<String, Object?> select => select,
      _ => const <String, Object?>{},
    };
    return _Claim(
      json['show'],
      select['when'] ?? true,
      select['permission'] as String? ?? '',
      (select['priority'] as num? ?? 0).toInt(),
    );
  }

  final Object? show, when;
  final String permission;
  final int priority;
}
