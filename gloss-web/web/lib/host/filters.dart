import 'dart:convert';
import 'dart:js_interop';

import 'package:gloss_editor/host/chat_filters.dart';

@JS('GlossChannelFilters')
external JSObject? get _engine;

@JS('GlossChannelFilters.runJson')
external JSString _run(JSString source, JSString message);

@JS('GlossChannelFilters.validateJson')
external JSString? _validate(JSString source);

@JS('GlossChannelFilters.validateBehaviorJson')
external JSString? _validateBehavior(JSString source);

/// `web/channel-filters.js`, which the page loads before the program.
final class BrowserChatFilters implements ChatFilters {
  const BrowserChatFilters();

  @override
  Map<String, Object?> run(Map<String, Object?> document, String message) {
    if (_engine == null) {
      return <String, Object?>{
        'message': message,
        'notice':
            'RE2 preview engine is unavailable. Reload the editor to retry.',
      };
    }
    final Object? decoded = jsonDecode(
      _run(jsonEncode(document).toJS, message.toJS).toDart,
    );
    return Map<String, Object?>.from(decoded as Map<Object?, Object?>);
  }

  @override
  String? validate(Map<String, Object?> document) =>
      _engine == null ? null : _validate(jsonEncode(document).toJS)?.toDart;

  @override
  String? validateBehavior(Map<String, Object?> document) => _engine == null
      ? 'RE2 validation engine is unavailable.'
      : _validateBehavior(jsonEncode(document).toJS)?.toDart;
}
