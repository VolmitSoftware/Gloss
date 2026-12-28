package art.arcane.gloss.editor.sync;

import art.arcane.gloss.behavior.BehaviorTrigger;
import art.arcane.gloss.config.action.CommandActions;
import art.arcane.gloss.enums.MenuActionType;
import art.arcane.gloss.expr.Expr;
import art.arcane.gloss.expr.ExprParser;
import art.arcane.gloss.menu.MenuExpressions;
import art.arcane.gloss.state.StateOfFunction;
import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonPrimitive;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.SortedMap;
import java.util.TreeMap;
import java.util.function.Consumer;

/**
 * Which documents give a value to a console command of another document. Such a command reads {@code args.},
 * {@code state.} or {@code session.}; an emit, an inventory opened with arguments, a state write and a menu variable
 * set them, directly or through the actions of a document in between.
 */
final class EditorCommandValues {
  /** Stands for every state key: {@code stateOf} with a key that is known only when it runs. */
  private static final String ANY = "*";

  /** Where a value waits to be read. Only an emit handler is found by its name; the rest by the name of the value. */
  enum Place {
    EMIT, ARGUMENT, STATE, SESSION
  }

  record Slot(Place place, String name) {
  }

  /** One action writes {@code targets} with a value made from {@code reads}. */
  record Write(Set<Slot> targets, Set<Slot> reads) {
  }

  /** What the console commands of one document read and what its actions write. */
  record Values(Set<Slot> read, List<Write> writes) {
    static final Values NONE = new Values(Set.of(), List.of());
  }

  private final Set<Slot> read = new HashSet<>();
  private final List<Write> writes = new ArrayList<>();

  private EditorCommandValues() {
  }

  static Values of(String kind, JsonObject document) {
    if (EditorSyncDocumentKind.PRESETS.wireName().equals(kind)) {
      return Values.NONE;
    }
    EditorCommandValues values = new EditorCommandValues();
    if (EditorSyncDocumentKind.BEHAVIOR.wireName().equals(kind)) {
      values.behavior(document);
    } else {
      boolean surface = EditorSyncDocumentKind.MENU.wireName().equals(kind) || EditorSyncDocumentKind.PANEL.wireName().equals(kind)
          || EditorSyncDocumentKind.INVENTORY.wireName().equals(kind);
      values.actions(document, null, surface);
      if (document.get("vars") instanceof JsonObject variables) {
        variables.keySet().forEach((String name) -> values.write(Place.SESSION, name, Set.of()));
      }
    }
    return new Values(Set.copyOf(values.read), List.copyOf(values.writes));
  }

  /** Each document that gives a value to a console command elsewhere, with the document of that command. */
  static SortedMap<String, String> readBy(SortedMap<String, Values> documents) {
    Map<Slot, String> commands = new LinkedHashMap<>();
    documents.forEach((String document, Values values) -> values.read().forEach((Slot slot) -> commands.putIfAbsent(slot, document)));
    boolean grew = !commands.isEmpty();
    while (grew) {
      grew = false;
      for (Values values : documents.values()) {
        for (Write write : values.writes()) {
          String command = command(write, commands);
          if (command != null) {
            for (Slot slot : write.reads()) {
              grew |= commands.putIfAbsent(slot, command) == null;
            }
          }
        }
      }
    }
    SortedMap<String, String> found = new TreeMap<>();
    documents.forEach((String document, Values values) -> {
      for (Write write : values.writes()) {
        String command = command(write, commands);
        if (command != null && !command.equals(document)) {
          found.putIfAbsent(document, command);
        }
      }
    });
    return found;
  }

  private static String command(Write write, Map<Slot, String> commands) {
    for (Slot target : write.targets()) {
      String command = commands.get(target);
      if (command == null && target.place() == Place.STATE) {
        command = commands.get(new Slot(Place.STATE, ANY));
      }
      if (command != null) {
        return command;
      }
    }
    return null;
  }

  private void behavior(JsonObject document) {
    if (document.get("on") instanceof JsonArray entries) {
      for (JsonElement entry : entries) {
        if (entry instanceof JsonObject trigger) {
          boolean emit = BehaviorTrigger.EMIT == BehaviorTrigger.parse(text(trigger, "trigger"));
          actions(trigger, emit ? text(trigger, "name") : null, false);
        }
      }
    }
    if (document.get("state") instanceof JsonObject keys) {
      for (Map.Entry<String, JsonElement> key : keys.entrySet()) {
        if (key.getValue() instanceof JsonObject declared && declared.has("default")) {
          write(Place.STATE, key.getKey(), Set.of());
        }
      }
    }
  }

  /** {@code emit}: the name this list handles; {@code surface}: {@code session.} means the variables of this document. */
  private void actions(JsonObject root, String emit, boolean surface) {
    Map<String, Set<String>> loops = new HashMap<>();
    objects(root, (JsonObject object) -> {
      if (text(object, "var") != null && text(object, "source") != null) {
        loops.computeIfAbsent(text(object, "var").trim(), (String name) -> new HashSet<>()).addAll(variables(text(object, "source")));
      }
    });
    objects(root, (JsonObject object) -> {
      if (CommandActions.runsAsServer(object)) {
        read.addAll(slots(spans(object.get("command")), loops, emit, surface));
      }
      String type = text(object, "type");
      if (is(MenuActionType.EMIT, type) && text(object, "name") != null) {
        write(Place.EMIT, text(object, "name").trim(), slots(spans(object.get("args")), loops, emit, surface));
      } else if (is(MenuActionType.INVENTORY, type) && object.get("args") instanceof JsonObject arguments) {
        arguments.keySet().forEach((String name) -> write(Place.ARGUMENT, name, Set.of()));
      } else if ((is(MenuActionType.SET_STATE, type) || is(MenuActionType.ADD_STATE, type)) && text(object, "key") != null) {
        write(Place.STATE, text(object, "key").trim(), slots(variables(text(object, "value")), loops, emit, surface));
      } else if (text(object, "var") != null && text(object, "source") == null) {
        Set<String> from = is(MenuActionType.SET_SESSION, type) ? variables(text(object, "value")) : Set.of();
        write(Place.SESSION, text(object, "var").trim(), slots(from, loops, emit, surface));
      }
    });
  }

  private void write(Place place, String name, Set<Slot> reads) {
    writes.add(new Write(Set.of(new Slot(place, name)), reads));
  }

  /** Arguments an emit does not carry come from the inventory the viewer has open, so their names count as well. */
  private static Set<Slot> slots(Set<String> variables, Map<String, Set<String>> loops, String emit, boolean surface) {
    Set<Slot> slots = new HashSet<>();
    Set<String> seen = new HashSet<>();
    List<String> open = new ArrayList<>(variables);
    while (!open.isEmpty()) {
      String variable = open.removeLast();
      if (!seen.add(variable)) {
        continue;
      }
      if (loops.containsKey(variable)) {
        open.addAll(loops.get(variable));
        continue;
      }
      int dot = variable.indexOf('.');
      String name = variable.substring(dot + 1);
      switch (dot < 0 ? "" : variable.substring(0, dot)) {
        case "args" -> {
          slots.add(new Slot(Place.ARGUMENT, name));
          if (emit != null) {
            slots.add(new Slot(Place.EMIT, emit));
          }
        }
        case "session" -> {
          slots.add(new Slot(Place.ARGUMENT, name));
          if (!surface) {
            slots.add(new Slot(Place.SESSION, name));
          }
        }
        case "state" -> slots.add(new Slot(Place.STATE, name));
        default -> {
        }
      }
    }
    return slots;
  }

  /** The variables read by the {@code {{ }}} spans of every text in {@code element}. */
  private static Set<String> spans(JsonElement element) {
    Set<String> found = new HashSet<>();
    if (element instanceof JsonPrimitive value && value.isString()) {
      MenuExpressions.expressions(value.getAsString()).forEach((String expression) -> found.addAll(variables(expression)));
    } else if (element instanceof JsonArray items) {
      items.forEach((JsonElement item) -> found.addAll(spans(item)));
    } else if (element instanceof JsonObject fields) {
      fields.entrySet().forEach((Map.Entry<String, JsonElement> field) -> found.addAll(spans(field.getValue())));
    }
    return found;
  }

  /** The variables of an expression, a {@code stateOf} call as its state key. One that does not parse is never resolved. */
  private static Set<String> variables(String expression) {
    Set<String> found = new HashSet<>();
    if (expression != null) {
      try {
        variables(ExprParser.parse(expression), found);
      } catch (RuntimeException unreadable) {
        return Set.of();
      }
    }
    return found;
  }

  private static void variables(Expr expression, Set<String> found) {
    switch (expression) {
      case Expr.Var variable -> found.add(variable.name());
      case Expr.Unary unary -> variables(unary.operand(), found);
      case Expr.Binary binary -> {
        variables(binary.left(), found);
        variables(binary.right(), found);
      }
      case Expr.Ternary ternary -> {
        variables(ternary.condition(), found);
        variables(ternary.ifTrue(), found);
        variables(ternary.ifFalse(), found);
      }
      case Expr.ListLiteral list -> list.items().forEach((Expr item) -> variables(item, found));
      case Expr.Call call -> {
        call.args().forEach((Expr argument) -> variables(argument, found));
        if (StateOfFunction.NAME.equals(call.name()) && call.args().size() > 1) {
          found.add("state." + (call.args().get(1) instanceof Expr.Str key ? key.value() : ANY));
        }
      }
      case Expr.Num number -> {
      }
      case Expr.Str text -> {
      }
      case Expr.Bool flag -> {
      }
    }
  }

  private static void objects(JsonElement element, Consumer<JsonObject> visit) {
    if (element instanceof JsonArray items) {
      items.forEach((JsonElement item) -> objects(item, visit));
    } else if (element instanceof JsonObject object) {
      visit.accept(object);
      object.entrySet().forEach((Map.Entry<String, JsonElement> field) -> objects(field.getValue(), visit));
    }
  }

  private static boolean is(MenuActionType expected, String type) {
    return expected.getSerializedName().equals(type);
  }

  private static String text(JsonObject object, String field) {
    return object.get(field) instanceof JsonPrimitive value ? value.getAsString() : null;
  }
}
