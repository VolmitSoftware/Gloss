library;

import 'scoreboard_selection.dart';
import '../model/model.dart';
import 'gloss_show.dart';
import 'gloss_text.dart';
import 'world_choice.dart';

const Map<String, String> glossTeamColors = <String, String>{
  'black': '&0',
  'dark_blue': '&1',
  'dark_green': '&2',
  'dark_aqua': '&3',
  'dark_red': '&4',
  'dark_purple': '&5',
  'gold': '&6',
  'gray': '&7',
  'dark_gray': '&8',
  'blue': '&9',
  'green': '&a',
  'aqua': '&b',
  'red': '&c',
  'light_purple': '&d',
  'yellow': '&e',
  'white': '&f',
};

bool identityRuleMatches(
  String permission,
  Object? when,
  GlossConditionContext context,
) =>
    (permission.isEmpty ||
        (context.permissionsByRole['subject']?.contains(permission) ??
            false)) &&
    glossShowMatches(when, scope: context);

GlossNametagPresentation? resolveNametagPreview(
  GlossNametagDoc doc,
  GlossConditionContext context,
) {
  if (!glossShowMatches(doc.extras['show'], scope: context) ||
      !identityRuleMatches(doc.select.permission, doc.select.when, context)) {
    return null;
  }
  return strongest(
        doc.variants,
        priority: (GlossNametagVariant look) => look.priority,
        id: (GlossNametagVariant look) => look.id,
        holds: (GlossNametagVariant look) =>
            identityRuleMatches(look.permission, look.when, context),
      )?.presentation ??
      doc.presentation;
}

String _teamColor(GlossNametagPresentation presentation) =>
    glossTeamColors[presentation.color] ?? '&f';

/// The tag above the head. The client draws the prefix, the name and the
/// suffix inside one component in the team colour, so an uncoloured prefix or
/// suffix takes the team colour, and a prefix's formats stop at the name.
String nametagPreviewText(GlossNametagPresentation presentation) {
  final String color = _teamColor(presentation);
  return '$color${presentation.prefix}&r$color{{ subject.name }}${presentation.suffix}&r';
}

/// The legacy display name nameplates show (`NametagService.formatName`): the
/// prefix stands on its own, then the name in the team colour.
String nametagDisplayNameText(GlossNametagPresentation presentation) =>
    '${presentation.prefix}&r${_teamColor(presentation)}{{ subject.name }}${presentation.suffix}&r';

String resolveIdentityPreviewName(
  Iterable<({String id, GlossNametagDoc doc})> documents,
  GlossConditionContext context, {
  GlossAnimationResolver animations = const GlossNoAnimations(),
  GlossEmojiResolver emoji = const GlossNoEmoji(),
  int nowMs = 0,
}) {
  final GlossNametagPresentation? presentation = strongest(
    <({GlossNametagPresentation look, int priority, String id})>[
      for (final ({String id, GlossNametagDoc doc}) entry in documents)
        if (resolveNametagPreview(entry.doc, context)
            case final GlossNametagPresentation look)
          (look: look, priority: entry.doc.select.priority, id: entry.id),
    ],
    priority: (({GlossNametagPresentation look, int priority, String id}) it) =>
        it.priority,
    id: (({GlossNametagPresentation look, int priority, String id}) it) =>
        it.id,
    holds: (_) => true,
  )?.look;
  if (presentation == null) return context.variable('subject.name') as String;
  return renderGlossLine(
    nametagDisplayNameText(presentation),
    animations: animations,
    emoji: emoji,
    nowMs: nowMs,
    richText: true,
    expressionSamples: GlossTextExpressionSamples(
      values: <String, Object>{
        for (final MapEntry<String, Object?> entry in context.variables.entries)
          if (entry.value != null) entry.key: entry.value!,
      },
    ),
  ).renderedText;
}
