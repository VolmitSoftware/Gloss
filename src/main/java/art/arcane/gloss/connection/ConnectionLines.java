package art.arcane.gloss.connection;

import art.arcane.gloss.condition.BoundedConditionErrorCallback;
import art.arcane.gloss.condition.CompiledCondition;
import art.arcane.gloss.condition.ConditionCompiler;
import art.arcane.gloss.condition.ConditionSource;
import art.arcane.gloss.condition.ShowCondition;
import art.arcane.gloss.expr.ExprScope;

import java.util.ArrayList;
import java.util.List;

/** Which announcement a connection makes, and which of its texts one recipient reads. */
record ConnectionLines(ShowCondition show, ConnectionLines.Line join, ConnectionLines.Line leave,
                       ConnectionLines.Line firstJoin) {
    static ConnectionLines of(ConnectionsDoc document) {
        return new ConnectionLines(document.show(), Line.of(document.join(), "join"),
            Line.of(document.leave(), "leave"), Line.of(document.firstJoin(), "firstJoin"));
    }

    Line joined(boolean first) {
        return first && firstJoin.section().active() ? firstJoin : join;
    }

    boolean announces(Line line, ExprScope subject, BoundedConditionErrorCallback errors) {
        return line.section().active() && show.matches(subject, errors)
            && line.section().show().matches(subject, errors);
    }

    record Line(ConnectionsDoc.Section section, List<Variant> variants) {
        private static Line of(ConnectionsDoc.Section section, String key) {
            List<ConnectionsDoc.Variant> declared = section.variants();
            List<Variant> compiled = new ArrayList<>(declared.size());
            for (int index = 0; index < declared.size(); index++) {
                ConnectionsDoc.Variant variant = declared.get(index);
                compiled.add(new Variant(ConditionCompiler.compile(new ConditionSource(
                    "connections." + key + ".variants[" + index + "].when", variant.when())),
                    variant.presentation()));
            }
            return new Line(section, List.copyOf(compiled));
        }

        ConnectionsDoc.Presentation presentation(ExprScope recipient, BoundedConditionErrorCallback errors) {
            for (Variant variant : variants) {
                if (variant.when().matches(recipient, errors)) {
                    return variant.presentation();
                }
            }
            return section.presentation();
        }
    }

    record Variant(CompiledCondition when, ConnectionsDoc.Presentation presentation) {
    }
}
