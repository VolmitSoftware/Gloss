package art.arcane.gloss.editor;

import com.google.gson.Gson;
import com.google.gson.GsonBuilder;
import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonParser;
import org.junit.jupiter.api.DynamicTest;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.TestFactory;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.TreeSet;
import java.util.stream.Stream;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * The numbers in {@code src/test/resources/preview_vectors}, which the web editor's tests compare their own drawing
 * with, are what the plugin computes. Run with {@code GLOSS_WRITE_EDITOR_FIXTURES=true} to write them again.
 */
class PreviewVectorsTest {
  private static final Path DIRECTORY = Path.of("src/test/resources/preview_vectors");
  private static final boolean WRITE = "true".equals(System.getenv("GLOSS_WRITE_EDITOR_FIXTURES"));
  private static final Gson GSON = new GsonBuilder().disableHtmlEscaping().serializeNulls().create();
  /** Trigonometry differs in the last digits between processors. */
  private static final double TOLERANCE = 1.0E-6D;

  @TestFactory
  Stream<DynamicTest> everyFileHoldsWhatThePluginComputes() {
    return PreviewVectorTopics.all().stream().map(topic -> DynamicTest.dynamicTest(topic.name(), () -> {
      Path file = DIRECTORY.resolve(topic.name() + ".json");
      assertTrue(topic.cases().size() > 0, "no cases");
      if (WRITE) {
        Files.createDirectories(DIRECTORY);
        Files.writeString(file, lines(topic.cases()), StandardCharsets.UTF_8);
      }
      JsonArray written = JsonParser.parseString(Files.readString(file, StandardCharsets.UTF_8)).getAsJsonArray();
      assertEquals(written.size(), topic.cases().size(), "cases");
      for (int index = 0; index < written.size(); index++) {
        String difference = difference(written.get(index), topic.cases().get(index), "case " + index);
        assertTrue(difference == null, difference);
      }
    }));
  }

  @Test
  void noFileIsLeftFromATopicThatIsGone() throws IOException {
    TreeSet<String> names = new TreeSet<>();
    for (PreviewVectors topic : PreviewVectorTopics.all()) {
      assertTrue(names.add(topic.name() + ".json"), "topic twice: " + topic.name());
    }
    List<String> files = new ArrayList<>();
    try (Stream<Path> found = Files.list(DIRECTORY)) {
      found.map(path -> path.getFileName().toString()).sorted().forEach(files::add);
    }
    if (!WRITE) {
      assertEquals(new ArrayList<>(names), files);
    }
  }

  private static String lines(JsonArray cases) {
    StringBuilder text = new StringBuilder("[\n");
    for (int index = 0; index < cases.size(); index++) {
      text.append(GSON.toJson(cases.get(index))).append(index + 1 < cases.size() ? ",\n" : "\n");
    }
    return text.append("]\n").toString();
  }

  private static String difference(JsonElement written, JsonElement computed, String path) {
    if (written.isJsonObject() && computed.isJsonObject()) {
      if (!written.getAsJsonObject().keySet().equals(computed.getAsJsonObject().keySet())) {
        return path + ": " + written + " and " + computed;
      }
      for (String key : written.getAsJsonObject().keySet()) {
        String nested = difference(written.getAsJsonObject().get(key), computed.getAsJsonObject().get(key),
            path + "." + key);
        if (nested != null) {
          return nested;
        }
      }
      return null;
    }
    if (written.isJsonArray() && computed.isJsonArray()) {
      if (written.getAsJsonArray().size() != computed.getAsJsonArray().size()) {
        return path + ": " + written + " and " + computed;
      }
      for (int index = 0; index < written.getAsJsonArray().size(); index++) {
        String nested = difference(written.getAsJsonArray().get(index), computed.getAsJsonArray().get(index),
            path + "[" + index + "]");
        if (nested != null) {
          return nested;
        }
      }
      return null;
    }
    boolean same = numeric(written) && numeric(computed)
        ? Math.abs(written.getAsDouble() - computed.getAsDouble())
            <= TOLERANCE * Math.max(1.0D, Math.abs(written.getAsDouble()))
        : written.equals(computed);
    return same ? null : path + ": " + written + " and " + computed;
  }

  private static boolean numeric(JsonElement element) {
    return element.isJsonPrimitive() && element.getAsJsonPrimitive().isNumber();
  }
}
