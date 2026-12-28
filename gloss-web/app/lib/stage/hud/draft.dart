import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../state/notifier.dart';

/// What the document says instead while somebody drags something on its
/// picture. It becomes one undo step when the pointer lets go.
class Draft extends ChangeNotifier {
  Map<JsonPath, Object?> get values => _values;
  Map<JsonPath, Object?> _values = const <JsonPath, Object?>{};
  set values(Map<JsonPath, Object?> next) {
    if (next.length == _values.length &&
        next.entries.every(
          (MapEntry<JsonPath, Object?> value) =>
              _values.containsKey(value.key) &&
              _values[value.key] == value.value,
        )) {
      return;
    }
    _values = next;
    notifyListeners();
  }

  /// [document] with it.
  Object? over(Object? document) {
    Object? json = document;
    for (final MapEntry<JsonPath, Object?> value in _values.entries) {
      json = jsonWith(json, value.key, value.value);
    }
    return json;
  }

  /// Writes it when it [counts], and forgets it. Answers whether the document
  /// is another one now.
  bool settle(
    PropertyContext part, {
    required String step,
    bool counts = true,
  }) {
    final Map<JsonPath, Object?> last = _values;
    values = const <JsonPath, Object?>{};
    if (!counts || last.isEmpty) return false;
    final String? refused = part.document.writeAll(last, step: step);
    if (refused != null) part.session.messages.problem(refused);
    return refused == null;
  }
}
