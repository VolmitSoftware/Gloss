/// Which document, and which of its looks, a player meets.
///
/// The plugin decides this per kind; the rules here are held to its classes by
/// `test/vectors/choice_vectors_test.dart` and its neighbours.
library;

import 'dart:math' as math;

import '../model/gloss_bubble_style.dart';
import '../model/gloss_channel.dart';
import '../model/gloss_damage_indicators.dart';
import '../model/gloss_doc.dart';
import '../model/gloss_surface.dart';
import '../model/preview_doc.dart';
import 'gloss_show.dart';
import 'preview_variant_resolver.dart';
import 'scoreboard_selection.dart';
import 'world/config_defaults.dart';

/// The highest priority that holds; between equal ones the first id.
T? strongest<T>(
  Iterable<T> choices, {
  required int Function(T choice) priority,
  required String Function(T choice) id,
  required bool Function(T choice) holds,
}) {
  T? best;
  for (final T choice in choices) {
    if (best != null) {
      final int above = priority(choice).compareTo(priority(best));
      if (above < 0 || above == 0 && id(choice).compareTo(id(best)) >= 0) {
        continue;
      }
    }
    if (holds(choice)) best = choice;
  }
  return best;
}

/// What a document asks for before a player gets it.
typedef DocumentClaim = ({
  int priority,
  String when,
  Object? show,
  String permission,
});

/// The sidebar, nameplate, nametag, title or action bar of [viewer]. An event
/// only surface makes no claim.
String? chosenDocument(
  Map<String, DocumentClaim> claims,
  GlossConditionContext viewer,
) => strongest(
  claims.keys,
  priority: (String id) => claims[id]!.priority,
  id: (String id) => id,
  holds: (String id) => _granted(claims[id]!, viewer),
);

bool _granted(DocumentClaim claim, GlossConditionContext viewer) =>
    (claim.permission.isEmpty ||
        viewer.permissions.contains(claim.permission)) &&
    glossShowMatches(claim.show, scope: viewer) &&
    glossConditionMatches(claim.when, viewer).matches;

DocumentClaim selectClaim(GlossPrioritySelect select, Object? show) => (
  priority: select.priority,
  when: select.when,
  show: show,
  permission: select.permission,
);

/// The claim of a surface that Gloss picks by itself, null for one that waits
/// for an event.
DocumentClaim? surfaceClaim(GlossSurfaceDoc surface) =>
    surface.extras['automatic'] == false
    ? null
    : (
        priority: surface.select.priority,
        when: surface.select.when,
        show: surface.extras['show'],
        permission: '',
      );

/// The boss bar of each group, without the groups in [taken], which one that
/// was sent holds.
Map<String, String> chosenBossBars(
  Map<String, GlossSurfaceDoc> bars,
  GlossConditionContext viewer, {
  Set<String> taken = const <String>{},
}) {
  final Map<String, Map<String, DocumentClaim>> groups =
      <String, Map<String, DocumentClaim>>{};
  for (final MapEntry<String, GlossSurfaceDoc> bar in bars.entries) {
    final String group = bar.value.extras['group'] as String? ?? 'main';
    final DocumentClaim? claim = surfaceClaim(bar.value);
    if (claim == null || taken.contains(group)) continue;
    (groups[group] ??= <String, DocumentClaim>{})[bar.key] = claim;
  }
  return <String, String>{
    for (final MapEntry<String, Map<String, DocumentClaim>> group
        in groups.entries)
      group.key: ?chosenDocument(group.value, viewer),
  };
}

/// The channel that somebody writes in: the one they chose and may use, else
/// the default one with the lowest number, else the lowest number.
String? activeChannel(
  Map<String, GlossChannelDoc> channels,
  GlossConditionContext sender, {
  String? chosen,
}) {
  final Map<String, GlossChannelDoc> known = <String, GlossChannelDoc>{};
  final Set<String> names = <String>{};
  // A document that asks for a name which is taken does not load.
  for (final String id in channels.keys.toList()..sort()) {
    final GlossChannelSettings channel = channels[id]!.channel;
    final List<String> claims = <String>[
      for (final String name in <String>[id, channel.name, ...channel.aliases])
        name.trim().toLowerCase(),
    ];
    if (claims.any(names.contains)) continue;
    names.addAll(claims);
    known[id] = channels[id]!;
  }
  if (known[chosen] case final GlossChannelDoc doc
      when (doc.channel.permission.isEmpty ||
              sender.permissions.contains(doc.channel.permission)) &&
          glossShowMatches(doc.show, scope: sender)) {
    return chosen;
  }
  int lowest(String a, String b) =>
      known[a]!.channel.priority.compareTo(known[b]!.channel.priority);
  final List<String> marked = <String>[
    for (final MapEntry<String, GlossChannelDoc> channel in known.entries)
      if (channel.value.channel.defaultChannel) channel.key,
  ];
  final Iterable<String> open = marked.isEmpty ? known.keys : marked;
  return open.isEmpty
      ? null
      : open.reduce((String a, String b) => lowest(b, a) < 0 ? b : a);
}

/// The card for a block or a creature, named as the server names it
/// (`FURNACE`). [holdsItems] is for carts and boats with an inventory.
String? chosenCard(
  Map<String, HuiPreviewDoc> cards, {
  String? block,
  String? entity,
  bool holdsItems = false,
}) {
  int grade(HuiPreviewDoc card) {
    int best = 0;
    for (final String pattern in <String>[
      ...block == null ? card.match.entities : card.match.blocks,
      for (final HuiPreviewVariant look in card.variants)
        ...block == null ? look.entities : look.blocks,
    ]) {
      if (!previewMatchesGlob(pattern, block ?? entity!)) continue;
      best = math.max(best, pattern.contains('*') ? 2 : 3);
    }
    return best == 0 && holdsItems && card.match.special == 'anyInventoryHolder'
        ? 1
        : best;
  }

  final Map<String, int> grades = <String, int>{
    for (final MapEntry<String, HuiPreviewDoc> card in cards.entries)
      card.key: grade(card.value),
  };
  int before(String a, String b) {
    final int priority = _priority(cards[b]!).compareTo(_priority(cards[a]!));
    if (priority != 0) return priority;
    final int named = grades[b]!.compareTo(grades[a]!);
    return named != 0 ? named : a.compareTo(b);
  }

  return (cards.keys.where((String id) => grades[id]! > 0).toList()
        ..sort(before))
      .firstOrNull;
}

/// The card that stands for something without a block, such as `locked`.
String? specialCard(Map<String, HuiPreviewDoc> cards, String special) =>
    strongest(
      cards.keys,
      priority: (String id) => _priority(cards[id]!),
      id: (String id) => id,
      holds: (String id) => cards[id]!.match.special == special,
    );

int _priority(HuiPreviewDoc card) => card.match.priority ?? 0;

/// What a hit or a healing shows, null when its condition refuses the event.
GlossDamageIndicatorPresentation? damagePresentation(
  GlossDamageIndicatorStyle style,
  GlossConditionContext event,
) {
  bool holds(String when) => glossConditionMatches(when, event).matches;
  if (!holds(style.when)) return null;
  return strongest(
        style.variants,
        priority: (GlossDamageIndicatorVariant look) => look.priority,
        id: (GlossDamageIndicatorVariant look) => look.id,
        holds: (GlossDamageIndicatorVariant look) => holds(look.when),
      )?.presentation ??
      style.presentation;
}

/// The style of what somebody says: the one they chose and may use, else the
/// strongest that selects them, else `default`.
String? bubbleStyle(
  Map<String, GlossBubbleStyleDoc> styles,
  GlossConditionContext subject, {
  String? chosen,
}) {
  if (styles.containsKey(chosen) &&
      subject.permissions.contains('gloss.bubbles.style.$chosen')) {
    return chosen;
  }
  return strongest(
        <String>[
          for (final MapEntry<String, GlossBubbleStyleDoc> style
              in styles.entries)
            if (style.value.select != null) style.key,
        ],
        priority: (String id) => styles[id]!.select!.priority,
        id: (String id) => id,
        holds: (String id) =>
            glossConditionMatches(styles[id]!.select!.when, subject).matches,
      ) ??
      (styles.containsKey('default') ? 'default' : null);
}

/// The nearest [most]; between equal distances the first id.
List<T> nearest<T>(
  Iterable<T> things,
  int most, {
  required double Function(T thing) distance,
  required String Function(T thing) id,
}) =>
    (things.toList()..sort((T a, T b) {
          final int nearer = distance(a).compareTo(distance(b));
          return nearer != 0 ? nearer : id(a).compareTo(id(b));
        }))
        .take(math.max(0, most))
        .toList();

/// The markers a player sees, of those in their world.
List<T> markersShown<T>(
  Iterable<T> markers, {
  required double Function(T marker) distance,
  required String Function(T marker) id,
  required double Function(T marker) hideWithin,
  required double Function(T marker) maxDistance,
  int most = ConfigDefaults.markers,
}) => nearest(
  markers.where(
    (T marker) =>
        distance(marker) >= hideWithin(marker) &&
        distance(marker) <= maxDistance(marker),
  ),
  most,
  distance: distance,
  id: id,
);

/// A reason for one player to see an entity glow. It ends at [expiresAtMs],
/// never when that is 0.
final class GlowClaim {
  const GlowClaim(
    this.purpose, {
    this.priority = 0,
    this.color,
    this.expiresAtMs = 0,
  });

  final String purpose;
  final int priority;
  final String? color;
  final int expiresAtMs;
}

/// The claim that gives an entity its colour: the newest of each purpose, then
/// the strongest.
GlowClaim? glowShown(Iterable<GlowClaim> claims, int nowMs) => strongest(
  <String, GlowClaim>{
    for (final GlowClaim claim in claims) claim.purpose: claim,
  }.values,
  priority: (GlowClaim claim) => claim.priority,
  id: (GlowClaim claim) => claim.purpose,
  holds: (GlowClaim claim) =>
      claim.expiresAtMs <= 0 || nowMs < claim.expiresAtMs,
);
