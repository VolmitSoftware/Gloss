import '../../logic/channel_body.dart';
import '../../logic/channel_filter_preview.dart';
import '../../logic/channel_preview.dart';
import '../../logic/channel_throttle.dart';
import '../../logic/gloss_text.dart';
import '../../model/gloss_channel.dart';
import '../../stage/hud/hud_text.dart';
import '../../stage/sample.dart';
import '../../state/editor_store.dart' show StoreOpenDocument;
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../inventory/item_attributes.dart';
import '../inventory/shown_item.dart';
import '../scoreboard/game_text.dart';
import 'channel_rows.dart' show ChatSample;

/// What becomes of a [message] that [sender] typed, for [reader], who is the
/// sample. [who] gives the permissions of the sender, null for the sample.
ChannelPreview readChannel(
  GlossChannelDoc doc,
  String message, {
  required String sender,
  required String reader,
  required GameText text,
  Sample? who,
}) {
  final Sample sample = text.context.session.sample;
  final Sample writes = who ?? sample;
  return channelPreview(
    doc,
    message: message,
    sender: sender,
    viewer: reader,
    mentions: sample.extra<bool>(WorkspaceDocKind.channel, ChatSample.mentions),
    names: text.store.workspaceNames,
    animations: text.store.workspaceAnimations,
    emoji: text.store.workspaceEmoji,
    glyphs: GameText.glyphsOf(text.store, hasPack: text.hasPack),
    sample: sample.variables,
    senderPermissions: writes.permissions,
    viewerGroups: sample.groups,
    viewerPermissions: sample.permissions,
    nowMs: text.ms,
    filterPreview: (GlossChannelDoc channel, String message) =>
        previewChannelFilters(
          channel,
          message,
          filters: text.context.session.host.filters,
        ),
  );
}

HudLine channelWords(
  ChannelPreview preview, {
  Map<Object, List<HudLine>>? tips,
  Map<Object, ChatTouch>? touches,
}) {
  ChatTouch? before;
  String? id;
  int count = touches?.length ?? 0;
  final List<HudRun> runs = <HudRun>[];
  for (final ChatSpan part in preview.spans) {
    final ChatTouch? touch = part.touch;
    if (touch == null || touches == null) {
      id = null;
    } else if (!identical(touch, before)) {
      id = 'said-${count++}';
      touches[id] = touch;
      tips?[id] = _tip(touch);
    }
    before = touch;
    runs.add(HudRun.span(part.span).tagged(id));
  }
  return HudLine(runs);
}

List<HudLine> _tip(ChatTouch touch) => switch (touch) {
  ChatTouch(:final ChatItem item?) => <HudLine>[
    HudLine.plain(ShownItem(item.id).ownName),
    ...itemAttributes(item.id),
  ],
  ChatTouch(:final GlossLineRender tip?) => HudLine.of(tip).split,
  ChatTouch(:final String url?) => <HudLine>[HudLine.plain(url)],
  _ => const <HudLine>[],
};

/// What the server answers to the one who wrote it, null when it goes through.
String? channelRefusal(ChannelPreview preview, ChannelVerdict verdict) {
  final String? words = preview.dropped
      ? '&cYour message was blocked by a chat filter.'
      : switch (verdict) {
          ChannelVerdict.ok => null,
          ChannelVerdict.tooFast =>
            '&eSlow down before sending another message.',
          ChannelVerdict.repeat => '&eYou already said that.',
        };
  return words == null ? null : '&8[&dGloss&8]: $words';
}
