/// `web/channel-filters.js` with the RE2 engine of the server.
abstract interface class ChatFilters {
  /// `message`, null when a filter drops the message, and `notice`.
  Map<String, Object?> run(Map<String, Object?> document, String message);

  /// Why a pattern of the channel is refused, or null.
  String? validate(Map<String, Object?> document);

  /// Why a pattern of the behaviors is refused, or null.
  String? validateBehavior(Map<String, Object?> document);
}

/// Where there is no RE2: messages pass as they are and nothing is refused.
final class NoChatFilters implements ChatFilters {
  const NoChatFilters();

  @override
  Map<String, Object?> run(Map<String, Object?> document, String message) =>
      <String, Object?>{
        'message': message,
        'notice': 'RE2 filtering preview requires a browser.',
      };

  @override
  String? validate(Map<String, Object?> document) => null;

  @override
  String? validateBehavior(Map<String, Object?> document) => null;
}
