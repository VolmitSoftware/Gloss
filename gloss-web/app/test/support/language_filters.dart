import 'package:gloss_editor/host/chat_filters.dart';

/// Replaces with the patterns of the language instead of RE2.
final class LanguageFilters implements ChatFilters {
  const LanguageFilters();

  @override
  Map<String, Object?> run(Map<String, Object?> document, String message) {
    String? left = message;
    for (final Object? filter in document['filters']! as List<Object?>) {
      final Map<String, Object?> rule = filter! as Map<String, Object?>;
      left = left?.replaceAll(
        RegExp(rule['match']! as String),
        rule['replace']! as String,
      );
      if (left != null && left.trim().isEmpty) left = null;
    }
    return <String, Object?>{'message': left, 'notice': null};
  }

  @override
  String? validate(Map<String, Object?> document) => null;

  @override
  String? validateBehavior(Map<String, Object?> document) => null;
}
