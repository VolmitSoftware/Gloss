import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../logic/gloss_text.dart';
import '../../logic/text/strings_catalog.dart';
import '../../model/gloss_doc.dart';
import '../../model/gloss_names.dart';
import '../../model/gloss_strings.dart';
import '../../property/property_context.dart';
import '../../stage/hud/hud_stage.dart';
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/hud_text.dart';
import '../../stage/hud/hud_view.dart';
import '../../stage/hud/parts/boss_bars.dart';
import '../../stage/hud/parts/chat.dart';
import '../../stage/hud/parts/hologram.dart';
import '../../stage/hud/parts/hotbar.dart';
import '../../stage/hud/parts/messages.dart';
import '../../stage/hud/parts/sidebar.dart';
import '../../stage/hud/parts/tab_list.dart';
import '../../state/editor_store.dart' show StoreOpenDocument;
import '../../state/notifier.dart';
import '../scoreboard/game_text.dart';
import '../tablist/tablist_players.dart';
import 'shown_entry.dart';
import 'string_uses.dart';

/// An entry as the player gets it: in the text of the workspace that asks for
/// it, else as a line in chat.
class StringsStage extends StatefulWidget {
  const StringsStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<StringsStage> createState() => _StringsStageState();
}

class _StringsStageState extends State<StringsStage> {
  final ShownEntry<String> _entry = ShownEntry<String>();

  /// Answers a press wherever the entry stands.
  static const String _next = 'entry';

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HudStage(
    part: widget.context,
    label: huiText('Strings in game'),
    on: <Listenable>[_entry],
    draw: _draw,
    onPress: (HudPress press) {
      if (press.id == _next) _entry.next();
    },
  );

  HudDrawing _draw(GameText text) {
    final GlossDoc? doc = text.store.glossDoc;
    if (doc is! GlossStringsDoc) return HudDrawing.unreadable;
    final String? now = _entry.among(doc.entries);
    if (now == null) return HudDrawing.none(huiText('No entries'));
    final Map<String, StringUse> uses = StringUses.of(text.store);
    final StringPlace place = uses[now]?.place ?? StringPlace.chat;
    final HudLine line = _line(text, doc, now, uses[now]);
    final HudState standing = HudState(
      behind: <HudPart>[
        if (place == StringPlace.world)
          HudHologram(<HudLine>[line], ids: const <int, Object>{0: _next}),
      ],
      hotbar: HudHotbar.of(widget.context.session.sample),
      chat: HudChat(<HudChatLine>[
        for (final String key in _entry.before)
          if (key != now && _inChat(uses[key]))
            HudChatLine(_line(text, doc, key, uses[key])),
        if (place == StringPlace.chat) HudChatLine(line, id: _next),
      ]),
      actionBar: place == StringPlace.actionBar
          ? HudActionBar(line.tagged(_next))
          : null,
      title: place == StringPlace.title
          ? HudTitle(
              line,
              subtitle: switch (uses[now]?.subtitle) {
                final String subtitle when subtitle.isNotEmpty => HudLine.of(
                  text.line(subtitle),
                ),
                _ => null,
              },
              id: _next,
            )
          : null,
      bossBars: <HudBossBar>[
        if (place == StringPlace.bossBar) HudBossBar(line, 1, id: _next),
      ],
      sidebar: place == StringPlace.sidebar
          ? HudSidebar(HudLine.plain(huiText('My Server')), <HudScore>[
              (name: line, score: null),
            ], id: _next)
          : null,
      tab: place == StringPlace.tab
          ? HudTab(
              TabPlayer.plain(widget.context.session.sample).cells
                  .take(6)
                  .toList(),
              header: line,
              id: _next,
            )
          : null,
    );
    return HudDrawing(
      (double _) => standing,
      caption: <String?>[
        now,
        ?uses[now]?.document,
        huiText('{shown} of {total}', <String, Object?>{
          'shown': doc.entries.keys.toList().indexOf(now) + 1,
          'total': doc.entries.length,
        }),
      ],
    );
  }

  static bool _inChat(StringUse? use) =>
      use == null || use.place == StringPlace.chat;

  HudLine _line(
    GameText text,
    GlossStringsDoc doc,
    String key,
    StringUse? use,
  ) {
    final String player = widget.context.session.sample.name;
    if (use != null) {
      final GlossLineRender line = text.line(
        use.text.replaceAll('%player%', player),
        rich: use.place == StringPlace.chat,
      );
      // One that needs values of its own event shows the entry alone.
      if (line.expressionErrors.isEmpty) return HudLine.of(line);
    }
    // As the result of an expression, so that braces in it stay letters.
    return HudLine.of(
      text.line(
        '{{ $_result }}',
        rich: use == null || use.place == StringPlace.chat,
        samples: text.samplesWith(<String, Object>{
          _result: StringsCatalog.fill(doc.entries[key]!, _values(text)),
        }),
      ),
    );
  }

  static const String _result = 'entry.text';

  /// Values for placeholders without a text that fills them.
  static Map<String, String> _values(GameText text) {
    final String player = text.context.session.sample.name;
    final GlossNamesCatalog names = text.store.workspaceNames;
    return <String, String>{
      for (final String name in const <String>['name', 'player', 'target'])
        name: player,
      'world': names.name(GlossNameCategory.worlds, 'world'),
      'item': names.name(GlossNameCategory.materials, 'diamond_sword'),
      for (final String name in const <String>['amount', 'count', 'price'])
        name: '16',
    };
  }
}
