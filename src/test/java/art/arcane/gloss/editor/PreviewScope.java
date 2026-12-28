package art.arcane.gloss.editor;

import art.arcane.gloss.condition.BoundedConditionErrorCallback;
import art.arcane.gloss.expr.ExprFunctions;
import art.arcane.gloss.expr.ExprScope;

import java.util.List;
import java.util.Map;
import java.util.Set;

/** The values and permissions a condition of a preview case reads. */
public record PreviewScope(Map<String, Object> values, Set<String> permissions) implements ExprScope {
  public static final BoundedConditionErrorCallback IGNORED = BoundedConditionErrorCallback.bounded(1, error -> {
  });

  public static PreviewScope of(Map<String, Object> values) {
    return new PreviewScope(values, Set.of());
  }

  @Override
  public Object variable(String dottedName) {
    return values.get(dottedName);
  }

  @Override
  public Object call(String name, List<Object> args) {
    return name.equals("hasPermission") ? permissions.contains(args.get(1)) : ExprFunctions.call(name, args);
  }
}
