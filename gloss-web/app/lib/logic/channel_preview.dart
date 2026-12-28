library;

import '../model/gloss_channel.dart';
import '../model/gloss_names.dart';
import '../model/preview_doc.dart';
import 'channel_body.dart';
import 'channel_filter_preview.dart';
import 'gloss_show.dart';
import 'gloss_text.dart';
import 'mc_text.dart';
import 'preview_expr.dart';
import 'preview_expr_functions.dart';
import 'scoreboard_selection.dart';

/// One message as one reader gets it.
final class ChannelPreview {
  const ChannelPreview({
    required this.render,
    required this.spans,
    required this.mentioned,
    required this.visible,
    required this.hover,
    this.dropped = false,
    this.sent = '',
    this.throttle,
    this.look,
    this.filterNotice,
  });

  final GlossLineRender render;

  /// The letters of [render], with what answers the pointer on them.
  final List<ChatSpan> spans;
  final bool mentioned;
  final bool visible;

  /// The hover card, its lines as one text.
  final GlossLineRender hover;

  /// Whether a filter took the message away.
  final bool dropped;

  /// What the filters left of the message, and the limits that hold for it.
  final String sent;
  final GlossChannelThrottle? throttle;

  /// The id of the variant that the viewer gets. Null for the channel itself.
  final String? look;
  final String? filterNotice;
  String get text => render.renderedText;
}

/// What the texts of [doc] can name for a message of [sender] that [viewer]
/// reads.
Map<String, Object> channelValues(
  GlossChannelDoc doc, {
  String sender = 'Alex',
  String viewer = 'Steve',
  String senderGroup = 'member',
  GlossNamesCatalog names = const GlossNamesCatalog(),
  Map<String, Object> sample = glossScopedSampleValues,
}) => <String, Object>{
  ...sample,
  for (final MapEntry<String, Object> it in sample.entries)
    if (it.key.startsWith('subject.'))
      'recipient.${it.key.substring('subject.'.length)}': it.value,
  'recipient.name': viewer,
  'recipient.username': viewer,
  'sender.name': sender,
  'sender.username': sender,
  'sender.group': senderGroup,
  'sender.groupName': names.name(GlossNameCategory.groups, senderGroup),
  'sender.worldName': names.name(GlossNameCategory.worlds, 'world'),
  'sender.world': 'world',
  'source.name': sender,
  'viewer.name': viewer,
  'viewer.username': viewer,
  'channel.name': doc.channel.name,
  'channel.id': doc.channel.name,
};

/// The item that the sender of a sample message holds.
ChatItem channelItem(GlossNamesCatalog names) => ChatItem(
  'minecraft:diamond_sword',
  names.name(GlossNameCategory.materials, 'diamond_sword'),
);

/// What the template of an item can name.
Map<String, Object> channelItemValues(GlossNamesCatalog names) {
  final ChatItem item = channelItem(names);
  return <String, Object>{
    'item.name': item.name,
    'item.id': item.id,
    'item.amount': item.amount.toDouble(),
    'item.countSuffix': item.countSuffix,
  };
}

/// [message] through the filters and the look of the sender, then the way
/// [viewer] reads it. [mentions] is the permission of the sender to call
/// others.
ChannelPreview channelPreview(
  GlossChannelDoc doc, {
  required String message,
  String sender = 'Alex',
  String viewer = 'Steve',
  String senderGroup = 'member',
  GlossNamesCatalog names = const GlossNamesCatalog(),
  bool mentions = true,
  Set<String> senderPermissions = const <String>{},
  Map<String, Object> sample = glossScopedSampleValues,
  Set<String> viewerPermissions = const <String>{},
  Set<String> viewerGroups = const <String>{},
  int nowMs = 0,
  GlossAnimationResolver animations = const GlossNoAnimations(),
  GlossEmojiResolver emoji = const GlossNoEmoji(),
  GlyphFunctions glyphs = const GlyphFunctions(),
  ChannelFilterResult Function(GlossChannelDoc, String) filterPreview =
      previewChannelFilters,
}) {
  final Map<String, Object> values = channelValues(
    doc,
    sender: sender,
    viewer: viewer,
    senderGroup: senderGroup,
    names: names,
    sample: sample,
  );
  final _ChannelScope scope = _ChannelScope(
    GlossConditionContext(
      variables: values,
      permissionsByRole: <String, Set<String>>{
        'source': senderPermissions,
        'viewer': viewerPermissions,
        'subject': viewerPermissions,
      },
      groupsByRole: <String, Set<String>>{
        'source': <String>{senderGroup},
        'viewer': viewerGroups,
        'subject': viewerGroups,
      },
    ),
  );
  final _ChannelScope sendingScope = _ChannelScope(
    GlossConditionContext(
      variables: <String, Object>{
        ...values,
        'viewer.name': sender,
        'viewer.username': sender,
      },
      permissionsByRole: <String, Set<String>>{
        'source': senderPermissions,
        'viewer': senderPermissions,
      },
      groupsByRole: <String, Set<String>>{
        'source': <String>{senderGroup},
        'viewer': <String>{senderGroup},
      },
    ),
  );
  final GlossChannelDoc sending =
      _selected(doc, sendingScope)?.apply(doc) ?? doc;
  final ChannelFilterResult filtered = filterPreview(sending, message);
  final bool visible = _matches(doc.show, scope) && filtered.message != null;
  final GlossChannelVariant? look = _selected(doc, scope);
  final GlossChannelDoc read = look?.apply(doc) ?? doc;
  final _Format format = _Format(
    values: values,
    names: names,
    nowMs: nowMs,
    animations: animations,
    emoji: emoji,
    glyphs: glyphs,
  );
  final GlossLineRender hover = format.line(read.card.join('\n'));
  ChannelBody body(McSpan style) => ChannelBody.of(
    read,
    filtered.message ?? '',
    viewer: viewer,
    style: style,
    mentions: mentions,
    item: channelItem(names),
    emoji: emoji,
    glyphs: glyphs,
    scope: scope,
    nowMs: nowMs,
  );
  final bool mentioned = visible && body(const McSpan(text: '')).mentioned;
  final ({GlossLineRender render, List<ChatSpan> spans}) written = visible
      ? format.message(
          mentioned ? read.mentions.messageFormat : read.format,
          card: read.card.join('\n'),
          body: (McSpan style) => body(style).spans,
        )
      : (render: format.line(''), spans: const <ChatSpan>[]);
  return ChannelPreview(
    render: written.render,
    spans: written.spans,
    mentioned: mentioned,
    visible: visible,
    hover: hover,
    dropped: filtered.message == null,
    sent: filtered.message ?? '',
    throttle: sending.throttle,
    look: look?.id,
    filterNotice: filtered.notice,
  );
}

/// The format of a channel. The message and the tags for the pointer stand in
/// it as characters that no client can type, until its colours are known.
final class _Format {
  _Format({
    required this._values,
    required this._names,
    required this.nowMs,
    required this.animations,
    required this.emoji,
    required this.glyphs,
  });

  final Map<String, Object> _values;
  final GlossNamesCatalog _names;
  final int nowMs;
  final GlossAnimationResolver animations;
  final GlossEmojiResolver emoji;
  final GlyphFunctions glyphs;

  static const String _message = '\uFDD2', _open = '\uFDD3';
  static const String _number = '\uFDD4', _close = '\uFDD5';

  static final RegExp _tags = RegExp(
    '''<(hover|click):((?:'[^']*'|"[^"]*"|[^>'"])*)>|</(?:hover|click)>''',
    caseSensitive: false,
  );
  static final RegExp _marks = RegExp('$_message|$_open(\\d+)$_number|$_close');
  static final RegExp _card = RegExp(r'\{\{\s*card\s*\}\}');

  GlossLineRender line(String raw) => renderGlossLine(
    raw,
    nowMs: nowMs,
    richText: true,
    expressionSamples: GlossTextExpressionSamples(
      values: <String, Object>{..._values, 'message': _message},
      names: _names,
      glyphs: glyphs,
    ),
    animations: animations,
    emoji: emoji,
  );

  ({GlossLineRender render, List<ChatSpan> spans}) message(
    String format, {
    required String card,
    required List<ChatSpan> Function(McSpan style) body,
  }) {
    final List<ChatTouch> touches = <ChatTouch>[];
    final GlossLineRender parsed = line(
      format
          .replaceAllMapped(_tags, (Match tag) {
            if (tag[1] == null) return _close;
            touches.add(_touch(tag[1]!, tag[2]!, card));
            return '$_open${touches.length - 1}$_number';
          })
          .replaceAll(_card, card),
    );
    final List<GlossTextPiece> pieces = <GlossTextPiece>[];
    final List<ChatSpan> spans = <ChatSpan>[];
    final List<ChatTouch> around = <ChatTouch>[];
    void add(McSpan span, ChatTouch? touch, [GlossTextPiece? piece]) {
      if (span.text.isEmpty) return;
      pieces.add(piece ?? GlossTextRun(span));
      spans.add((span: span, touch: touch ?? around.lastOrNull));
    }

    for (final GlossTextPiece piece in parsed.pieces) {
      final McSpan span = switch (piece) {
        GlossTextRun(:final McSpan span) => span,
        GlossPlaceholderChip(:final String token, :final McSpan style) ||
        GlossMetricChip(
          :final String token,
          :final McSpan style,
        ) => style.withText(token),
      };
      if (piece is! GlossTextRun) {
        add(span, null, piece);
        continue;
      }
      int cursor = 0;
      for (final RegExpMatch mark in _marks.allMatches(span.text)) {
        add(span.withText(span.text.substring(cursor, mark.start)), null);
        cursor = mark.end;
        if (mark[1] case final String number) {
          around.add(touches[int.parse(number)].within(around.lastOrNull));
        } else if (mark[0] == _close) {
          if (around.isNotEmpty) around.removeLast();
        } else {
          for (final ChatSpan part in body(span)) {
            add(part.span, part.touch?.within(around.lastOrNull));
          }
        }
      }
      add(span.withText(span.text.substring(cursor)), null);
    }
    return (
      spans: List<ChatSpan>.unmodifiable(spans),
      render: GlossLineRender(
        pieces: List<GlossTextPiece>.unmodifiable(pieces),
        usedAnimations: parsed.usedAnimations,
        missingAnimations: parsed.missingAnimations,
        placeholders: parsed.placeholders,
        metrics: parsed.metrics,
        expressions: parsed.expressions,
        expressionErrors: parsed.expressionErrors,
        renderedText: <String>[
          for (final ChatSpan part in spans) part.span.text,
        ].join(),
        particleSpans: parsed.particleSpans,
        particleSpanError: parsed.particleSpanError,
      ),
    );
  }

  ChatTouch _touch(String tag, String arguments, String card) {
    final int colon = arguments.indexOf(':');
    final String action = colon < 0 ? arguments : arguments.substring(0, colon);
    final String value = colon < 0
        ? ''
        : _unquoted(arguments.substring(colon + 1));
    String plain() => line(value).plainText;
    return switch ((tag.toLowerCase(), action.toLowerCase())) {
      ('hover', 'show_text') => ChatTouch(
        tip: line(value.replaceAll(_card, card)),
      ),
      ('click', 'open_url') => ChatTouch(url: plain()),
      ('click', 'suggest_command' || 'run_command') => ChatTouch(
        command: plain(),
      ),
      _ => const ChatTouch(),
    };
  }

  static String _unquoted(String text) =>
      text.length > 1 &&
          (text.startsWith("'") && text.endsWith("'") ||
              text.startsWith('"') && text.endsWith('"'))
      ? text.substring(1, text.length - 1)
      : text;
}

bool _matches(Object? raw, _ChannelScope scope) {
  if (raw == null) return true;
  if (raw is bool) return raw;
  if (raw is! String) return false;
  try {
    final Object? condition = previewShowExpression(raw);
    if (condition == null) return true;
    if (condition is bool) return condition;
    return evalBool(parsePreviewExpr(condition as String), scope);
  } on PExprException {
    return false;
  }
}

GlossChannelVariant? _selected(GlossChannelDoc doc, _ChannelScope scope) {
  final List<GlossChannelVariant> variants =
      List<GlossChannelVariant>.of(doc.variants)
        ..sort((GlossChannelVariant first, GlossChannelVariant second) {
          final int priority = second.priority.compareTo(first.priority);
          return priority != 0 ? priority : first.id.compareTo(second.id);
        });
  for (final GlossChannelVariant variant in variants) {
    if (_matches(variant.when, scope)) return variant;
  }
  return null;
}

final class _ChannelScope extends PExprScope {
  _ChannelScope(this.delegate);
  final GlossConditionContext delegate;
  @override
  Object? variable(String name) => delegate.variable(name);
  @override
  Object? call(String name, List<Object?> args) =>
      delegate.call(name, switch (args.firstOrNull) {
        'sender' => <Object?>['source', ...args.skip(1)],
        'recipient' => <Object?>['subject', ...args.skip(1)],
        _ => args,
      });
}
