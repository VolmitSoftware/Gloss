import '../../model/json_codec.dart' show huiReadString;
import '../../property/json_path.dart';

/// One list of actions inside a tree of them.
final class ActionList {
  const ActionList(this.path, {this.fires = true, this.inputs = const []});

  final JsonPath path;

  /// Whether its actions still know which click started them. A dialog
  /// answers later, so the ones behind it do not.
  final bool fires;

  /// The keys of the inputs of the dialogs around it.
  final List<String> inputs;
}

const Set<String> _inside = <String>{
  'steps',
  'onSkip',
  'then',
  'else',
  'default',
};
const Set<String> _late = <String>{'onTimeout', 'unsupported'};

/// The lists that lead from the one at [root] to [path], the outer ones
/// first.
List<ActionList> actionListsTo(
  JsonPath root,
  JsonPath path,
  Object? Function(JsonPath path) read,
) {
  final List<ActionList> lists = <ActionList>[ActionList(root)];
  final List<Object> steps = path.from(root)?.steps ?? const <Object>[];
  int at = 0;
  while (at + 1 < steps.length && steps[at] is int) {
    final ActionList outer = lists.last;
    final JsonPath action = outer.path.at(steps[at] as int);
    final Object key = steps[at + 1];
    final int taken = switch (key) {
      _ when _inside.contains(key) || _late.contains(key) => 1,
      'branches' || 'cases' || 'exitButton' => 2,
      'buttons' => 3,
      _ => 0,
    };
    if (taken == 0 || at + taken >= steps.length) break;
    JsonPath list = action;
    for (int step = 1; step <= taken; step++) {
      final Object part = steps[at + step];
      list = part is int ? list.at(part) : list.key('$part');
    }
    final bool answers = key == 'buttons' || key == 'exitButton';
    if (answers && list.last != 'actions') break;
    lists.add(
      ActionList(
        list,
        fires: outer.fires && !answers && !_late.contains(key),
        inputs: answers
            ? <String>[...outer.inputs, ..._inputsOf(read(action))]
            : outer.inputs,
      ),
    );
    at += taken + 1;
  }
  return lists;
}

Iterable<String> _inputsOf(Object? dialog) sync* {
  if (dialog case {'inputs': final List<Object?> inputs}) {
    for (final Object? input in inputs) {
      if (input is Map<String, Object?>) {
        final String key = huiReadString(input, 'key');
        if (key.isNotEmpty) yield 'input.$key';
      }
    }
  }
}
