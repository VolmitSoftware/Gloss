import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../l10n/hui_localizations.dart';
import '../../logic/tablist_skins.dart';
import '../../model/gloss_connections.dart';
import '../../property/property_context.dart';
import '../../session/editor_session.dart';
import '../../stage/hud/hud_stage.dart';
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/hud_text.dart';
import '../../stage/hud/hud_view.dart';
import '../../stage/hud/parts/chat.dart';
import '../../stage/hud/parts/hotbar.dart';
import '../../stage/hud/parts/tab_list.dart';
import '../../state/editor_store.dart' show StoreOpenDocument;
import '../../state/notifier.dart';
import '../inventory/chest_view.dart' show sampleItems;
import '../scoreboard/game_text.dart';
import 'connection_line.dart';
import 'connections_spec.dart' show connectionLookName, connectionName;

/// The chat while people come and go. A press on a name in the list sends
/// that one away or brings him back.
class ConnectionsStage extends StatefulWidget {
  const ConnectionsStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<ConnectionsStage> createState() => _ConnectionsStageState();
}

class _ConnectionsStageState extends State<ConnectionsStage> {
  EditorSession get _session => widget.context.session;
  final _Visits _visits = _Visits();

  @override
  void dispose() => _visits.dispose();

  @override
  Widget build(BuildContext context) => HudStage(
    part: widget.context,
    label: huiText('Connection messages in chat'),
    on: <Listenable>[_visits],
    draw: _draw,
    onPress: _press,
    tools: <WorkTool>[
      WorkTool(
        huiText('New player'),
        icon: ArcaneIcon.userPlus,
        onPressed: () => _visits.comesFirst(_session.playback.ticks),
        priority: 4,
      ),
    ],
  );

  void _press(HudPress press) {
    if (press.id case final String name) {
      _visits.turn(name, _session.playback.ticks);
    }
  }

  HudDrawing _draw(GameText text) {
    final GlossConnectionsDoc? document = text.store.connectionsDoc;
    if (document == null) return HudDrawing.unreadable;
    if (!text.shows(document.extras['show'])) return HudDrawing.notShown;
    final double tick = _session.playback.ticks;
    final List<_Visit> living = _visits.livingAt(tick);
    // The messages of the document stand there while nobody comes or goes.
    final List<_Visit> shown = living.isEmpty
        ? _visits.standing(document)
        : living;
    final List<(double, HudLine)> lines = <(double, HudLine)>[];
    final List<String> looks = <String>[];
    for (final _Visit visit in shown) {
      final (:String? look, :HudLine? line) = _say(document, visit, text);
      if (look != null && !looks.contains(look)) looks.add(look);
      if (line == null) continue;
      lines.add((visit.since, line));
    }
    text.settles = living.isNotEmpty;
    final HudState standing = HudState(
      hotbar: HudHotbar.of(
        _session.sample,
        items: sampleItems(_session.catalogs),
      ),
      tab: HudTab(<HudTabCell>[
        for (final (:String name, :bool here) in <({String name, bool here})>[
          (name: _session.sample.name, here: true),
          ..._visits.people,
        ])
          HudTabCell(
            HudLine.plain(name, color: here ? 0xFFFFFF : 0x808080),
            face: playerSkinOf(name),
            ping: here ? 38 : -1,
            spectates: !here,
            id: name == _session.sample.name ? null : name,
            pressed: name == _session.sample.name ? null : here,
          ),
      ]),
    );
    return HudDrawing(
      (double _) => standing.copyWith(
        chat: HudChat(<HudChatLine>[
          for (final (double since, HudLine line) in lines)
            HudChatLine(
              line,
              age: living.isEmpty ? 0 : _session.playback.ticks - since,
            ),
        ]),
      ),
      caption: looks,
    );
  }

  ({String? look, HudLine? line}) _say(
    GlossConnectionsDoc document,
    _Visit visit,
    GameText text,
  ) {
    final ({HudLine? line, String section, int? look}) said = connectionSaid(
      document,
      visit.event,
      visit.name,
      text,
      openLook: (String key) => _openLook(key, document.section(key)),
    );
    final int? at = said.look;
    if (at == null || at < 0) return (look: null, line: said.line);
    final GlossConnectionsSection section = document.section(said.section);
    final String? look = DrawnLook(
      connectionLookName(section.variants[at].when, at),
      open: _openLook(said.section, section) != null,
    ).caption(any: true);
    return (look: '${connectionName(said.section)}: $look', line: said.line);
  }

  /// The place of the look of [key] that is open in Properties.
  int? _openLook(String key, GlossConnectionsSection message) {
    if (widget.context.part.within?.key != key) return null;
    final int? at = int.tryParse(DrawnLook.openIn(widget.context) ?? '');
    return at == null || at >= message.variants.length ? null : at;
  }
}

/// Somebody came or went.
typedef _Visit = ({String name, String event, double since});

/// Who is on the server, and who came and went in the last ten seconds.
final class _Visits extends ChangeNotifier {
  static const List<String> _new = <String>[
    'Cyberpwn',
    'Puretie',
    'AgentCooper',
    'LauraPalmer',
    'TheLogLady',
  ];

  List<({String name, bool here})> people = const <({String name, bool here})>[
    (name: 'Magic_Psycho', here: true),
    (name: 'SwiftSwamp', here: false),
    (name: 'Morgan', here: true),
    (name: 'Alex', here: true),
  ];
  List<_Visit> _visits = const <_Visit>[];
  int _came = 0;

  List<_Visit> livingAt(double tick) => <_Visit>[
    for (final _Visit visit in _visits)
      if (tick >= visit.since && tick < visit.since + HudChat.ticks) visit,
  ];

  List<_Visit> standing(GlossConnectionsDoc document) => <_Visit>[
    (name: 'Magic_Psycho', event: 'join', since: 0),
    if (document.section('firstJoin').enabled)
      (name: 'Morgan', event: 'firstJoin', since: 0),
    (name: 'SwiftSwamp', event: 'leave', since: 0),
  ];

  void turn(String name, double tick) {
    people = <({String name, bool here})>[
      for (final ({String name, bool here}) person in people)
        person.name == name ? (name: name, here: !person.here) : person,
    ];
    final bool here = people
        .firstWhere((({String name, bool here}) person) => person.name == name)
        .here;
    _add((name: name, event: here ? 'join' : 'leave', since: tick));
  }

  void comesFirst(double tick) {
    final int round = _came ~/ _new.length;
    final String name =
        '${_new[_came++ % _new.length]}${round == 0 ? '' : round + 1}';
    people = <({String name, bool here})>[
      ...people.skip(people.length > 7 ? 1 : 0),
      (name: name, here: true),
    ];
    _add((name: name, event: 'firstJoin', since: tick));
  }

  void _add(_Visit visit) {
    _visits = <_Visit>[...livingAt(visit.since), visit];
    notifyListeners();
  }
}
