import '../model/json_codec.dart' show huiDeepCopy;
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../session/editor_session.dart';

/// What a value was before its type changed, as long as the page lives. Going
/// back to a type brings its settings back.
abstract final class KeptValues {
  static final Expando<Map<String, Object?>> _kept =
      Expando<Map<String, Object?>>();

  static String _key(PropertyContext part, String type) =>
      '${part.workspace.workspace.activeId}/${part.root.text}/$type';

  static Map<String, Object?> _of(EditorSession session) =>
      _kept[session] ??= <String, Object?>{};

  /// Remembers [value], the one at the root of [part], under its [type].
  static void keep(PropertyContext part, String type, Object? value) =>
      _of(part.session)[_key(part, type)] = huiDeepCopy(value);

  /// Forgets what stood below [list] in the file, because its entries have
  /// other places now.
  static void moved(PropertyContext part, JsonPath list) {
    final String start = '${part.workspace.workspace.activeId}/${list.text}[';
    _of(part.session).removeWhere((String key, _) => key.startsWith(start));
  }

  /// The last value of that [type], or null when it never had one.
  static Object? of(PropertyContext part, String type) =>
      huiDeepCopy(_of(part.session)[_key(part, type)]);
}
