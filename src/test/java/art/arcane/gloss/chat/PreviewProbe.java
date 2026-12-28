package art.arcane.gloss.chat;

import art.arcane.gloss.doc.DocumentParsers;
import art.arcane.gloss.editor.PreviewLooks;
import art.arcane.gloss.editor.PreviewScope;
import art.arcane.gloss.editor.PreviewText;
import art.arcane.gloss.editor.PreviewVectors;
import art.arcane.gloss.util.common.TextUtils;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import java.util.UUID;

/** The plugin's chat channels for the web editor's comparison. */
public final class PreviewProbe {
  private static final String HEAD = "{\"schemaVersion\":2,\"revision\":1,";

  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(looks(), choice(), throttle(), body());
  }

  private static ChannelRuntime channel(String id, JsonObject document) {
    return ChannelRuntime.of(id, DocumentParsers.parseJson(id, document.toString(), ChannelDoc.class));
  }

  private static JsonObject json(String rest) {
    return JsonParser.parseString(HEAD + rest + "}").getAsJsonObject();
  }

  private static PreviewVectors looks() {
    PreviewVectors vectors = PreviewVectors.topic("channel-looks");
    JsonObject document = PreviewLooks.document(HEAD
      + "\"channel\":{\"name\":\"global\"},\"format\":\"base\",<looks>}", "\"format\":\"<id>\"");
    ChannelRuntime channel = channel("global", document);
    PreviewLooks.add(vectors, "", document, scope -> {
      String format = channel.selected(scope, PreviewScope.IGNORED).doc().format();
      return format.equals("base") ? "" : format;
    });
    return vectors;
  }

  private static PreviewVectors choice() {
    PreviewVectors vectors = PreviewVectors.topic("channel-choice");
    String format = ",\"format\":\"x\"";
    JsonObject trade = json("\"channel\":{\"name\":\"trade\",\"priority\":-5}" + format);
    JsonObject global = json("\"channel\":{\"name\":\"global\",\"default\":true,\"priority\":7}" + format);
    JsonObject local = json("\"channel\":{\"name\":\"local\",\"default\":true,\"priority\":3}" + format);
    JsonObject party = json("\"channel\":{\"name\":\"party\",\"default\":true,\"priority\":3}" + format);
    JsonObject plain = json("\"channel\":{\"name\":\"plain\"}" + format);
    for (Map<String, JsonObject> documents : List.of(Map.<String, JsonObject>of(), Map.of("trade", trade, "plain", plain),
      Map.of("trade", trade, "global", global), Map.of("trade", trade, "global", global, "local", local, "party", party))) {
      TreeMap<String, JsonObject> sorted = new TreeMap<>(documents);
      List<ChannelRuntime> channels = new ArrayList<>();
      sorted.forEach((id, document) -> channels.add(channel(id, document)));
      ChannelRuntime chosen = ChannelService.selectDefault(channels);
      vectors.add("documents", sorted, "chosen", chosen == null ? null : chosen.id());
    }
    return vectors;
  }

  private static PreviewVectors throttle() {
    PreviewVectors vectors = PreviewVectors.topic("chat-throttle");
    List<Sent> sent = List.of(new Sent(0, "hi"), new Sent(100, "hello"), new Sent(500, "hi"), new Sent(1_000, "hi"),
      new Sent(1_600, "hi"), new Sent(2_200, "other"), new Sent(2_800, "hi"), new Sent(7_900, "hi"), new Sent(8_400, "hi"));
    for (ChannelDoc.Throttle settings : List.of(ChannelDoc.Throttle.DEFAULTS, new ChannelDoc.Throttle(100, 3, 0),
      new ChannelDoc.Throttle(0, 1, 0), new ChannelDoc.Throttle(20, 1, 12))) {
      ChatThrottle throttle = new ChatThrottle();
      List<Object> verdicts = new ArrayList<>();
      for (Sent message : sent) {
        verdicts.add(throttle.check(new UUID(0, 1), message.text(), message.timeMs(), settings));
      }
      vectors.add("throttle", settings, "sent", sent, "verdicts", verdicts);
    }
    return vectors;
  }

  private record Sent(long timeMs, String text) {
  }

  private static PreviewVectors body() {
    PreviewVectors vectors = PreviewVectors.topic("chat-body");
    JsonObject standard = json("\"channel\":{\"name\":\"global\"},\"format\":\"x\"");
    JsonObject own = json("""
      "channel":{"name":"global"},"format":"x","mentions":{"pattern":"!{name}!","render":"<{{ mention.name }}|{{ mention.username }}>"},
      "items":{"token":"(hand)","render":"{{ item.name }}/{{ item.id }}/{{ item.amount }}/{{ item.countSuffix }}/{{ item.other }}"},
      "links":{"render":"{{ link.host }}|{{ link.url }}"}
      """);
    JsonObject off = json("\"channel\":{\"name\":\"global\"},\"format\":\"x\",\"mentions\":{\"enabled\":false},"
      + "\"items\":{\"enabled\":false},\"links\":{\"enabled\":false}");
    ChatBody.Item sword = new ChatBody.Item("minecraft:diamond_sword", "Cleaver <3", 1);
    ChatBody.Item stack = new ChatBody.Item("minecraft:stone", "Stone", 12);
    String[] messages = {"plain", "@Steve hi", "[item]@Steve", "a@Steve", "(@steve)", "https://x.y/@Steve", "@@Steve",
      "<b>@Steve", "look [item] [item]", "see https://Volmit.com/docs?a=1 now", "www.example.org/x", "http://bad host",
      "@Alex and @Steve_", "@SteveSteveSteveSteve", "!Steve! (hand)", "", "https://[x"};
    for (JsonObject document : List.of(standard, own, off)) {
      ChannelRuntime channel = channel("global", document);
      for (String message : messages) {
        for (ChatBody.Item item : new ChatBody.Item[]{sword, stack, null}) {
          if (item != sword && !message.contains("[item]") && !message.contains("(hand)")) {
            continue;
          }
          ChatBody.Body body = ChatBody.render(channel, message,
            new ChatBody.Context(null, null, "Steve", item == stack ? "" : "&6Steve", true, true, true, true, item));
          vectors.add("document", document, "message", message, "viewer", "Steve", "displayName",
            item == stack ? "" : "&6Steve", "item", item, "shown", PreviewText.runs(TextUtils.parse(body.text())), "mentioned", body.mentioned());
        }
      }
    }
    return vectors;
  }
}
