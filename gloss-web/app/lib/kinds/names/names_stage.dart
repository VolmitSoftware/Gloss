import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../model/gloss_doc.dart';
import '../../model/gloss_names.dart';
import '../../property/property_context.dart';
import '../../stage/hud/hud_stage.dart';
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/hud_text.dart';
import '../../stage/hud/hud_view.dart';
import '../../stage/hud/parts/chat.dart';
import '../../stage/hud/parts/hologram.dart';
import '../../stage/hud/parts/hotbar.dart';
import '../../stage/hud/parts/messages.dart';
import '../../stage/hud/parts/tab_list.dart';
import '../../state/notifier.dart';
import '../scoreboard/game_text.dart';
import '../strings/shown_entry.dart';
import '../tablist/tablist_players.dart';

/// A name in a document: `materials` and `jack_o_lantern`.
typedef NameEntry = (GlossNameCategory category, String key);

/// A name where players read it: over a drop or a creature, in chat, in the
/// tab list or over the hotbar.
class NamesStage extends StatefulWidget {
  const NamesStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<NamesStage> createState() => _NamesStageState();
}

class _NamesStageState extends State<NamesStage> {
  String get _sender => widget.context.session.sample.name;

  /// Answers a press wherever the name stands.
  static const String _next = 'name';

  final ShownEntry<NameEntry> _entry = ShownEntry<NameEntry>();

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HudStage(
    part: widget.context,
    label: huiText('Names in game'),
    on: <Listenable>[_entry],
    draw: _draw,
    onPress: (HudPress press) {
      if (press.id == _next) _entry.next();
    },
  );

  HudDrawing _draw(GameText text) {
    final GlossDoc? doc = text.store.glossDoc;
    if (doc is! GlossNamesDoc) return HudDrawing.unreadable;
    final Map<NameEntry, String> entries = <NameEntry, String>{
      for (final GlossNameCategory category in GlossNameCategory.values)
        for (final MapEntry<String, String> name
            in (doc.categories[category] ?? const <String, String>{}).entries)
          (category, name.key): name.value,
    };
    final NameEntry? now = _entry.among(entries);
    if (now == null) return HudDrawing.none(huiText('No entries'));
    final (GlossNameCategory category, String key) = now;
    final String name = doc.catalog.name(category, key);
    final HudState standing = _screen(category, name, text);
    return HudDrawing(
      (double _) => standing,
      caption: <String?>[
        key,
        huiText('Without an entry {name}', <String, Object?>{
          'name': glossReadableName(category.normalize(key)),
        }),
        huiText('{shown} of {total}', <String, Object?>{
          'shown': entries.keys.toList().indexOf(now) + 1,
          'total': entries.length,
        }),
      ],
    );
  }

  /// The formats are those of the documents that Gloss brings along.
  HudState _screen(GlossNameCategory category, String name, GameText text) {
    HudLine line(String raw, {bool rich = false}) => HudLine.of(
      text.line(
        raw,
        rich: rich,
        samples: text.samplesWith(<String, Object>{'shown.name': name}),
      ),
    );
    HudHologram over(List<String> lines) => HudHologram(
      <HudLine>[for (final String raw in lines) line(raw)],
      ids: <int, Object>{
        for (final (int row, String raw) in lines.indexed)
          if (raw.contains(_name)) row: _next,
      },
    );
    HudChat said(HudLine message) =>
        HudChat(<HudChatLine>[HudChatLine(message, id: _next)]);
    HudTab tab({HudLine? header, String? names}) => HudTab(
      <HudTabCell>[
        for (final HudTabCell cell in TabPlayer.plain(
          widget.context.session.sample,
        ).cells.take(6))
          names == null
              ? cell
              : HudTabCell(
                  line(names.replaceAll('{player}', cell.name.plain)),
                  face: cell.face,
                  ping: cell.ping,
                ),
      ],
      header: header,
      id: _next,
    );
    final HudState screen = HudState(
      hotbar: HudHotbar.of(widget.context.session.sample),
    );
    return switch (category) {
      GlossNameCategory.materials => screen.copyWith(
        behind: <HudPart>[
          over(const <String>['&716x $_name']),
        ],
        // Colours of an item stay letters in chat.
        chat: said(HudLine.plain('<$_sender> [$name]')),
      ),
      GlossNameCategory.entities => screen.copyWith(
        behind: <HudPart>[
          over(const <String>['&f$_name', '&a❤❤❤❤❤❤❤&8❤❤❤ &f14&7/20']),
        ],
      ),
      GlossNameCategory.worlds || GlossNameCategory.dimensions =>
        screen.copyWith(tab: tab(header: line('&f$_name'))),
      GlossNameCategory.gameModes => screen.copyWith(
        tab: tab(names: '&f{player} &7$_name'),
      ),
      GlossNameCategory.groups => screen.copyWith(
        tab: tab(names: '&7[$_name] &f{player}'),
        chat: said(line('&7[$_name] &f$_sender&8: &fgg', rich: true)),
      ),
      GlossNameCategory.damageCauses => screen.copyWith(
        behind: <HudPart>[
          over(const <String>['&c-4 &7$_name']),
        ],
        chat: said(line('&c☠ &f$_sender &7$_name', rich: true)),
      ),
      GlossNameCategory.effects => screen.copyWith(
        actionBar: HudActionBar(line('&d$_name &71:30').tagged(_next)),
      ),
    };
  }

  static const String _name = '{{ shown.name }}';
}
