import '../host/chat_filters.dart';
import '../model/gloss_channel.dart';

final class ChannelFilterResult {
  const ChannelFilterResult(this.message, {this.notice});
  final String? message;
  final String? notice;
}

ChannelFilterResult previewChannelFilters(
  GlossChannelDoc doc,
  String message, {
  ChatFilters filters = const NoChatFilters(),
}) {
  if (doc.filters.isEmpty) return ChannelFilterResult(message);
  final Map<String, Object?> result = filters.run(doc.toJson(), message);
  return ChannelFilterResult(
    result['message'] as String?,
    notice: result['notice'] as String?,
  );
}
