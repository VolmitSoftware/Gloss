import '../../model/gloss_strings.dart';
import '../preview_expr.dart' show previewStringify;
import '../preview_sim.dart' show PreviewLangCatalog;

/// The texts of all strings documents: `StringsCatalog`.
final class StringsCatalog {
  const StringsCatalog._(this._entries, this._fallbacks);

  factory StringsCatalog.of(Iterable<GlossStringsDoc> documents) {
    final Map<String, Map<String, String>> entries =
        <String, Map<String, String>>{};
    final Map<String, String> fallbacks = <String, String>{};
    for (final GlossStringsDoc doc in documents) {
      final String? locale = canonicalLocale(doc.locale);
      if (locale == null) continue;
      entries[locale] = doc.entries;
      if (canonicalLocale(doc.fallback) case final String fallback) {
        fallbacks[locale] = fallback;
      }
    }
    return StringsCatalog._(entries, fallbacks);
  }

  static const String rootLocale = 'en_US';
  static const StringsCatalog empty = StringsCatalog._(
    <String, Map<String, String>>{},
    <String, String>{},
  );

  static const int _deepest = 8;
  static final RegExp _locale = RegExp(r'^([A-Za-z]{2})[_-]([A-Za-z]{2})$');
  static final RegExp _colour = RegExp(
    '[&\u00a7][0-9A-FK-ORX]',
    caseSensitive: false,
  );

  final Map<String, Map<String, String>> _entries;
  final Map<String, String> _fallbacks;

  static String? canonicalLocale(String value) =>
      switch (_locale.firstMatch(value)) {
        final RegExpMatch it =>
          '${it.group(1)!.toLowerCase()}_${it.group(2)!.toUpperCase()}',
        null => null,
      };

  /// The template of [key]: the locale, its fallbacks, then English.
  String? resolve(String locale, String key) {
    final Set<String> seen = <String>{};
    String? current = locale;
    while (current != null && seen.length < _deepest && seen.add(current)) {
      if (_entries[current]?[key] case final String text) return text;
      current = _fallbacks[current];
    }
    return seen.contains(rootLocale) ? null : _entries[rootLocale]?[key];
  }

  /// [template] with [values] on its placeholders, in the order in which they
  /// first stand there.
  static String bind(String template, List<Object?> values) {
    if (values.isEmpty) return template;
    final List<String> names = PreviewLangCatalog.orderedPlaceholders(template);
    return fill(template, <String, String>{
      for (final (int at, String name) in names.indexed)
        if (at < values.length)
          name: previewStringify(values[at]).replaceAll(_colour, ''),
    });
  }

  static final RegExp _placeholder = RegExp(r'\{([^}]*)\}');

  static String fill(String template, Map<String, String> values) =>
      template.replaceAllMapped(
        _placeholder,
        (Match it) => values[it.group(1)] ?? it.group(0)!,
      );
}

/// What `lang()` answers for a player who reads [locale].
final class GlossStrings {
  const GlossStrings(
    this.catalog, {
    this.locale = StringsCatalog.rootLocale,
    this.messages = _none,
  });

  static const GlossStrings none = GlossStrings(StringsCatalog.empty);

  final StringsCatalog catalog;
  final String locale;

  /// The plugin's own messages. Null for a key that it does not have.
  final String? Function(String key, List<Object?> values) messages;

  static String? _none(String key, List<Object?> values) => null;

  /// `StringsService.resolve`.
  String text(String key, List<Object?> values) =>
      switch (catalog.resolve(locale, key)) {
        final String template => StringsCatalog.bind(template, values),
        null => messages(key, values) ?? key,
      };
}
