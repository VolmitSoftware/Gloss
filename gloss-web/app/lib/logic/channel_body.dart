import '../model/gloss_channel.dart';
import 'gloss_text.dart';
import 'mc_text.dart';
import 'preview_expr.dart';
import 'preview_expr_functions.dart';

/// What the sender has in his hand.
final class ChatItem {
  const ChatItem(this.id, this.name, {this.amount = 1});

  /// With its namespace.
  final String id;
  final String name;
  final int amount;

  String get countSuffix => amount > 1 ? ' x$amount' : '';
}

/// What the game does with the pointer on a part of a message.
final class ChatTouch {
  const ChatTouch({this.tip, this.item, this.url, this.command});

  /// The text that a format shows for it.
  final GlossLineRender? tip;
  final ChatItem? item;
  final String? url;

  /// Goes into the line that the reader types, or is run.
  final String? command;

  ChatTouch within(ChatTouch? outer) => outer == null
      ? this
      : ChatTouch(
          tip: tip ?? (item == null ? outer.tip : null),
          item: item ?? (tip == null ? outer.item : null),
          url: url ?? (command == null ? outer.url : null),
          command: command ?? (url == null ? outer.command : null),
        );
}

typedef ChatSpan = ({McSpan span, ChatTouch? touch});

/// `ChatBody`: what one reader gets of the words of a message. Codes and tags
/// that the sender typed stay letters.
final class ChannelBody {
  const ChannelBody(this.spans, {required this.mentioned});

  final List<ChatSpan> spans;
  final bool mentioned;

  /// Stands for a value in a template until its colours are known. No client
  /// can type it.
  static const String _value = '\uFDD0';

  /// Ends a template, to see which style is left open there.
  static const String _end = '\uFDD1';

  static const String _name = '{name}';
  static const String _link = r'https?://[^\s<>]+|www\.[^\s<>]+';

  /// One pass from left to right: links, then mentions, then the item.
  static RegExp _scanner(GlossChannelDoc channel) {
    final String pattern = channel.mentions.pattern;
    final int at = pattern.indexOf(_name);
    final String token = (channel.items ?? GlossChannelItems()).token;
    return RegExp(
      <String>[
        '(?<link>$_link)',
        if (at >= 0)
          '(?<![A-Za-z0-9_@])${RegExp.escape(pattern.substring(0, at))}'
              '(?<name>[A-Za-z0-9_]{1,16})'
              '${RegExp.escape(pattern.substring(at + _name.length))}'
              '(?![A-Za-z0-9_])'
        else
          '(?<name>(?!))',
        token.isEmpty ? '(?<item>(?!))' : '(?<item>${RegExp.escape(token)})',
      ].join('|'),
    );
  }

  /// [style] is the one that the format has where the message stands.
  static ChannelBody of(
    GlossChannelDoc channel,
    String message, {
    required String viewer,
    required McSpan style,
    String? displayName,
    bool mentions = true,
    ChatItem? item,
    GlossEmojiResolver emoji = const GlossNoEmoji(),
    GlyphFunctions? glyphs,
    PExprScope? scope,
    int nowMs = 0,
  }) {
    final GlossChannelLinks links = channel.links ?? GlossChannelLinks();
    final GlossChannelItems items = channel.items ?? GlossChannelItems();
    final List<ChatSpan> spans = <ChatSpan>[];
    McSpan now = style.withText('');
    bool mentioned = false;
    int cursor = 0;
    void letters(String text) {
      for (final McSpan span in glossTypedSpans(
        text,
        emoji,
        style: now,
        glyphs: glyphs,
        nowMs: nowMs,
        scope: scope,
      )) {
        spans.add((span: span, touch: null));
      }
    }

    for (final RegExpMatch match in _scanner(channel).allMatches(message)) {
      letters(message.substring(cursor, match.start));
      cursor = match.end;
      final String all = match[0]!;
      final String? name = match.namedGroup('name');
      if (match.namedGroup('link') != null) {
        if (!links.enabled) {
          spans.add((span: now.withText(all), touch: null));
          continue;
        }
        spans.addAll(
          _template(
            _filled(links.render, <String, String>{
              'link.host': _host(all),
              'link.url': all,
            }),
            now,
            touch: ChatTouch(url: all),
          ).spans,
        );
      } else if (match.namedGroup('item') != null) {
        if (!items.enabled || item == null) {
          spans.add((span: now.withText(all), touch: null));
          continue;
        }
        spans.addAll(
          _template(
            _filled(items.render, <String, String>{
              'item.name': _value,
              'item.id': item.id,
              'item.amount': '${item.amount}',
              'item.countSuffix': item.countSuffix,
            }),
            now,
            value: (McSpan style) => <McSpan>[style.withText(item.name)],
            touch: ChatTouch(item: item),
          ).spans,
        );
      } else if (mentions &&
          channel.mentions.enabled &&
          name!.toLowerCase() == viewer.toLowerCase()) {
        mentioned = true;
        final ({McSpan after, List<ChatSpan> spans}) written = _template(
          _filled(channel.mentions.render, <String, String>{
            'mention.name': _value,
            'mention.username': name,
          }),
          now,
          value: (McSpan style) => _displayed(displayName, name, style),
        );
        spans.addAll(written.spans);
        now = written.after;
      } else {
        letters(all);
      }
    }
    letters(message.substring(cursor));
    return ChannelBody(
      List<ChatSpan>.unmodifiable(spans),
      mentioned: mentioned,
    );
  }

  /// A template of one variable is no expression: what it does not know stays
  /// as it is written.
  static String _filled(String template, Map<String, String> values) =>
      template.replaceAllMapped(
        RegExp(r'\{\{(.*?)\}\}', dotAll: true),
        (Match match) => values[match[1]!.trim()] ?? match[0]!,
      );

  static ({List<ChatSpan> spans, McSpan after}) _template(
    String text,
    McSpan style, {
    List<McSpan> Function(McSpan style)? value,
    ChatTouch? touch,
  }) {
    final List<ChatSpan> spans = <ChatSpan>[];
    McSpan after = style;
    void add(McSpan span) {
      if (span.text.isEmpty) return;
      if (spans.lastOrNull?.span case final McSpan last
          when last.withText('') == span.withText('')) {
        spans.last = (span: last.withText(last.text + span.text), touch: touch);
      } else {
        spans.add((span: span, touch: touch));
      }
    }

    for (final McSpan span in glossMarkupSpans('$text$_end', style: style)) {
      after = span.withText('');
      final List<String> parts = span.text.replaceAll(_end, '').split(_value);
      for (final (int i, String part) in parts.indexed) {
        if (i > 0) value!(after).forEach(add);
        add(after.withText(part));
      }
    }
    return (spans: spans, after: after);
  }

  /// A name brings its colours and keeps the rest of the style around it.
  static List<McSpan> _displayed(String? name, String typed, McSpan style) =>
      name == null || name.isEmpty
      ? <McSpan>[style.withText(typed)]
      : <McSpan>[
          for (final McSpan span in glossMarkupSpans(name))
            McSpan(
              text: span.text,
              rgb: span.color == mcDefaultTextColor ? style.rgb : span.rgb,
              bold: span.bold || style.bold,
              italic: span.italic || style.italic,
              underlined: span.underlined || style.underlined,
              strikethrough: span.strikethrough || style.strikethrough,
              obfuscated: span.obfuscated || style.obfuscated,
            ),
        ];

  /// The host of an address, or all of it when it is none.
  static String _host(String url) {
    final Uri? address = Uri.tryParse(
      url.startsWith('www.') ? 'https://$url' : url,
    );
    final String host = address?.host ?? '';
    return host.isEmpty ? url : host.toLowerCase();
  }
}
