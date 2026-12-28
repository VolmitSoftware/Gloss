import '../../l10n/hui_localizations.dart';
import '../../logic/gloss_show.dart';
import '../../logic/gloss_text.dart';
import '../../logic/player_identity_preview.dart';
import '../../logic/scoreboard_selection.dart';
import '../../logic/world_choice.dart';
import '../../model/gloss_names.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../session/editor_session.dart';
import '../../stage/sample.dart';
import '../scoreboard/game_text.dart';

/// A player as somebody else sees him, for what stands over his head: [who],
/// seen by the person of the sample. Without [who] it is that person himself.
///
/// ```dart
/// final NameSubject subject = NameSubject(context, isSneaking: true);
/// ```
final class NameSubject {
  NameSubject(
    PropertyContext context, {
    Sample? who,
    bool isSneaking = false,
    bool isInvisible = false,
    bool isNpc = false,
    bool isSelf = false,
    double? health,
  }) : scope = _scope(context.session.sample, who, <String, Object?>{
         'subject.sneaking': isSneaking,
         'subject.invisible': isInvisible,
         'subject.npc': isNpc,
         'subject.uuid': 'sample-subject',
         'viewer.uuid': isSelf && who == null
             ? 'sample-subject'
             : 'sample-viewer',
         if (health != null) ...<String, Object?>{
           'subject.health': health,
           'subject.healthPercent':
               health / (who ?? context.session.sample).maxHealth * 100,
         },
       });

  /// The variables, permissions and groups for rules about this player.
  final GlossConditionContext scope;

  double get health => (scope.variable('subject.health')! as num).toDouble();
  double get maxHealth =>
      (scope.variable('subject.maxHealth')! as num).toDouble();

  static GlossConditionContext _scope(
    Sample viewer,
    Sample? who,
    Map<String, Object?> state,
  ) {
    final Sample subject = who ?? viewer;
    final GlossConditionContext person = subject.condition();
    return GlossConditionContext(
      variables: <String, Object?>{
        ...person.variables,
        if (who != null)
          for (final MapEntry<String, Object?> value
              in viewer.condition().variables.entries)
            if (value.key.startsWith('viewer.')) value.key: value.value,
        'subject.username': subject.name,
        'subject.displayName': subject.name,
        'subject.group': subject.groups.firstOrNull ?? '',
        ...state,
      },
      permissionsByRole: <String, Set<String>>{
        'viewer': viewer.permissions,
        for (final String role in _seen) role: subject.permissions,
      },
      groupsByRole: <String, Set<String>>{
        'viewer': viewer.groups,
        for (final String role in _seen) role: subject.groups,
      },
      placeholders: person.placeholders,
      metrics: person.metrics,
    );
  }

  static const List<String> _seen = <String>['subject', 'source'];

  /// Why the document does not belong to this player, or null when it does.
  NameRefusal? refusal(
    GameText text, {
    required Object? show,
    required String permission,
    required Object? when,
  }) {
    if (!text.shows(show, viewer: scope)) {
      return NameRefusal(
        huiText('The show condition is false for this sample.'),
      );
    }
    if (!identityRuleMatches(permission, true, scope)) {
      return NameRefusal(
        huiText(
          'The sample lacks the permission {permission}.',
          <String, Object?>{'permission': permission},
        ),
        permission: permission,
      );
    }
    return text.shows(when, viewer: scope)
        ? null
        : NameRefusal(huiText('The assignment does not match this sample.'));
  }

  /// The look that this player gets: the highest one that fits, and between
  /// equal ones the first by name. Null for Default.
  T? lookOf<T extends Object>(
    Iterable<T> looks,
    LookRule Function(T look) of,
  ) => strongest(
    looks,
    priority: (T look) => of(look).priority,
    id: (T look) => of(look).id,
    holds: (T look) {
      final LookRule rule = of(look);
      return identityRuleMatches(rule.permission, rule.condition, scope);
    },
  );

  bool matches(Object? when) => glossShowMatches(when, scope: scope);

  /// For the texts over the head. [name] takes the place of the plain name.
  GlossTextExpressionSamples texts(GlossNamesCatalog names, {String? name}) =>
      GlossTextExpressionSamples(
        placeholders: scope.placeholders,
        names: names,
        values: <String, Object>{
          for (final MapEntry<String, Object?> value in scope.variables.entries)
            value.key: ?value.value,
          'subject.name': ?name,
          'subject.displayName': ?name,
        },
      );
}

/// Who gets a look.
final class LookRule {
  const LookRule(
    this.id, {
    required this.priority,
    required this.permission,
    required this.condition,
  });

  final String id;
  final int priority;
  final String permission;
  final Object? condition;
}

/// Why nothing stands over the head of the sample player.
final class NameRefusal {
  const NameRefusal(this.text, {this.permission, this.isPose = false});

  /// For a setting that hides it, by its name in Properties.
  NameRefusal.by(Words setting)
    : text = huiText('Hidden by "{setting}".', <String, Object?>{
        'setting': setting.text,
      }),
      permission = null,
      isPose = true;

  final String text;

  /// The permission that would show it.
  final String? permission;

  /// Whether the player stands there all the same, only without it.
  final bool isPose;

  void give(EditorSession session) {
    final Sample sample = session.sample;
    sample.permissions = <String>{...sample.permissions, ?permission};
  }
}
