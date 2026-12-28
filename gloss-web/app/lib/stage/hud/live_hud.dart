import '../../l10n/hui_localizations.dart';
import '../../logic/number_value.dart' show formatNumber;
import '../../logic/surface_line.dart';
import '../../logic/world/config_defaults.dart';
import '../../state/notifier.dart';
import 'hud_state.dart';
import 'hud_text.dart';
import 'parts/boss_bars.dart';
import 'parts/chat.dart';
import 'parts/messages.dart';
import 'screens/screen_run.dart' show HudReader;
import 'stage_event.dart';

/// What happened on the player's screen and has not ended yet: lines in chat,
/// a title, texts over the hotbar, boss bars. Times are ticks of the server
/// clock (`Playback.ticks`), so everything stands while that one stands, and an
/// earlier moment shows what was there.
///
/// ```dart
/// hud.answer(const MessageEvent('&aSaved'), playback.ticks);
/// final HudState now = hud.over(standing, playback.ticks);
/// ```
final class LiveHud extends ChangeNotifier {
  LiveHud(this.read);

  /// Gloss writes a text once, when it sends it.
  final HudReader read;

  /// The client keeps 100 lines.
  static const int _lines = 100;

  final List<_Said> _chat = <_Said>[];
  final Map<String, _Text> _texts = <String, _Text>{};
  final Map<String, _Bar> _boss = <String, _Bar>{};
  _Title? _title;
  _Heard? _sound;

  void answer(StageEvent event, double tick) {
    switch (event) {
      case MessageEvent(:final String text):
        return say(read(text), tick);
      case CommandEvent(:final String command):
        return _name(command.startsWith('/') ? command : '/$command', tick);
      case TeleportEvent(
        :final String world,
        :final double x,
        :final double y,
        :final double z,
      ):
        return _name(
          '${huiText('teleport')} $world '
          '${formatNumber(x)} ${formatNumber(y)} ${formatNumber(z)}',
          tick,
        );
      case ConnectEvent(:final String server):
        return _name('${huiText('connect')} $server', tick);
      case final TitleEvent event:
        final _Title? shown = _title;
        // Two titles never share the screen: the higher one keeps it.
        if (shown != null &&
            shown.event.priority > event.priority &&
            tick < shown.since + shown.event.ticks) {
          return;
        }
        _title = _Title(
          event,
          read(event.title),
          event.subtitle == null ? null : read(event.subtitle!),
          tick,
        );
      case final ActionBarEvent event:
        final _Text? before = _texts.remove(event.purpose);
        _texts[event.purpose] = _Text(
          event,
          read(event.text),
          before != null && before.lives(tick) ? before.since : tick,
          tick + event.ticks,
        );
      case final BossBarEvent event when event.ticks == 0:
        _boss.remove(event.id);
      case final BossBarEvent event:
        final _Bar? before = _boss[event.id];
        _boss[event.id] = _Bar(
          event,
          read(event.title),
          before != null && before.lives(tick) ? before.at(tick) : null,
          tick,
        );
      case SoundEvent(:final String sound):
        _sound = _Heard(sound, tick);
      case BookEvent() ||
          PromptEvent() ||
          DialogEvent() ||
          InventoryEvent() ||
          NavigateEvent() ||
          CloseEvent() ||
          SurfaceEvent() ||
          WorldEvent():
        // The one who shows windows or the world, or knows the workspace,
        // answers these.
        return;
    }
    notifyListeners();
  }

  /// Tells of what only a server does.
  void _name(String deed, double tick) =>
      say(HudLine.plain(deed, color: 0xAAAAAA), tick);

  /// A line that is already written.
  void say(HudLine line, double tick) {
    _chat.add(_Said(line, tick));
    if (_chat.length > _lines) _chat.removeAt(0);
    notifyListeners();
  }

  void clear() {
    _chat.clear();
    _texts.clear();
    _boss.clear();
    _title = null;
    _sound = null;
    notifyListeners();
  }

  /// The lines that have been sent until [tick], the oldest one first.
  List<HudChatLine> chatAt(double tick) => <HudChatLine>[
    for (final _Said said in _chat)
      if (tick >= said.since) HudChatLine(said.line, age: tick - said.since),
  ];

  /// The name of a sound that was played less than two seconds ago.
  String? soundAt(double tick) => switch (_sound) {
    final _Heard heard when tick >= heard.since && tick < heard.since + 40 =>
      heard.sound,
    _ => null,
  };

  /// The text of what was sent together with [more], as one line.
  HudActionBar? actionBarAt(
    double tick, [
    List<SurfaceSegment<HudLine>> more = const <SurfaceSegment<HudLine>>[],
  ]) => composeActionBar(<SurfaceSegment<HudLine>>[
    ...more,
    for (final _Text text in _texts.values)
      if (text.lives(tick))
        SurfaceSegment<HudLine>(
          text.line,
          letters: text.line.plain.length,
          slots: text.event.slots,
          priority: text.event.priority,
          since: text.since.floor(),
          owner: text.event.purpose,
        ),
  ]);

  static HudActionBar? composeActionBar(
    List<SurfaceSegment<HudLine>> segments,
  ) {
    final List<SurfaceSegment<HudLine>> line = composeSurfaceLine(segments);
    if (line.isEmpty) return null;
    HudLine all = line.first.value;
    for (final SurfaceSegment<HudLine> next in line.skip(1)) {
      all = all
          .followedBy(HudLine.plain(surfaceSeparator))
          .followedBy(next.value);
    }
    return HudActionBar(all);
  }

  HudTitle? titleAt(double tick) => switch (_title) {
    final _Title title when tick >= title.since => title.at(tick),
    _ => null,
  };

  List<HudBossBar> bossBarsAt(double tick) => <HudBossBar>[
    for (final _Bar bar in _boss.values)
      if (bar.lives(tick))
        HudBossBar(
          bar.name,
          bar.at(tick),
          goal: bar.event.progress,
          color: bar.event.color,
          notches: bar.event.notches,
          priority: bar.event.priority,
          flags: bar.event.flags,
        ),
  ];

  /// The bars that the player sees when [standing] are always there.
  List<HudBossBar> bossBarsOver(List<HudBossBar> standing, double tick) =>
      _strongest(<HudBossBar>[...standing, ...bossBarsAt(tick)]);

  /// What happened, over what [standing] shows all the time.
  HudState over(
    HudState standing,
    double tick, {
    List<SurfaceSegment<HudLine>> actionBars =
        const <SurfaceSegment<HudLine>>[],
  }) {
    final List<HudChatLine> said = chatAt(tick);
    return standing.copyWith(
      title: titleAt(tick),
      actionBar: actionBarAt(tick, actionBars),
      bossBars: bossBarsOver(standing.bossBars, tick),
      chat: switch (standing.chat) {
        final HudChat chat when said.isEmpty => chat,
        final HudChat chat => chat.holding(<HudChatLine>[
          ...chat.lines,
          ...said,
        ]),
        null => said.isEmpty ? null : HudChat(said),
      },
    );
  }

  /// `HudBossBarLane`: the ones with the highest priority, the older first, each
  /// where it stands.
  static List<HudBossBar> _strongest(List<HudBossBar> bars) {
    while (bars.length > ConfigDefaults.bossBars) {
      int least = 0;
      for (int i = 1; i < bars.length; i++) {
        if (bars[i].priority <= bars[least].priority) least = i;
      }
      bars.removeAt(least);
    }
    return bars;
  }

  /// Whether something still comes or goes after [tick].
  bool movesAt(double tick) =>
      _chat.any((_Said said) => tick < said.since + HudChat.ticks) ||
      _texts.values.any((_Text text) => tick < text.until) ||
      _boss.values.any((_Bar bar) => tick < bar.until) ||
      soundAt(tick) != null ||
      _title != null && tick < _title!.since + _title!.event.ticks;
}

final class _Said {
  const _Said(this.line, this.since);

  final HudLine line;
  final double since;
}

final class _Heard {
  const _Heard(this.sound, this.since);

  final String sound;
  final double since;
}

final class _Title {
  const _Title(this.event, this.title, this.subtitle, this.since);

  final TitleEvent event;
  final HudLine title;
  final HudLine? subtitle;
  final double since;

  HudTitle? at(double tick) {
    final double alpha = HudTitle.alphaFor(
      tick - since,
      event.fadeIn,
      event.stay,
      event.fadeOut,
    );
    return alpha <= 0
        ? null
        : HudTitle(title, subtitle: subtitle, alpha: alpha);
  }
}

final class _Text {
  const _Text(this.event, this.line, this.since, this.until);

  final ActionBarEvent event;
  final HudLine line;
  final double since, until;

  /// Gloss clears the line at its end, so the client never fades it.
  bool lives(double tick) => tick >= since && tick < until;
}

final class _Bar {
  const _Bar(this.event, this.name, this.from, this.since);

  final BossBarEvent event;
  final HudLine name;

  /// The value before, or null for a bar that comes with its own.
  final double? from;
  final double since;

  double get until => since + event.ticks;
  bool lives(double tick) => tick >= since && tick < until;
  double at(double tick) => HudBossBar.moved(
    from ?? event.progress,
    event.progress,
    (tick - since) * 50,
  );
}
