import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../l10n/hui_localizations.dart';
import '../../logic/channel_body.dart';
import '../../logic/channel_preview.dart';
import '../../logic/channel_throttle.dart';
import '../../model/gloss_channel.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../session/editor_session.dart';
import '../../stage/hud/chat_room.dart';
import '../../stage/hud/hud_stage.dart';
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/hud_text.dart';
import '../../stage/hud/hud_view.dart';
import '../../stage/hud/parts/chat.dart';
import '../../stage/hud/parts/hotbar.dart';
import '../../stage/hud/parts/item.dart';
import '../../state/notifier.dart';
import '../inventory/chest_view.dart' show sampleItems;
import '../inventory/shown_item.dart';
import '../scoreboard/game_text.dart';
import 'channel_line.dart';

/// A message as the sender typed it, and what the limits said to it.
typedef _Sent = ({String text, ChannelVerdict verdict, bool live});

/// The chat of the game. A line that is typed goes through the channel, and
/// each reader gets his own of it.
class ChannelStage extends StatefulWidget {
  const ChannelStage(this.context, {super.key});

  final PropertyContext context;

  @override
  State<ChannelStage> createState() => _ChannelStageState();
}

class _ChannelStageState extends State<ChannelStage> {
  /// Two readers, and the one who writes.
  static const String _steve = 'Steve', _morgan = 'Morgan', _alex = 'Alex';

  PropertyContext get _part => widget.context;
  EditorSession get _session => _part.session;

  final ChannelThrottle _throttle = ChannelThrottle();
  final Stopwatch _time = Stopwatch()..start();
  late final ChatRoom<_Sent> _room = ChatRoom<_Sent>(
    _session.playback,
    opening: _opening(),
    onSend: _send,
  );
  final Map<Object, ChatTouch> _touches = <Object, ChatTouch>{};
  String _reader = _steve;

  /// A change of the document opens the chat, or it would show nothing of it.
  late String _seen = jsonEncode(_channel?.toJson());

  GlossChannelDoc? get _channel => switch (_part.workspace.store.glossDoc) {
    final GlossChannelDoc channel => channel,
    _ => null,
  };

  @override
  void didUpdateWidget(ChannelStage oldWidget) {
    final String now = jsonEncode(_channel?.toJson());
    if (now != _seen) PageWindow.of(context).afterBuild(_room.show);
    _seen = now;
  }

  @override
  void dispose() => _room.dispose();

  /// Each of the three goes through the channel as it is now.
  List<_Sent> _opening() {
    final GlossChannelDoc channel = _channel ?? GlossChannelDoc();
    final Map<String, Object?> words = <String, Object?>{
      'player': channel.mentions.pattern.replaceAll('{name}', _steve),
      'item': (channel.items ?? GlossChannelItems()).token,
      'link': 'https://example.com/garden',
    };
    return <_Sent>[
      for (final String text in <String>[
        huiText('The garden is open'),
        huiText('{player} come and see the new build', words),
        huiText('I found {item}, more on {link}', words),
      ])
        (text: text, verdict: ChannelVerdict.ok, live: false),
    ];
  }

  void _send(String text) {
    final ChannelPreview preview = _read(text, reader: _alex);
    _room.say((
      text: text,
      verdict: preview.dropped
          ? ChannelVerdict.ok
          : _throttle.check(
              ChannelThrottle.normalized(preview.sent),
              _time.elapsedMilliseconds.toDouble(),
              preview.throttle ?? GlossChannelThrottle(),
            ),
      live: true,
    ));
  }

  ChannelPreview _read(
    String message, {
    required String reader,
    GameText? text,
  }) {
    final GlossChannelDoc channel = _channel ?? GlossChannelDoc();
    final String? open = DrawnLook.openIn(_part);
    return readChannel(
      open == null ? channel : _only(channel, open),
      message,
      sender: _alex,
      reader: reader,
      text: text ?? GameText(_part, 0),
    );
  }

  @override
  Widget build(BuildContext context) => HudStage(
    part: _part,
    label: huiText('Chat channel in game'),
    on: <Listenable>[_room],
    draw: _draw,
    over: _room.field,
    onKey: _room.key,
    onPress: _press,
    switches: <Widget>[
      WorkChoice<String>(
        label: huiText('Reader'),
        value: _reader,
        options: const <WorkOption<String>>[
          WorkOption<String>(_steve, _steve),
          WorkOption<String>(_morgan, _morgan),
          WorkOption<String>(_alex, _alex),
        ],
        onChanged: (String next) => setState(() => _reader = next),
      ),
    ],
  );

  void _press(HudPress press) {
    final ChatTouch? touch = _touches[press.id];
    if (touch?.command case final String command) return _room.suggest(command);
    if (touch == null || !_room.open) _room.press(press);
  }

  HudDrawing _draw(GameText text) {
    final GlossChannelDoc? channel = _channel;
    if (channel == null) return HudDrawing.unreadable;
    _touches.clear();
    final Map<Object, List<HudLine>> tips = <Object, List<HudLine>>{};
    final List<(ChatSaid<_Sent>, HudLine)> lines =
        <(ChatSaid<_Sent>, HudLine)>[];
    ChannelPreview? last;
    String? sound;
    for (final ChatSaid<_Sent> said in _room.said) {
      final _Sent sent = said.what;
      final ChannelPreview preview = _read(
        sent.text,
        reader: _reader,
        text: text,
      );
      last = preview;
      final String? refused = channelRefusal(preview, sent.verdict);
      if (refused != null) {
        if (_reader == _alex) lines.add((said, HudLine.of(text.line(refused))));
        continue;
      }
      if (!preview.visible) continue;
      final GlossChannelDoc used = _used(
        channel,
        DrawnLook.openIn(_part) ?? preview.look,
      );
      text.seen(
        preview.mentioned ? used.mentions.messageFormat : used.format,
        preview.render,
      );
      if (used.card.isNotEmpty) text.seen(used.card.join('\n'), preview.hover);
      if (preview.mentioned && sent.live && _room.ageOf(said) < 40) {
        sound = used.mentions.sound;
      }
      lines.add((said, channelWords(preview, tips: tips, touches: _touches)));
    }
    if (last != null && !last.visible && !last.dropped) {
      return HudDrawing.notShown;
    }
    text.settles = _room.moves || sound != null;
    final HudHotbar? hotbar = HudHotbar.of(
      _session.sample,
      items: <HudItem?>[
        HudItem(_held.ownName, picture: _held.texture(_session.catalogs)),
        ...sampleItems(_session.catalogs),
      ],
    );
    return HudDrawing(
      (double _) => HudState(
        hotbar: hotbar,
        chat: HudChat(
          <HudChatLine>[
            for (final (ChatSaid<_Sent> said, HudLine line) in lines)
              HudChatLine(line, age: _room.ageOf(said)),
          ],
          typed: _room.typed,
          tips: tips,
        ),
      ),
      caption: _caption(channel, last, sound),
    );
  }

  List<String?> _caption(
    GlossChannelDoc channel,
    ChannelPreview? last,
    String? sound,
  ) {
    final String? open = DrawnLook.openIn(_part);
    final String? look = open ?? last?.look;
    final GlossChannelDoc used = _used(channel, look);
    final _Sent? sent = _room.said.lastOrNull?.what;
    return <String?>[
      DrawnLook(
        look ?? LookSpec.defaultKey,
        open: open != null,
      ).caption(any: channel.variants.isNotEmpty),
      last?.filterNotice,
      if (last?.dropped ?? false)
        huiText('Filter drops it')
      else
        switch (sent?.verdict) {
          ChannelVerdict.tooFast => huiText('Too fast'),
          ChannelVerdict.repeat => huiText('Said twice'),
          _ => null,
        },
      if (sound != null && sound.isNotEmpty)
        huiText('Sound {sound}', <String, Object?>{'sound': sound}),
      // A message that names the reader has a format of its own, which often
      // does without the card.
      if (used.card.isNotEmpty &&
          !used.format.contains(_card) &&
          !used.mentions.messageFormat.contains(_card))
        huiText('The format has no {{ card }}.'),
    ];
  }

  static const ShownItem _held = ShownItem('minecraft:diamond_sword');

  static final RegExp _card = RegExp(r'\{\{\s*card\s*\}\}');

  /// The channel as the look [key] has it, or as it is without its looks.
  static GlossChannelDoc _used(GlossChannelDoc channel, String? key) {
    final int at = key == null || key == LookSpec.defaultKey
        ? -1
        : DrawnLook.indexOf(<String>[
            for (final GlossChannelVariant look in channel.variants) look.id,
          ], key);
    return at < 0 ? channel : channel.variants[at].apply(channel);
  }

  /// The same with nothing left to choose, for a look that is open.
  static GlossChannelDoc _only(GlossChannelDoc channel, String key) {
    final GlossChannelDoc used = _used(channel, key);
    return GlossChannelDoc(
      show: channel.show,
      channel: channel.channel,
      format: used.format,
      card: used.card,
      mentions: used.mentions,
      items: used.items,
      links: used.links,
      filters: used.filters,
      filtering: used.filtering,
      throttle: used.throttle,
    );
  }
}
