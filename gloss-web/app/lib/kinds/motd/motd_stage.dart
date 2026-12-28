import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../logic/gloss_show.dart';
import '../../logic/gloss_text.dart';
import '../../logic/mc_text.dart';
import '../../logic/motd_preview.dart';
import '../../model/gloss_motd.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../session/editor_session.dart';
import '../../stage/hud/hud_stage.dart';
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/hud_text.dart';
import '../../stage/hud/hud_view.dart';
import '../../stage/hud/parts/dialog.dart';
import '../../stage/hud/parts/pause_menu.dart';
import '../../stage/hud/parts/server_list.dart';
import '../../stage/hud/parts/window.dart';
import '../../state/editor_store.dart' show StoreOpenDocument;
import '../../state/notifier.dart';
import '../scoreboard/game_text.dart';
import '../tablist/tablist_players.dart';
import 'motd_links.dart';
import 'motd_ping.dart';

/// The server in the list of the game, and its links in the pause menu.
class MotdStage extends StatelessWidget {
  const MotdStage(this.context, {super.key});

  final PropertyContext context;

  EditorSession get _session => context.session;
  MotdPing get _ping => MotdPing.of(_session);

  @override
  Widget build(BuildContext context) => HudStage(
    part: this.context,
    label: huiText('Server list entry in game'),
    crosshair: false,
    on: <Listenable>[_ping],
    draw: _draw,
    onPress: _press,
    onScroll: _scroll,
  );

  static const Object _back = 'back';

  void _press(HudPress press) {
    switch (press.id) {
      case HudServerList.server:
        _ping.refresh(_session.playback.ms);
      case HudServerList.count:
        _ping.tell();
      case HudServerList.join:
        _ping.screen = MotdScreen.pause;
      case HudPauseMenu.serverLinks:
        _ping.screen = MotdScreen.links;
      case HudPauseMenu.leave:
        _ping.screen = MotdScreen.list;
      case _back:
        _ping.screen = MotdScreen.pause;
      case final PartRef link:
        _session.editPart(link);
    }
  }

  void _scroll(HudPress press, double way) =>
      _ping.scroll(way.round(), _dialog?.scrollsOn(press.sheet) ?? 0);

  HudDialog? get _dialog => _shown is HudDialog ? _shown as HudDialog : null;
  HudWindow? get _shown => _windows[_ping];
  static final Expando<HudWindow> _windows = Expando<HudWindow>();

  HudDrawing _draw(GameText stage) {
    final GlossMotdDoc? document = stage.store.motdDoc;
    if (document == null) return HudDrawing.unreadable;
    if (document.entries.isEmpty) {
      return HudDrawing.none(
        huiText('No entries. Gloss would reject this file.'),
      );
    }
    final PartRef part = context.part;
    final MotdPing ping = _ping
      ..show(
        context.workspace.workspace.activeId ?? '',
        part.group == 'entries' ? part.key : null,
      )
      ..open(part);
    final GameText text = GameText(context, MotdRequest.timeOf(_session));
    final bool simulated = MotdRequest.isOn(_session);
    final MotdPreviewResult? answer = simulated
        ? MotdRequest.answer(document, _session)
        : null;
    if (simulated && answer == null) {
      return HudDrawing.hidden(MotdRequest.cannotAnswer);
    }
    final int open = (int.tryParse(ping.entry ?? '') ?? 0).clamp(
      0,
      document.entries.length - 1,
    );
    final int? chosen = answer == null ? open : answer.selectedIndex;
    final GlossMotdEntry? entry = chosen == null
        ? null
        : document.entries[chosen];
    final bool answers =
        simulated ||
        _shows(document.extras['show'], text) && _shows(entry?.show, text);
    final List<GlossMotdLink> links =
        answer?.links ??
        document.enabledLinks(_shows(document.extras['show'], text));
    final HudWindow window = switch (ping.screen) {
      MotdScreen.pause => HudPauseMenu(links: links.isNotEmpty),
      MotdScreen.links => _links(links, stage),
      MotdScreen.list => _list(
        document,
        answers ? entry : null,
        text,
        stage,
        answer,
      ),
    };
    _windows[ping] = window;
    final HudState state = HudState(window: window);
    return HudDrawing(
      (double _) => state,
      caption: ping.screen == MotdScreen.list
          ? _caption(document, open, answer, answers)
          : const <String?>[],
    );
  }

  /// Nobody is known yet when a client asks.
  bool _shows(Object? show, GameText text) => glossShowMatches(
    show ?? true,
    scope: text.person,
    nowMs: text.ms,
    viewerAware: false,
  );

  List<String?> _caption(
    GlossMotdDoc document,
    int open,
    MotdPreviewResult? answer,
    bool answers,
  ) {
    if (answer != null) {
      return <String?>[
        if (answer.selectedIndex case final int index)
          huiText(
            'Selected entry {index}; eligible responses: {count}.',
            <String, Object?>{
              'index': index + 1,
              'count': answer.eligible.length,
            },
          )
        else
          huiText('No eligible response; the original ping is retained.'),
      ];
    }
    final int lines = document.entries[open].lines.length;
    return <String?>[
      if (document.entries.length > 1)
        huiText('Entry {number}', <String, Object?>{'number': open + 1}),
      if (!answers) huiText('The show condition is false for this sample.'),
      if (lines > glossMotdMaxLinesPerEntry)
        huiPlural(
          'motd.readout.excess-lines',
          lines,
          oneEnglish: 'entry has {count} line; Gloss rejects past {maximum}',
          otherEnglish: 'entry has {count} lines; Gloss rejects past {maximum}',
          arguments: <String, Object?>{'maximum': glossMotdMaxLinesPerEntry},
        ),
    ];
  }

  /// The menu asks the server once for each link, in the order of the file.
  HudDialog _links(List<GlossMotdLink> links, GameText text) => HudDialog(
    HudLine.plain(huiText('Server Links')),
    scroll: _ping.scrolled,
    body: <HudControl>[
      HudGrid(<HudButton>[
        for (final (int at, GlossMotdLink link) in links.indexed)
          HudButton(
            switch (link.type?.trim() ?? '') {
              '' => HudLine.of(text.line(link.label ?? '')),
              final String type => HudLine.plain(linkName(type, '')),
            },
            width: 310,
            id: PartRef('links', '$at'),
          ),
      ], columns: 1),
    ],
    buttons: <HudButton>[
      HudButton(HudLine.plain(huiText('Back')), width: 200, id: _back),
    ],
  );

  HudServerList _list(
    GlossMotdDoc document,
    GlossMotdEntry? entry,
    GameText text,
    GameText stage,
    MotdPreviewResult? answer,
  ) {
    final int online = _session.sample.online;
    final int maximum = _session.sample.maxOnline;
    final MotdPreviewPlatform platform = MotdRequest.platformOf(_session);
    final GlossTextExpressionSamples counts = motdExpressionSamples(
      online,
      maximum,
    );
    HudLine line(String raw, {int color = mcMotdTextColor}) => HudLine.of(
      text.line(raw, viewerAware: false, color: color, samples: counts),
    );
    final String? icon =
        answer?.icon ??
        (entry == null ? null : document.iconsFor(entry).firstOrNull);
    final int ping = _session.sample.ping;
    // A client opens a connection, asks, and measures the way once more.
    final int? sent = _ping.sent;
    final bool asks =
        sent != null &&
        stage.ms >= sent &&
        stage.ms < sent + math.max(200, ping * 4);
    if (asks) stage.settles = true;
    final String count = glossMotdPlayerCount(
      entry,
      animations: text.store.workspaceAnimations,
      emoji: text.store.workspaceEmoji,
      nowMs: text.ms,
      realOnline: online,
      realMaximum: maximum,
      platform: platform,
    );
    return HudServerList(
      HudServer(
        HudLine.plain(huiText('My Server')),
        icon: icon == null
            ? null
            : context.workspace.images.byPath(icon)?.dataUri,
        // Both lines are one text, so a colour of the first goes on in the
        // second.
        text: entry == null
            ? HudLine.plain('A Minecraft Server', color: mcMotdTextColor)
            : line(entry.lines.take(glossMotdMaxLinesPerEntry).join('\n')),
        count: count,
        ping: ping,
        version: MotdRequest.isOther(_session)
            ? line(switch (entry?.version?.trim() ?? '') {
                '' => 'Paper 26.4.1',
                final String version => version,
              }, color: 0xFF5555)
            : null,
        sample: _listed(<HudLine>[
          for (final String each in glossMotdSampleLines(
            entry,
            original: <String>[
              for (final TabPlayer player in TabPlayer.sorted(
                null,
                _session.sample,
              ).where((TabPlayer it) => !it.npc).take(math.min(online, 12)))
                player.name,
            ],
            platform: platform,
          ))
            line(each, color: mcDefaultTextColor),
        ], count),
      ),
      asks: asks,
      told: _ping.told,
    );
  }

  /// `ServerStatusPinger`: the client counts who is missing in the list.
  static List<HudLine> _listed(List<HudLine> lines, String count) {
    final int more = (int.tryParse(count.split('/').first) ?? 0) - lines.length;
    return lines.isEmpty || more <= 0
        ? lines
        : <HudLine>[
            ...lines,
            HudLine.plain(
              huiText('... and {count} more ...', <String, Object?>{
                'count': more,
              }),
            ),
          ];
  }
}
