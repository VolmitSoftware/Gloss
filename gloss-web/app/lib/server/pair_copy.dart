/// What the pairing screens say when a link cannot be used: what happened, the
/// one thing to do next, and whether only another link helps
/// (schema/editor/README.md, section 13). Pure Dart.
library;

import '../l10n/hui_localizations.dart';
import '../services/server/error_copy.dart';
import '../services/server/local_network.dart';
import '../services/server/server_connection.dart';

class PairProblem {
  const PairProblem(
    this.title, {
    this.next = '',
    this.newLink = false,
    this.wait,
  });

  PairProblem._of(ErrorCopy copy, {bool newLink = false})
    : this(copy.cause, next: copy.next, newLink: newLink);

  /// What happened, one sentence.
  final String title;

  /// The one thing to do next, one sentence. Empty when a new link is all
  /// that helps: the page offers the command and the field for it.
  final String next;

  /// The link cannot work again.
  final bool newLink;

  /// How long Pair stays off: the wait the pairing limit named.
  final Duration? wait;

  @override
  String toString() => next.isEmpty ? title : '$title $next';
}

/// A pasted or opened link that is not a pairing link.
PairProblem get notALink =>
    PairProblem(huiText('This is not a pairing link.'), newLink: true);

/// [at] as local HH:MM.
String clockTime(DateTime at) {
  final DateTime local = at.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

/// The pairing limit with [left] of its wait to go; the card counts it
/// down and keeps Pair off until it ends.
PairProblem pairingLimit(Duration left) => PairProblem(
  huiText('Too many pairing attempts.'),
  next: huiText('Try again in {seconds} s.', <String, Object?>{
    'seconds': (left.inMilliseconds / 1000).ceil(),
  }),
  wait: left,
);

/// How this browser is listed on the server, from what it says about itself:
/// "Chrome on macOS", or "Web editor" when it cannot tell.
String browserName(String userAgent) {
  final String browser = switch (userAgent) {
    final String ua when ua.contains('Edg/') => 'Edge',
    final String ua when ua.contains('OPR/') => 'Opera',
    final String ua when ua.contains('Firefox/') => 'Firefox',
    final String ua when ua.contains('Chrome/') => 'Chrome',
    final String ua when ua.contains('Safari/') => 'Safari',
    _ => '',
  };
  final String system = switch (userAgent) {
    final String ua when ua.contains('iPhone') || ua.contains('iPad') => 'iOS',
    final String ua when ua.contains('Android') => 'Android',
    final String ua when ua.contains('Mac OS X') || ua.contains('Macintosh') =>
      'macOS',
    final String ua when ua.contains('Windows') => 'Windows',
    final String ua when ua.contains('Linux') => 'Linux',
    _ => '',
  };
  if (browser.isEmpty) return huiText('Web editor');
  return system.isEmpty
      ? browser
      : huiText('{browser} on {system}', <String, Object?>{
          'browser': browser,
          'system': system,
        });
}

/// The one adapter from a refused pairing to what the card says. [pageOrigin]
/// is this page's origin, [directUrl] the address the link names.
PairProblem pairProblemFor(
  PairingRefused refused, {
  required String pageOrigin,
  String? directUrl,
}) => pairProblemOf(
  refused.code,
  pageOrigin: pageOrigin,
  directUrl: directUrl,
  copy: refused.copy,
  retryAfter: refused.retryAfter,
);

PairProblem get _blocked => PairProblem(
  huiText('The browser blocked the connection to your server.'),
  next: huiText('Allow local network access for this site.'),
);

/// The problem for a refusal [code]: a server error code, the browser's own
/// (such as `unreachable`) or a [PairingFailure] code. [retryAfter] is the
/// wait a `rate-limited` answer named.
PairProblem pairProblemOf(
  String code, {
  required String pageOrigin,
  String? directUrl,
  ErrorCopy? copy,
  Duration? retryAfter,
}) {
  // A page served over https that reaches a server on this machine or the
  // local network meets the browser's permission first.
  final bool local =
      pageOrigin.startsWith('https://') &&
      directUrl != null &&
      isLocalNetworkHost(Uri.tryParse(directUrl)?.host ?? '');
  final PairProblem unanswered = local
      ? _blocked
      : PairProblem._of(transportCopy('unreachable'));
  return switch (PairingFailure.of(code)) {
    PairingFailure.used => PairProblem._of(
      serverCopy('pairing-used'),
      newLink: true,
    ),
    PairingFailure.expired => PairProblem._of(
      serverCopy('pairing-expired'),
      newLink: true,
    ),
    PairingFailure.originNotAllowed => PairProblem._of(originCopy(pageOrigin)),
    PairingFailure.localNetworkBlocked => _blocked,
    PairingFailure.relayUnavailable => PairProblem(
      huiText('The server is not connected to the relay.'),
      next: huiText('Check that it is running.'),
    ),
    PairingFailure.relayUnreachable => PairProblem._of(
      transportCopy('relay-unreachable'),
    ),
    PairingFailure.unreachable => unanswered,
    PairingFailure.wrongServer => PairProblem._of(
      transportCopy('wrong-server'),
      newLink: true,
    ),
    PairingFailure.other => switch (code) {
      'no-answer' ||
      'timeout' ||
      'relay-unreachable' ||
      'server-offline' ||
      'dropped' ||
      'closed' => unanswered,
      // The pairing limit counts attempts per clock minute and says what is
      // left of it.
      'rate-limited' when retryAfter != null => pairingLimit(retryAfter),
      'rate-limited' || 'busy' => PairProblem._of(serverCopy('busy')),
      _ =>
        copy != null && copy.cause.isNotEmpty
            ? PairProblem._of(copy)
            : PairProblem(huiText('The server refused the link.')),
    },
  };
}
