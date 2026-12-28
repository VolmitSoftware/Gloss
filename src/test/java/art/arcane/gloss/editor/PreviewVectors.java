package art.arcane.gloss.editor;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonNull;
import com.google.gson.JsonObject;
import com.google.gson.JsonPrimitive;
import org.bukkit.util.Vector;

import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.RecordComponent;
import java.util.Arrays;
import java.util.Map;
import java.util.TreeMap;

/** The cases of one topic: named inputs and what the plugin makes of them, as the web editor's tests read them. */
public final class PreviewVectors {
  private final String topic;
  private final JsonArray cases = new JsonArray();

  private PreviewVectors(String topic) {
    this.topic = topic;
  }

  public static PreviewVectors topic(String topic) {
    return new PreviewVectors(topic);
  }

  /** Adds one case from alternating names and values. */
  public PreviewVectors add(Object... entries) {
    JsonObject entry = new JsonObject();
    for (int index = 0; index < entries.length; index += 2) {
      entry.add((String) entries[index], json(entries[index + 1]));
    }
    cases.add(entry);
    return this;
  }

  public String name() {
    return topic;
  }

  JsonArray cases() {
    return cases;
  }

  private static JsonElement json(Object value) {
    return switch (value) {
      case null -> JsonNull.INSTANCE;
      case JsonElement element -> element;
      case Float number -> number(Double.parseDouble(number.toString()));
      case Double number -> number(number);
      case Number number -> new JsonPrimitive(number);
      case Boolean flag -> new JsonPrimitive(flag);
      case Enum<?> constant -> new JsonPrimitive(constant.name());
      case Vector vector -> array(vector.getX(), vector.getY(), vector.getZ());
      case double[] numbers -> array(numbers);
      case int[] numbers -> list(Arrays.stream(numbers).boxed().toList());
      case long[] numbers -> list(Arrays.stream(numbers).boxed().toList());
      case Object[] values -> list(Arrays.asList(values));
      case Iterable<?> values -> list(values);
      case Map<?, ?> values -> object(values);
      case Record values -> record(values);
      default -> new JsonPrimitive(value.toString());
    };
  }

  private static JsonElement number(double value) {
    return Double.isFinite(value) ? new JsonPrimitive(value) : new JsonPrimitive(Double.toString(value));
  }

  private static JsonArray array(double... numbers) {
    JsonArray array = new JsonArray();
    for (double number : numbers) {
      array.add(number(number));
    }
    return array;
  }

  private static JsonArray list(Iterable<?> values) {
    JsonArray array = new JsonArray();
    for (Object value : values) {
      array.add(json(value));
    }
    return array;
  }

  private static JsonObject object(Map<?, ?> values) {
    Map<String, Object> sorted = new TreeMap<>();
    values.forEach((key, value) -> sorted.put(key.toString(), value));
    JsonObject object = new JsonObject();
    sorted.forEach((key, value) -> object.add(key, json(value)));
    return object;
  }

  private static JsonObject record(Record values) {
    JsonObject object = new JsonObject();
    for (RecordComponent component : values.getClass().getRecordComponents()) {
      try {
        component.getAccessor().setAccessible(true);
        object.add(component.getName(), json(component.getAccessor().invoke(values)));
      } catch (IllegalAccessException | InvocationTargetException failure) {
        throw new IllegalStateException(failure);
      }
    }
    return object;
  }
}
