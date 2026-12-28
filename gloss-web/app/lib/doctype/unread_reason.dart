import '../code/json_fault.dart';
import '../l10n/hui_localizations.dart';
import '../logic/validation.dart';
import '../model/json_codec.dart' show HuiFormatException;

/// Why a text cannot be read as a document, and where in it.
final class UnreadReason {
  const UnreadReason(this._words, [this.path = '']);

  /// For what a decoder threw while it read [text].
  factory UnreadReason.of(Object error, String text) =>
      ofText(text) ??
      switch (error) {
        HuiFormatException(:final String path) => UnreadReason(
          () => error.message,
          path.replaceFirst(_root, ''),
        ),
        _ => UnreadReason(() => huiText('That is not valid JSON.')),
      };

  /// Null while [text] is JSON.
  static UnreadReason? ofText(String text) => switch (jsonFault(text)) {
    final int fault => UnreadReason(
      () => huiText('Not valid JSON at line {line}', <String, Object?>{
        'line': lineAt(text, fault),
      }),
    ),
    null => null,
  };

  static final RegExp _root = RegExp(r'^\$\.?');

  final String Function() _words;

  /// The setting as the checks write it. Empty for the whole text.
  final String path;

  String get message => path.isEmpty
      ? _words()
      : huiText('{message} (at {path})', <String, Object?>{
          'message': _words(),
          'path': path,
        });

  HuiIssue get issue =>
      HuiIssue(severity: HuiSeverity.error, path: path, message: message);
}
