package art.arcane.gloss.surface;

import art.arcane.gloss.doc.DocumentParsers;
import art.arcane.gloss.editor.PreviewLooks;
import art.arcane.gloss.editor.PreviewScope;
import art.arcane.gloss.editor.PreviewVectors;
import art.arcane.volmlib.util.hud.HudComposer;
import art.arcane.volmlib.util.hud.HudSlot;
import art.arcane.volmlib.util.hud.HudStampedSegment;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;

/** What the plugin shows on the screen of a player, for the web editor's comparison. */
public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(looks(), choice(), groups(), progress(), titles(), times(), queue(), policies(), hud(),
      PreviewVectors.topic("surface-choices").add("colors", SurfaceDoc.COLORS, "styles", SurfaceDoc.STYLES, "triggers",
        SurfaceDoc.TRIGGERS, "fadeInTicks", SurfaceDoc.DEFAULT_FADE_IN_TICKS, "stayTicks", SurfaceDoc.DEFAULT_STAY_TICKS,
        "fadeOutTicks", SurfaceDoc.DEFAULT_FADE_OUT_TICKS));
  }

  private static PreviewVectors looks() {
    PreviewVectors vectors = PreviewVectors.topic("surface-looks");
    JsonObject document = PreviewLooks.document("""
      {"schemaVersion":1,"revision":1,"surface":"actionbar","presentation":{"text":"base"},<looks>}
      """, "\"presentation\":{\"text\":\"<id>\"}");
    SurfaceRuntime runtime = runtime("own", document);
    PreviewLooks.add(vectors, "", document, scope -> {
      String id = runtime.profile(scope, PreviewScope.IGNORED).id();
      return id.equals("base") ? "" : id;
    });
    return vectors;
  }

  private static PreviewVectors choice() {
    PreviewVectors vectors = PreviewVectors.topic("surface-choice");
    Map<String, JsonObject> documents = new TreeMap<>(Map.of(
      "zeta", bar("actionbar", 4, "true", ""),
      "alpha", bar("actionbar", 4, "viewer.health > 5", ""),
      "hidden", bar("actionbar", 50, "true", ",\"show\":\"false\""),
      "triggered", bar("actionbar", 60, "true", ",\"automatic\":false"),
      "broken", bar("actionbar", 20, "1 / (viewer.health - 4) > 5", ""),
      "unselected", JsonParser.parseString("""
        {"schemaVersion":1,"revision":1,"surface":"actionbar","presentation":{"text":"x"}}
        """).getAsJsonObject()));
    for (double health : new double[]{20, 4}) {
      vectors.add("documents", documents, "health", health, "chosen",
        SurfaceRuntime.pick(runtimes(documents), PreviewScope.of(Map.of("viewer.health", health)), PreviewScope.IGNORED)
          .map(SurfaceRuntime::id).orElse(null));
    }
    return vectors;
  }

  private static PreviewVectors groups() {
    PreviewVectors vectors = PreviewVectors.topic("surface-groups");
    Map<String, JsonObject> documents = new TreeMap<>(Map.of(
      "zeta", bar("bossbar", 4, "true", ""),
      "alpha", bar("bossbar", 4, "viewer.health > 5", ""),
      "quest", bar("bossbar", 1, "true", ",\"group\":\"quests\""),
      "event", bar("bossbar", 7, "viewer.health > 5", ",\"group\":\"quests\""),
      "triggered", bar("bossbar", 60, "true", ",\"automatic\":false"),
      "raid", bar("bossbar", 3, "true", ",\"group\":\"raids\"")));
    for (double health : new double[]{20, 4}) {
      for (Set<String> taken : List.of(Set.<String>of(), Set.of("raids"))) {
        Map<String, String> chosen = new TreeMap<>();
        SurfaceRuntime.pickByGroup(runtimes(documents), PreviewScope.of(Map.of("viewer.health", health)),
          PreviewScope.IGNORED, taken::contains).forEach((group, runtime) -> chosen.put(group, runtime.id()));
        vectors.add("documents", documents, "health", health, "taken", taken, "chosen", chosen);
      }
    }
    return vectors;
  }

  private static JsonObject bar(String surface, int priority, String when, String rest) {
    String text = surface.equals("bossbar") ? "title" : "text";
    return JsonParser.parseString("{\"schemaVersion\":1,\"revision\":1,\"surface\":\"" + surface + "\",\"presentation\":{\""
      + text + "\":\"x\"},\"select\":{\"priority\":" + priority + ",\"when\":\"" + when + "\"}" + rest + "}").getAsJsonObject();
  }

  private static List<SurfaceRuntime> runtimes(Map<String, JsonObject> documents) {
    List<SurfaceRuntime> runtimes = new ArrayList<>();
    documents.forEach((id, document) -> runtimes.add(runtime(id, document)));
    return runtimes;
  }

  private static SurfaceRuntime runtime(String id, JsonObject document) {
    return SurfaceRuntime.compile(id, DocumentParsers.parseJson(id, document.toString(), SurfaceDoc.class));
  }

  private static PreviewVectors progress() {
    PreviewVectors vectors = PreviewVectors.topic("surface-progress");
    for (String progress : new String[]{null, "0.5", "viewer.health / 20", "2", "-1", "viewer.health / 0", "'half'",
      "missing.value", "true"}) {
      JsonObject document = bar("bossbar", 1, "true", "");
      if (progress != null) {
        document.getAsJsonObject("presentation").addProperty("progress", progress);
      }
      vectors.add("progress", progress, "health", 4D, "value", runtime("own", document)
        .profile(PreviewScope.of(Map.of()), PreviewScope.IGNORED).progress(PreviewScope.of(Map.of("viewer.health", 4D))));
    }
    return vectors;
  }

  private static PreviewVectors titles() {
    PreviewVectors vectors = PreviewVectors.topic("title-trigger");
    List<String> presentations = new ArrayList<>(List.of("\"title\":\"x\"", "\"title\":\"x\",\"stayTicks\":0,\"repeatTicks\":1,\"trigger\":\" Repeat \"",
      "\"title\":\"x\",\"fadeInTicks\":0,\"stayTicks\":60,\"fadeOutTicks\":0,\"trigger\":\"repeat\"",
      "\"title\":\"x\",\"fadeInTicks\":0,\"stayTicks\":0,\"fadeOutTicks\":0"));
    for (String trigger : SurfaceDoc.TRIGGERS) {
      presentations.add("\"title\":\"x\",\"fadeInTicks\":5,\"stayTicks\":30,\"repeatTicks\":60,\"trigger\":\"" + trigger + "\"");
      presentations.add("\"title\":\"x\",\"stayTicks\":70,\"repeatTicks\":20,\"trigger\":\"" + trigger + "\"");
    }
    for (String presentation : presentations) {
      JsonObject document = JsonParser.parseString("""
        {"schemaVersion":1,"revision":1,"surface":"title","presentation":{%s}}
        """.formatted(presentation)).getAsJsonObject();
      SurfaceDoc.Presentation times = runtime("own", document).profile(PreviewScope.of(Map.of()), PreviewScope.IGNORED).presentation();
      TitleTrigger title = new TitleTrigger();
      Object[][] steps = {{0L, "welcome", "base"}, {20L, "welcome", "base"}, {60L, "welcome", "base"},
        {100L, "welcome", "vip"}, {120L, null, null}, {140L, "welcome", "vip"}, {160L, "other", "base"},
        {180L, "welcome", "base"}, {239L, "welcome", "base"}, {240L, "welcome", "base"}};
      List<Object> shown = new ArrayList<>();
      for (Object[] step : steps) {
        if (step[1] == null) {
          title.forget();
          shown.add(new Armed((Long) step[0], null, null, false));
        } else {
          shown.add(new Armed((Long) step[0], (String) step[1], (String) step[2],
            title.arm((String) step[1], (String) step[2], times.trigger(), times.repeatEveryTicks(), (Long) step[0])));
        }
      }
      vectors.add("document", document, "trigger", times.trigger(), "repeatTicks", times.repeatEveryTicks(), "showTicks",
        times.showTicks(SurfaceKind.TITLE), "steps", shown);
    }
    return vectors;
  }

  private static PreviewVectors times() {
    PreviewVectors vectors = PreviewVectors.topic("surface-times");
    for (String kind : new String[]{"actionbar", "bossbar"}) {
      for (String ttl : new String[]{"", ",\"ttlTicks\":35", ",\"ttlTicks\":0", ",\"ttlTicks\":90000"}) {
        JsonObject document = JsonParser.parseString("""
          {"schemaVersion":1,"revision":1,"surface":"%s","presentation":{"%s":"x"%s}}
          """.formatted(kind, kind.equals("actionbar") ? "text" : "title", ttl)).getAsJsonObject();
        SurfaceRuntime runtime = runtime("own", document);
        vectors.add("document", document, "showTicks",
          runtime.profile(PreviewScope.of(Map.of()), PreviewScope.IGNORED).presentation().showTicks(runtime.kind()));
      }
    }
    return vectors;
  }

  private record Armed(long tick, String surface, String look, boolean shown) {
  }

  private static PreviewVectors queue() {
    PreviewVectors vectors = PreviewVectors.topic("surface-queue");
    run(vectors, new SurfaceDispatchPolicy(null, null, null, null, null, null, null),
      new Offer(0, "a", "one", 0, 40), new Offer(10, "b", "two", 0, 40), new Offer(60, "c", "three", 0, 10));
    run(vectors, new SurfaceDispatchPolicy("queue", "higher", 2, "reject", 0, "none", 60),
      new Offer(0, "a", "one", 5, 40), new Offer(5, "b", "two", 5, 40), new Offer(6, "c", "three", 1, 40),
      new Offer(7, "d", "four", 1, 40), new Offer(8, "e", "five", 9, 20), new Offer(30, "f", "six", 0, 10),
      new Offer(200, "g", "seven", 0, 10));
    run(vectors, new SurfaceDispatchPolicy("queue", "never", 2, "drop-oldest", 0, "none", 1200),
      new Offer(0, "a", "one", 0, 40), new Offer(1, "b", "two", 9, 40), new Offer(2, "c", "three", 9, 40),
      new Offer(3, "d", "four", 9, 40), new Offer(41, "e", "five", 9, 40), new Offer(81, "f", "six", 9, 40));
    run(vectors, new SurfaceDispatchPolicy("queue", "never", null, null, 30, "content", null),
      new Offer(0, "a", "one", 0, 40), new Offer(1, "b", "one", 0, 40), new Offer(2, "b", "two", 0, 40),
      new Offer(3, "c", "two", 0, 40), new Offer(20, "a", "three", 0, 40), new Offer(31, "a", "three", 0, 40));
    run(vectors, new SurfaceDispatchPolicy("drop", "always", null, null, 0, "purpose", null),
      new Offer(0, "a", "one", 0, 40), new Offer(1, "a", "two", 0, 40), new Offer(2, "b", "two", 0, 40),
      new Offer(40, "b", "two", 0, 40));
    return vectors;
  }

  private static void run(PreviewVectors vectors, SurfaceDispatchPolicy policy, Offer... offers) {
    SurfaceQueue<String> queue = new SurfaceQueue<>();
    List<Object> outcomes = new ArrayList<>();
    for (Offer offer : offers) {
      SurfaceQueue.Outcome outcome = queue.offer(new SurfaceQueue.Request<>(offer.purpose(), offer.content(),
        offer.priority(), offer.durationTicks(), policy, offer.content()), offer.tick());
      SurfaceQueue.Active<String> active = queue.advance(offer.tick());
      outcomes.add(new Answer(outcome, active == null ? null : active.request().content(),
        active == null ? 0 : active.startedAt(), active == null ? 0 : active.endsAt(), queue.pendingCount()));
    }
    List<Object> later = new ArrayList<>();
    long last = offers[offers.length - 1].tick();
    for (long tick = last + 5; tick <= last + 200; tick += 15) {
      SurfaceQueue.Active<String> active = queue.advance(tick);
      later.add(new Shown(tick, active == null ? null : active.request().content(), queue.pendingCount()));
    }
    vectors.add("policy", policy, "offers", List.of(offers), "answers", outcomes, "later", later);
  }

  private record Offer(long tick, String purpose, String content, int priority, int durationTicks) {
  }

  private record Answer(SurfaceQueue.Outcome outcome, String shown, long startedAt, long endsAt, int waiting) {
  }

  private record Shown(long tick, String shown, int waiting) {
  }

  private static PreviewVectors policies() {
    return PreviewVectors.topic("surface-policy").add("policy", SurfaceDispatchPolicy.DEFAULTS);
  }

  private static PreviewVectors hud() {
    PreviewVectors vectors = PreviewVectors.topic("hud-line");
    List<HudSlot> all = List.of(HudSlot.CENTER, HudSlot.LEFT, HudSlot.RIGHT);
    List<HudSlot> left = List.of(HudSlot.LEFT);
    List<HudSlot> right = List.of(HudSlot.RIGHT, HudSlot.CENTER);
    compose(vectors, 1_000, new Segment("gloss", 10, 0, 900, 200, all, "a", "\u00a7amiddle"));
    compose(vectors, 1_000, new Segment("gloss", 10, 0, 900, 200, all, "a", "one"),
      new Segment("gloss", 20, 0, 900, 200, all, "b", "two"), new Segment("gloss", 5, 0, 900, 200, all, "c", "three"),
      new Segment("gloss", 1, 0, 900, 200, all, "d", "four"));
    compose(vectors, 1_000, new Segment("gloss", 10, 500, 900, 200, left, "a", "later"),
      new Segment("gloss", 10, 100, 900, 200, left, "b", "sooner"), new Segment("other", 10, 100, 900, 200, right, "c", "other"),
      new Segment("gloss", 10, 100, 900, 200, right, "aa", "first purpose"));
    compose(vectors, 1_000, new Segment("gloss", 10, 0, 700, 200, all, "a", "expired"),
      new Segment("gloss", 9, 0, 800, 200, all, "b", "last tick"), new Segment("gloss", 8, 0, 900, 200, all, "c", "  "));
    compose(vectors, 1_000, new Segment("gloss", 10, 0, 900, 200, all, "a", "x".repeat(HudComposer.VISIBLE_BUDGET + 10)),
      new Segment("gloss", 9, 0, 900, 200, all, "b", "no room"));
    compose(vectors, 1_000, new Segment("gloss", 10, 0, 900, 200, all, "a", "x".repeat(100)),
      new Segment("gloss", 9, 0, 900, 200, all, "b", "\u00a7c" + "y".repeat(60)),
      new Segment("gloss", 8, 0, 900, 200, all, "c", "\u00a7c" + "z".repeat(50)));
    compose(vectors, 1_000);
    return vectors;
  }

  private static void compose(PreviewVectors vectors, long nowMs, Segment... segments) {
    List<HudComposer.Source> sources = new ArrayList<>();
    for (Segment segment : segments) {
      sources.add(new HudComposer.Source(segment.owner(), new HudStampedSegment(segment.priority(), segment.sinceMs(),
        segment.assertedMs(), segment.ttlMs(), segment.slots(), segment.purpose(), segment.text())));
    }
    vectors.add("nowMs", nowMs, "segments", List.of(segments), "line", HudComposer.compose(sources, nowMs));
  }

  private record Segment(String owner, int priority, long sinceMs, long assertedMs, long ttlMs, List<HudSlot> slots,
                         String purpose, String text) {
  }
}
