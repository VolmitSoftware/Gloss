import '../model/gloss_channel.dart';

enum ChannelVerdict { ok, repeat, tooFast }

/// `ChatThrottle` for one sender. Only a message that goes through counts for
/// the next one.
final class ChannelThrottle {
  ({String text, double last, double since, int repeats})? _before;

  /// What the plugin compares of a message.
  static String normalized(String message) =>
      message.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  ChannelVerdict check(
    String normalized,
    double nowMs,
    GlossChannelThrottle settings,
  ) {
    final ({String text, double last, double since, int repeats})? before =
        _before;
    if (before != null &&
        settings.minIntervalTicks > 0 &&
        nowMs - before.last < settings.minIntervalTicks * 50) {
      return ChannelVerdict.tooFast;
    }
    final int window = settings.repeatWindowTicks * 50;
    if (before != null &&
        window > 0 &&
        before.text == normalized &&
        nowMs - before.since <= window) {
      if (before.repeats + 1 > settings.maxRepeats) {
        return ChannelVerdict.repeat;
      }
      _before = (
        text: normalized,
        last: nowMs,
        since: before.since,
        repeats: before.repeats + 1,
      );
      return ChannelVerdict.ok;
    }
    _before = (text: normalized, last: nowMs, since: nowMs, repeats: 1);
    return ChannelVerdict.ok;
  }
}
