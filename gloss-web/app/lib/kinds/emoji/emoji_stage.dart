import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../logic/tablist_skins.dart';
import '../../model/gloss_emoji.dart';
import '../../property/property_context.dart';
import '../../stage/hud/chat_room.dart';
import '../../stage/hud/hud_stage.dart';
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/hud_text.dart';
import '../../stage/hud/parts/chat.dart';
import '../../stage/hud/parts/hologram.dart';
import '../../stage/hud/parts/hotbar.dart';
import '../../stage/hud/parts/tab_list.dart';
import '../../state/editor_store.dart' show StoreOpenDocument, StoreNames;
import '../../state/notifier.dart';
import '../scoreboard/game_text.dart';

/// The glyph where players meet it: in the chat, in the list of the players
/// and in a text of the world.
class EmojiStage extends StatefulWidget {
  const EmojiStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<EmojiStage> createState() => _EmojiStageState();
}

class _EmojiStageState extends State<EmojiStage> {
  String get _sender => widget.context.session.sample.name;

  /// Stands for the message that names the glyph as it is now.
  static const String _first = '';

  late final ChatRoom<String> _room = ChatRoom<String>(
    widget.context.session.playback,
    opening: const <String>[_first],
    onSend: (String text) => _room.say(text),
  );

  @override
  void dispose() => _room.dispose();

  @override
  Widget build(BuildContext context) => HudStage(
    part: widget.context,
    label: huiText('Emoji in chat'),
    on: <Listenable>[_room],
    draw: _draw,
    over: _room.field,
    onKey: _room.key,
    onPress: _room.press,
  );

  HudDrawing _draw(GameText text) {
    final GlossEmojiDoc? emoji = text.store.emojiDoc;
    if (emoji == null) return HudDrawing.unreadable;
    final String token = ':${text.store.menuId}:';
    final bool hasTrigger = emoji.trigger.trim().isNotEmpty;
    final Map<String, Object?> words = <String, Object?>{
      'player': 'SwiftSwamp',
      'token': token,
      'trigger': emoji.trigger,
    };
    final String first = hasTrigger
        ? huiText('{player} smells >.< {token} {trigger}', words)
        : huiText('{player} smells >.< {token}', words);
    // Chat takes a message as it stands: codes in it are letters.
    HudLine said(String message) =>
        HudLine.plain('<$_sender> ').followedBy(text.typed(message));
    text.settles = _room.moves;
    final HudState standing = HudState(
      behind: <HudPart>[
        HudHologram(<HudLine>[
          HudLine.of(text.line('&6$token &fGloss')),
          if (hasTrigger) HudLine.of(text.line('&7${emoji.trigger}')),
        ]),
      ],
      hotbar: HudHotbar.of(widget.context.session.sample),
      tab: HudTab(<HudTabCell>[
        for (final (String name, String shown) in <(String, String)>[
          (_sender, '$_sender $token'),
          ('SwiftSwamp', 'SwiftSwamp'),
        ])
          HudTabCell(
            HudLine.of(text.line(shown)),
            face: playerSkinOf(name),
            ping: 38,
          ),
      ]),
    );
    return HudDrawing(
      (double _) => standing.copyWith(
        chat: HudChat(<HudChatLine>[
          for (final ChatSaid<String> line in _room.said)
            HudChatLine(
              said(line.what == _first ? first : line.what),
              age: _room.ageOf(line),
            ),
        ], typed: _room.typed),
      ),
      caption: <String?>[
        !emoji.enabled
            ? huiText(
                'Disabled: neither {token} nor the trigger substitutes in '
                'game.',
                words,
              )
            : text.shows(emoji.extras['show'])
            ? null
            : huiText('The show condition is false for this sample.'),
      ],
    );
  }
}
