package art.arcane.gloss.board;

import art.arcane.gloss.editor.PreviewLooks;
import art.arcane.gloss.editor.PreviewScope;
import art.arcane.gloss.editor.PreviewText;
import art.arcane.gloss.editor.PreviewVectors;
import com.github.retrooper.packetevents.protocol.score.FixedScoreFormat;
import com.github.retrooper.packetevents.protocol.score.ScoreFormat;
import com.github.retrooper.packetevents.protocol.score.StyledScoreFormat;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import java.util.function.UnaryOperator;

/** The plugin's sidebar for the web editor's comparison. */
public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(looks(), choice(), pages(), rows());
  }

  private static PreviewVectors looks() {
    PreviewVectors vectors = PreviewVectors.topic("board-looks");
    JsonObject document = PreviewLooks.document("""
      {"schemaVersion":2,"revision":1,"presentation":{"title":"","lines":[{"text":"x"}]},<looks>}
      """, "\"presentation\":{\"title\":\"<id>\",\"lines\":[{\"text\":\"x\"}]}");
    GlossBoardMeta board = board("own", document);
    PreviewLooks.add(vectors, "", document,
      scope -> board.activeProfile(scope, PreviewScope.IGNORED).presentation().title());
    return vectors;
  }

  private static PreviewVectors choice() {
    PreviewVectors vectors = PreviewVectors.topic("board-choice");
    Map<String, JsonObject> documents = new TreeMap<>(Map.of(
      "zeta", select(4, "true", ""), "alpha", select(4, "viewer.health > 5", ""),
      "hidden", select(50, "true", ",\"show\":\"false\""), "broken", select(20, "1 / (viewer.health - 4) > 5", "")));
    List<GlossBoardMeta> boards = new ArrayList<>();
    documents.forEach((id, document) -> boards.add(board(id, document)));
    for (double health : new double[]{20, 4}) {
      vectors.add("documents", documents, "health", health, "chosen",
        BoardService.selectBoardId(boards, PreviewScope.of(Map.of("viewer.health", health))));
    }
    return vectors;
  }

  private static JsonObject select(int priority, String when, String rest) {
    return JsonParser.parseString("""
      {"schemaVersion":2,"revision":1,"presentation":{"title":"x","lines":[{"text":"x"}]},
       "select":{"priority":%d,"when":"%s"}%s}
      """.formatted(priority, when, rest)).getAsJsonObject();
  }

  private static GlossBoardMeta board(String id, JsonObject document) {
    return GlossBoardMeta.fromDoc(id, BoardDoc.parse(id, document.toString()));
  }

  private static PreviewVectors pages() {
    PreviewVectors vectors = PreviewVectors.topic("board-pages");
    JsonObject document = JsonParser.parseString("""
      {"schemaVersion":2,"revision":1,"presentation":{"title":"x","lines":[{"text":"base"}],"layout":{
        "sections":{"top":[{"text":"one"},{"section":"inner","show":"viewer.health > 5"}],"inner":[{"text":"two"},{"text":"three","show":"viewer.health > 10"}]},
        "pages":[{"id":"first","lines":[{"section":"top"},{"text":"end"}],"durationTicks":40},
          {"id":"second","lines":[{"text":"second"}],"show":"viewer.health > 5"},
          {"id":"third","title":"own","lines":[{"text":"third"},{"section":"inner"}],"durationTicks":1}]}}}
      """).getAsJsonObject();
    for (double health : new double[]{20, 8, 4}) {
      for (long tick : new long[]{0, 39, 40, 139, 140, 141, 180, 1_000_000}) {
        shown(vectors, document, health, tick);
      }
    }
    StringBuilder rows = new StringBuilder("{\"text\":\"first\",\"show\":\"viewer.health > 5\"}");
    for (int row = 0; row < 17; row++) {
      rows.append(",{\"text\":\"row ").append(row).append("\"}");
    }
    JsonObject tall = JsonParser.parseString("{\"schemaVersion\":2,\"revision\":1,\"presentation\":{\"title\":\"x\",\"lines\":["
      + rows + "]}}").getAsJsonObject();
    shown(vectors, tall, 20, 0);
    shown(vectors, tall, 4, 0);
    return vectors;
  }

  private static void shown(PreviewVectors vectors, JsonObject document, double health, long tick) {
    PreviewScope scope = PreviewScope.of(Map.of("viewer.health", health));
    GlossBoardMeta board = board("pages", document);
    GlossBoardMeta.ActiveProfile profile = board.activeProfile(scope, PreviewScope.IGNORED);
    BoardLayout.Page page = profile.presentation().layout().page(scope, PreviewScope.IGNORED, tick);
    GlossBoardMeta.RenderPlan plan = board.renderPlan(profile.id(), profile.presentation(), 0, BoardLayout.MAX_AUTHORED_ROWS,
      UnaryOperator.identity(), page);
    List<String> texts = new ArrayList<>();
    for (int row : plan.visibleRows(scope, PreviewScope.IGNORED, BoardService.MAX_LINES)) {
      texts.add(plan.rawLine(row));
    }
    vectors.add("document", document, "health", health, "tick", tick, "title", plan.rawTitle(), "lines", texts);
  }

  private static PreviewVectors rows() {
    PreviewVectors vectors = PreviewVectors.topic("board-score");
    for (BoardLineFormat format : BoardLineFormat.values()) {
      for (String value : new String[]{null, "", "&a12", "&lbold", "plain"}) {
        vectors.add("format", format.wireName(), "value", value, "score", score(format.scoreFormat(value)));
      }
    }
    return vectors;
  }

  private static Score score(ScoreFormat format) {
    return switch (format) {
      case FixedScoreFormat fixed -> new Score(false, null, PreviewText.runs(fixed.getValue()));
      case StyledScoreFormat styled -> new Score(true, styled.getStyle().color() == null ? null
        : styled.getStyle().color().asHexString(), null);
      default -> new Score(false, null, null);
    };
  }

  /** The number in {@code color}, white without one, or {@code text} in its place; neither leaves the column empty. */
  private record Score(boolean number, String color, List<Object> text) {
  }
}
