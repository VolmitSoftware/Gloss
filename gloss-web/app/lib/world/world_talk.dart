import '../kinds/channel/channel_line.dart';
import '../kinds/scoreboard/game_text.dart';
import '../l10n/hui_localizations.dart';
import '../logic/bubble_preview.dart';
import '../logic/channel_body.dart';
import '../logic/channel_preview.dart';
import '../logic/channel_throttle.dart';
import '../model/model.dart';
import '../stage/hud/hud_text.dart';
import '../stage/sample.dart';
import '../state/document_reading.dart';

/// What people say in the meadow: the line in chat as the channel writes it,
/// and the bubbles over their heads.
final class WorldTalk {
  /// The pages, people and items that lines in chat lead to, by the tag of
  /// their letters.
  final Map<Object, ChatTouch> touches = <Object, ChatTouch>{};
  final Map<Object, List<HudLine>> tips = <Object, List<HudLine>>{};

  final Map<String, _Talk> _talks = <String, _Talk>{};
  final Map<String, ChannelThrottle> _throttles = <String, ChannelThrottle>{};

  void clear() {
    touches.clear();
    tips.clear();
    _talks.clear();
    _throttles.clear();
  }

  /// What [message] by [name] becomes for [reader]. [channel] is where it is
  /// written, null for the chat of the game. [key] is the one who says it, and
  /// [who] gives his groups, null for the player himself.
  ///
  /// `heard` is what the filters left of it, null when the server did not let
  /// it through. The line is its answer then, and only the one who wrote it gets
  /// one.
  ({HudLine? line, String? heard}) say(
    String message, {
    required String key,
    required String name,
    required Sample? who,
    required String reader,
    required GlossChannelDoc? channel,
    required GameText text,
  }) {
    if (channel == null) {
      _remember(key, message, text.ms);
      return (line: HudLine.plain('<$name> $message'), heard: message);
    }
    final ChannelPreview preview = readChannel(
      channel,
      message,
      sender: name,
      who: who,
      reader: reader,
      text: text,
    );
    final ChannelVerdict verdict = preview.dropped || who != null
        ? ChannelVerdict.ok
        : (_throttles[key] ??= ChannelThrottle()).check(
            ChannelThrottle.normalized(preview.sent),
            text.ms.toDouble(),
            preview.throttle ?? GlossChannelThrottle(),
          );
    if (channelRefusal(preview, verdict) case final String refused) {
      return (
        line: who == null ? HudLine.of(text.line(refused)) : null,
        heard: null,
      );
    }
    // Hooks of the chat get the words that the filters left.
    _remember(key, preview.sent, text.ms);
    return (
      line: preview.visible
          ? channelWords(preview, tips: tips, touches: touches)
          : null,
      heard: preview.sent,
    );
  }

  void _remember(String key, String message, int ms) =>
      (_talks[key] ??= _Talk(ms))._add(message, ms);

  /// The bubbles of somebody and the moment at which their time starts, or null
  /// while none is there.
  ({GlossBubblePreviewTimeline talk, int since})? over(
    String key,
    DocumentReading style,
    int ms,
  ) {
    final _Talk? talk = _talks[key];
    if (talk == null) return null;
    final GlossBubblePreviewTimeline line = talk._lineOf(style);
    if (ms - talk.since < line.endMs) return (talk: line, since: talk.since);
    _talks.remove(key);
    return null;
  }

  /// What Alex says one after the other, with somebody, something and a page in
  /// it when [channel] knows how to show them.
  static String sentence(int at, String reader, GlossChannelDoc? channel) {
    final Map<String, Object?> words = <String, Object?>{
      'player': (channel?.mentions.pattern ?? '{name}').replaceAll(
        '{name}',
        reader,
      ),
      'item': channel == null
          ? 'Diamond'
          : (channel.items ?? GlossChannelItems()).token,
      'link': 'https://example.com/garden',
    };
    return switch (at % 3) {
      0 => huiText('The garden is open'),
      1 => huiText('{player} come and see the new build', words),
      _ => huiText('I found {item}, more on {link}', words),
    };
  }
}

/// Everything somebody said since he was silent the last time. A bubble keeps
/// its place in it, and with that its number.
final class _Talk {
  _Talk(this.since);

  final int since;
  final List<BubbleMessage> _said = <BubbleMessage>[];
  Object? _madeFrom;
  late GlossBubblePreviewTimeline _line;

  static const int _most = 64;

  void _add(String message, int ms) {
    if (_said.length == _most) _said.removeAt(0);
    _said.add((at: ms - since, text: message));
    _madeFrom = null;
  }

  GlossBubblePreviewTimeline _lineOf(DocumentReading style) {
    if (!identical(_madeFrom, style)) {
      _madeFrom = style;
      _line = GlossBubblePreviewTimeline(
        style.model! as GlossBubbleStyleDoc,
        said: _said.toList(),
      );
    }
    return _line;
  }
}
