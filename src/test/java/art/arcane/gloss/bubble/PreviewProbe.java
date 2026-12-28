package art.arcane.gloss.bubble;

import art.arcane.gloss.doc.DocumentParsers;
import art.arcane.gloss.editor.PreviewScope;
import art.arcane.gloss.editor.PreviewVectors;
import art.arcane.gloss.particle.ParticleText;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;

public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(motion(), wrap(), stack(), shimmer(), choice());
  }

  private static PreviewVectors motion() {
    PreviewVectors topic = PreviewVectors.topic("bubble-motion");
    List<BubbleStyleDoc.Motion> motions = List.of(new BubbleStyleDoc.Motion(null, null, null, null),
        new BubbleStyleDoc.Motion(new BubbleStyleDoc.Axis("sin(t*pi*2)*0.5", "t*2+stackY", "-t"),
            new BubbleStyleDoc.Axis("1+t", "clamp(remaining*2,0,1)", "1"),
            new BubbleStyleDoc.Axis("0", "t*720-90", "seed*360"), "clamp(remaining*4,0,1)"),
        new BubbleStyleDoc.Motion(new BubbleStyleDoc.Axis("t*100-20", "lineCount*0.1", "ageMs/lifetimeMs+stackIndex/stackCount"),
            new BubbleStyleDoc.Axis("1/(stackIndex-1)", "-1", "t"), null, "2"));
    int[] stack = {3, 2, 1};
    double distance = BubbleStyleDoc.DEFAULTS.stackDistance();
    for (BubbleStyleDoc.Motion motion : motions) {
      ChatBubblesService.SenderState state = said(stack, motion, distance);
      for (int index = 0; index < 2; index++) {
        ChatBubblesService.BubbleRecord bubble = state.live.get(index);
        for (long age : new long[] {0, 50, 1000, 2500, 3700, 4900, 4990, bubble.durationMs, bubble.durationMs + 40}) {
          BubbleMotionPlan.BubbleMotionContext moment = ChatBubblesService.motionContext(state, bubble, bubble.durationMs - age);
          BubbleMotionPlan.BubbleMotionSample sample = bubble.motion.sample(moment);
          topic.add("motion", motion, "lifetimeMs", bubble.durationMs, "stack", stack, "distance", distance, "index", index,
              "seed", bubble.seed, "ageMs", age, "stackY", moment.stackY(),
              "at", new double[] {sample.translationX(), sample.translationY(), sample.translationZ()},
              "shown", sample.presentation());
        }
      }
    }
    return topic;
  }

  /** One player's bubbles of so many lines each, the oldest first. */
  private static ChatBubblesService.SenderState said(int[] lines, BubbleStyleDoc.Motion motion, double distance) {
    ChatBubblesService.SenderState state = new ChatBubblesService.SenderState();
    for (int count : lines) {
      state.add(bubble(count, motion, BubbleStyleDoc.DEFAULTS.shimmer(), List.of("message"), distance));
    }
    return state;
  }

  private static ChatBubblesService.BubbleRecord bubble(int lineCount, BubbleStyleDoc.Motion motion, BubbleStyleDoc.Shimmer shimmer,
                                                        List<String> lines, double distance) {
    BubbleStyleDoc style = BubbleStyleDoc.DEFAULTS;
    return new ChatBubblesService.BubbleRecord(null, null, style.offset(), BubbleMotionPlan.compile(motion),
        BubbleShimmerPlan.compile(shimmer), true, 0L, style.maxAliveMs(), style.maxAliveMs(), lineCount, 0.25D, style.prefix(),
        style.format(), "message", style.wordWrapChars(), lines, new ParticleText.Rendered("message", List.of()), distance);
  }

  private static PreviewVectors wrap() {
    PreviewVectors topic = PreviewVectors.topic("bubble-wrap");
    String[] texts = {"hello world this is a long message that must be wrapped", "short", "",
        "supercalifragilisticexpialidocious_and_more_text_without_space",
        "§cred §lbold words and §rplain ones that wrap around here",
        "two  spaces   here and more words to come now", "line one\nline two is longer than twelve", " leading"};
    for (String text : texts) {
      for (int width : new int[] {1, 12, 32}) {
        topic.add("prefix", "§7Alex: ", "text", text, "width", width, "lines",
            BubbleTextBlock.wrap("§7Alex: ", text, width));
      }
    }
    return topic;
  }

  private static PreviewVectors stack() {
    PreviewVectors topic = PreviewVectors.topic("bubble-stack");
    for (int[] stack : new int[][] {{1}, {1, 1}, {3, 1, 2}, {1, 4, 1, 1}, {2, 2, 2}}) {
      for (double distance : new double[] {BubbleStyleDoc.DEFAULTS.stackDistance(), 1, -0.2}) {
        ChatBubblesService.SenderState state = said(stack, BubbleStyleDoc.DEFAULTS.motion(), distance);
        topic.add("distance", distance, "stack", stack, "y", state.live.stream()
            .map(bubble -> ChatBubblesService.motionContext(state, bubble, bubble.durationMs).stackY()).toList());
      }
    }
    return topic;
  }

  private static PreviewVectors shimmer() {
    PreviewVectors topic = PreviewVectors.topic("bubble-shimmer");
    List<String> lines = List.of("§bhello §lworld", "again");
    List<BubbleStyleDoc.Shimmer> shimmers = new ArrayList<>(
        List.of(new BubbleStyleDoc.Shimmer(true, true, "#12ab9f", 4, 900L, 100L, 300L)));
    for (boolean spawn : new boolean[] {true, false}) {
      for (boolean flyAway : new boolean[] {true, false}) {
        shimmers.add(new BubbleStyleDoc.Shimmer(spawn, flyAway, null, null, null, null, null));
      }
    }
    for (BubbleStyleDoc.Shimmer shimmer : shimmers) {
      ChatBubblesService.BubbleRecord bubble = bubble(lines.size(), BubbleStyleDoc.DEFAULTS.motion(), shimmer, lines,
          BubbleStyleDoc.DEFAULTS.stackDistance());
      for (long age : new long[] {0, 99, 100, 399, 400, 450, 750, 1100, 1101, 4299, 4300, 4650, 4700, 4900, bubble.durationMs}) {
        List<String> shown = bubble.frameAt(age);
        long band = bubble.shimmerFrame.bandIndex();
        topic.add("shimmer", shimmer, "lifetimeMs", bubble.durationMs, "ageMs", age,
            "band", band == BubbleShimmerPlan.NO_BAND ? null : band, "lines", shown);
      }
    }
    return topic;
  }

  private static PreviewVectors choice() {
    PreviewVectors topic = PreviewVectors.topic("bubble-choice");
    record Style(String id, int priority, String when) {
    }
    List<Style> many = List.of(new Style("zeta", 20, "subject.op"), new Style("alpha", 20, "subject.op"),
        new Style("B", 20, "subject.op"), new Style("nether", 50, "subject.world == 'world_nether'"),
        new Style("chosen", 0, null), new Style("default", 0, null));
    for (List<Style> known : List.of(many, List.of(new Style("nether", 50, "subject.world == 'world_nether'")))) {
      Map<String, BubbleStyleDoc> documents = new HashMap<>();
      for (Style style : known) {
        documents.put(style.id(), DocumentParsers.parseJson(style.id(), "{\"schemaVersion\":"
            + BubbleStyleDoc.CURRENT_SCHEMA_VERSION + ",\"revision\":1" + (style.when() == null ? ""
            : ",\"select\":{\"priority\":" + style.priority() + ",\"when\":\"" + style.when() + "\"}") + "}",
            BubbleStyleDoc.class));
      }
      Map<String, BubbleStyles.CompiledStyle> compiled = BubbleStyles.compile(documents);
      for (String chosen : new String[] {null, "chosen", "gone"}) {
        for (boolean allowed : new boolean[] {true, false}) {
          for (Map<String, Object> values : List.<Map<String, Object>>of(
              Map.of("subject.op", true, "subject.world", "world"),
              Map.of("subject.op", true, "subject.world", "world_nether"),
              Map.of("subject.op", false, "subject.world", "world"))) {
            topic.add("styles", known, "chosen", chosen, "allowed", allowed, "values", new TreeMap<>(values), "style",
                BubbleStyles.resolveStyleId(chosen, permission -> allowed, compiled, PreviewScope.of(values),
                    PreviewScope.IGNORED));
          }
        }
      }
    }
    return topic;
  }
}
