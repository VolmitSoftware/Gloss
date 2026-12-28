import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart' show Widget;
import 'package:block_stage/block_stage.dart' show Eye, Vector3;

import '../config/showcase_flavor.dart' show ShowcaseDrop;
import '../kinds/inventory/chest_run.dart';
import '../kinds/marker/marker_things.dart';
import '../kinds/scoreboard/sidebar.dart';
import '../kinds/surface/surface_shot.dart';
import '../kinds/tablist/tab.dart';
import '../kinds/tablist/tablist_players.dart';
import '../kinds/waypoint/waypoint_dots.dart';
import '../l10n/hui_localizations.dart';
import '../logic/surface_line.dart';
import '../logic/waypoint_dot.dart';
import '../logic/world/waypoints.dart';
import '../mc/scene/mc_math.dart';
import '../model/model.dart';
import '../stage/hud/chat_room.dart';
import '../stage/hud/hud_mark.dart';
import '../stage/hud/hud_state.dart';
import '../stage/hud/hud_text.dart';
import '../stage/hud/parts/boss_bars.dart';
import '../stage/hud/parts/chat.dart';
import '../stage/hud/parts/hotbar.dart';
import '../stage/hud/parts/item.dart';
import '../stage/hud/parts/messages.dart';
import '../stage/hud/parts/sidebar.dart';
import '../stage/hud/parts/tab_list.dart';
import '../stage/hud/parts/window.dart';
import '../stage/hud/screens/screen_run.dart';
import '../stage/sample.dart';
import '../stage/world_controller.dart';
import '../state/document_reading.dart';
import 'world_run.dart';
import 'world_things.dart';

/// A slot of the hotbar, for presses.
final class HotbarSlot {
  const HotbarSlot(this.at);

  final int at;

  @override
  bool operator ==(Object other) => other is HotbarSlot && other.at == at;

  @override
  int get hashCode => at.hashCode;
}

/// What a finger presses instead of a key.
enum TouchKey {
  players,
  chat;

  String get label => switch (this) {
    TouchKey.players => huiText('Players'),
    TouchKey.chat => huiText('Chat'),
  };
}

/// What the player has before his eyes: everything that the documents put on
/// his screen, his hotbar, and what he has open.
final class WorldHud {
  WorldHud(this._run, this._world, this._things, this._room);

  final WorldRun _run;
  final WorldController _world;
  final WorldThings _things;
  final ChatRoom<String> _room;

  /// Whether fingers need something to press for what are keys elsewhere.
  bool isTouched = false;

  /// What lies where, and the pixels of the page for one of the game.
  HudSheet? sheet;
  double gui = 2;

  /// What the player was told of waypoints.
  List<SeenWaypoint> _known = const <SeenWaypoint>[];

  /// Hangs over the rest while the pointer is not in the world.
  HudWindow? get window => _window;
  HudWindow? _window;

  ScreenRun get screens => switch (_run.chest) {
    final ChestRun chest when chest.screens.isOpen => chest.screens,
    _ => _run.screens,
  };

  /// Whether the pointer belongs to the screen and not to the world.
  bool get takesPointer =>
      _room.open || screens.isOpen || (_run.chest?.isOpen ?? false);

  /// Where the player points on his screen, in pixels of the page.
  HudSpot? spotAt(double x, double y) => sheet?.at(x / gui, y / gui);

  /// Boxes over the screen, such as the field of the chat.
  List<Widget> over(HudSheet sheet, double gui) {
    this
      ..sheet = sheet
      ..gui = gui;
    return <Widget>[
      if (screens.isOpen) ...screens.over(sheet, gui),
      if (_room.open) ..._room.field(sheet, gui),
    ];
  }

  /// The commands of the workspace that begin with what is typed.
  List<String> get suggestions {
    final String typed = _room.typed?.text ?? '';
    if (!typed.startsWith('/')) return const <String>[];
    return _run.commands
        .where((String it) => it != typed && it.startsWith(typed))
        .toList(growable: false)
      ..sort();
  }

  int get _finger => (44 / gui).ceil();

  HudState get now {
    if (!_run.isJoined) return const HudState();
    final double tick = _run.now;
    HudState shown = _run.live.over(
      HudState(
        behind: <HudPart>[
          if (_world.asPlayer &&
              _run.viewer.gameMode != SampleGameMode.spectator)
            _Slots(finger: isTouched ? _finger : 0),
          if (isTouched) _Keys(_run.sight.bossBars.length, _finger),
        ],
        hotbar: _world.asPlayer ? _hotbar : null,
        sidebar: _sidebar,
        bossBars: _bossBars,
        tab: _run.showsTab ? _tab : null,
        chat: _room.open
            ? HudChat(
                const <HudChatLine>[],
                typed: _room.typed,
                tips: _run.talk.tips,
                suggestions: suggestions,
              )
            : null,
      ),
      tick,
      actionBars: _actionBars,
    );
    shown = _named(shown);
    _window = null;
    if (_run.chest case final ChestRun chest when chest.isOpen) {
      if (_run.documents.all.firstOrNull case final DocumentReading any) {
        _window = chest.windowFor(_run.textOf(any));
        shown = shown.copyWith(window: _window);
      }
    }
    return screens.on(shown);
  }

  /// What was sent belongs to the document that it came from.
  HudState _named(HudState shown) {
    SpotOf? of(String slot) => switch (_run.sentTo(slot)) {
      final String id => SpotOf(id),
      null => null,
    };
    final SpotOf? title = of(glossSurfaceKindTitle);
    final SpotOf? words = of(glossSurfaceKindActionbar);
    return shown.copyWith(
      title: switch (shown.title) {
        final HudTitle it when title != null => HudTitle(
          it.title,
          subtitle: it.subtitle,
          alpha: it.alpha,
          id: title,
        ),
        _ => null,
      },
      actionBar: switch (shown.actionBar) {
        final HudActionBar it when words != null => HudActionBar(
          HudLine(<HudRun>[
            for (final HudRun run in it.line.runs)
              run.tag == null ? run.tagged(words) : run,
          ]),
          alpha: it.alpha,
        ),
        _ => null,
      },
    );
  }

  // --- what always stands there ----------------------------------------------------

  HudSidebar? get _sidebar => switch (_run.sight.sidebar) {
    final DocumentReading it => sidebarOf(
      it.model! as GlossScoreboardDoc,
      _run.textOf(it),
      id: SpotOf(it.id),
    ),
    null => null,
  };

  /// The bars over the screen, with those that were sent.
  List<HudBossBar> get bossBars => _run.live.bossBarsOver(_bossBars, _run.now);

  List<HudBossBar> get _bossBars => <HudBossBar>[
    for (final DocumentReading it in _run.sight.bossBars)
      bossBarOf(
        surfaceShown(it.model! as GlossSurfaceDoc, _run.textOf(it)),
        _run.textOf(it),
        id: SpotOf(it.id),
      ),
  ];

  List<SurfaceSegment<HudLine>> get _actionBars => <SurfaceSegment<HudLine>>[
    if (_run.sight.actionBar case final DocumentReading it
        when !_run.isHeld(glossSurfaceKindActionbar))
      actionBarOf(
        surfaceShown(it.model! as GlossSurfaceDoc, _run.textOf(it)),
        _run.textOf(it),
        id: SpotOf(it.id),
      ),
  ];

  HudTab get _tab =>
      switch (_run.sight.tablist) {
        final DocumentReading it => tabOf(
          it.model! as GlossTablistDoc,
          _run.textOf(it),
          id: SpotOf(it.id),
        ),
        null => null,
      } ??
      TabPlayer.plain(_run.viewer);

  // --- the hotbar --------------------------------------------------------------------

  HudHotbar? get _hotbar {
    final Sample sample = _run.viewer;
    final List<HudDot> dots = _dots();
    final List<HudDot>? shown = dots.isEmpty ? null : dots;
    if (sample.gameMode == SampleGameMode.spectator) {
      return shown == null
          ? null
          : HudHotbar(survives: false, holds: false, dots: shown);
    }
    return HudHotbar(
      health: sample.health,
      maxHealth: sample.maxHealth,
      level: sample.level,
      experience: .62,
      survives: sample.gameMode != SampleGameMode.creative,
      items: <HudItem?>[
        for (final ShowcaseDrop? stack in _run.items.hotbar)
          stack == null
              ? null
              : HudItem(
                  stack.material,
                  picture: _run.session.catalogs.textureFor(stack.material),
                  count: stack.amount,
                ),
      ],
      selected: _run.items.slot,
      dots: shown,
    );
  }

  static McVec3 _of(Vector3 at) => McVec3(at.x, at.y, at.z);

  List<HudDot> _dots() {
    final Eye eye = _world.eye;
    final McVec3 eyes = _of(eye.place);
    final Map<String, DocumentReading> told = <String, DocumentReading>{};
    final List<SeenWaypoint> next = <SeenWaypoint>[
      for (final DocumentReading it in _run.sight.waypoints)
        if (_run.sight[it.id]?.place case final Vector3 place)
          _tell(
            told,
            it,
            seenWaypoint(
              it.model! as GlossWaypointDoc,
              _run.contextOf(it),
              id: it.id,
              place: _of(place),
              eye: eyes,
            ),
          ),
      for (final DocumentReading it in _run.sight.markers)
        if (_things.markers[it.id] case final MarkerPicture marker
            when marker.doc.waypoint && marker.isInRange)
          _tell(told, it, marker.seenFrom(eyes)),
    ];
    _known = waypointChanges(_known, next).$2;
    return <HudDot>[
      for (final SeenWaypoint seen in _known)
        if (told[seen.id] case final DocumentReading it)
          switch (it.model) {
            final GlossWaypointDoc doc => waypointDot(
              doc,
              seen,
              eye,
              _run.contextOf(it),
              id: SpotOf(it.id),
              label: it.runtimeId,
            ),
            _ => _plain(waypointWay(seen, eye), seen, it),
          },
    ];
  }

  static SeenWaypoint _tell(
    Map<String, DocumentReading> told,
    DocumentReading reading,
    SeenWaypoint seen,
  ) {
    told[seen.id] = reading;
    return seen;
  }

  static HudDot _plain(
    WaypointDot way,
    SeenWaypoint seen,
    DocumentReading reading,
  ) => HudDot(
    way.angle,
    sprite: WaypointLook.plain.spriteAt(way.distance),
    color: seen.color,
    pitch: way.pitch,
    id: SpotOf(reading.id),
    label: reading.runtimeId,
  );
}

/// Takes the presses on the slots of the hotbar.
final class _Slots implements HudPart {
  const _Slots({required this.finger});

  /// What a finger needs in pixels of the screen, 0 without one.
  final int finger;

  @override
  void lay(HudSheet sheet) {
    final int left = sheet.middle - 91;
    final int height = math.max(22, finger);
    final int beside = math.min(math.max(0, finger - 20), left);
    for (int at = 0; at < 9; at++) {
      final int before = at == 0 ? beside : 0;
      sheet.spot(
        HotbarSlot(at),
        left + 1 + at * 20 - before,
        sheet.height - height,
        20 + before + (at == 8 ? beside : 0),
        height,
      );
    }
  }

  @override
  Iterable<String> get spoken => const <String>[];
}

/// The player list and the chat for whoever has no keys.
final class _Keys implements HudPart {
  const _Keys(this.bars, this.finger);

  /// Boss bars that stand over them.
  final int bars;

  /// The least width and height.
  final int finger;

  static const int _gap = 4, _pad = 8;

  @override
  void lay(HudSheet sheet) {
    final List<HudLine> words = <HudLine>[
      for (final TouchKey key in TouchKey.values) HudLine.plain(key.label),
    ];
    final List<int> wide = <int>[
      for (final HudLine word in words)
        math.max(finger, sheet.font.width(word) + _pad * 2),
    ];
    final int across =
        wide.reduce((int a, int b) => a + b) + _gap * (wide.length - 1);
    int left = sheet.middle - across ~/ 2;
    final int top = 4 + math.min(bars, 3) * 19;
    for (final (int at, TouchKey key) in TouchKey.values.indexed) {
      sheet
        ..fill(left, top, wide[at], finger, 0x80000000)
        ..centered(words[at], left + wide[at] ~/ 2, top + (finger - 8) ~/ 2)
        ..spot(key, left, top, wide[at], finger);
      left += wide[at] + _gap;
    }
  }

  @override
  Iterable<String> get spoken => const <String>[];
}
