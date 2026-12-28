import '../../logic/preview_expr.dart';
import '../../logic/scoreboard_selection.dart';
import '../../logic/tablist_layout_preview.dart';
import '../../logic/tablist_skins.dart';
import '../../stage/hud/hud_text.dart';
import '../../stage/hud/parts/tab_list.dart';
import '../../stage/sample.dart';

/// Somebody in the list of the sample.
final class TabPlayer {
  TabPlayer._(
    this.name, {
    required this.group,
    required this.ping,
    required this.health,
    required this.scope,
    this.npc = false,
  });

  final String name;

  /// Empty for a player without one.
  final String group;
  final int ping, health;

  /// Somebody whom another plugin put there.
  final bool npc;

  /// This player as the subject of a condition, the sample as the viewer.
  final GlossConditionContext scope;

  /// The highest one comes first.
  int order = 0;

  String get face => playerSkinOf(name);

  static const List<(String name, String group, int ping)> _all =
      <(String, String, int)>[
        ('Cyberpwn', 'owner', 38),
        ('Magic_Psycho', 'developer', 38),
        ('SwiftSwamp', 'moderator', 190),
        ('Puretie', 'vip', 38),
        ('AgentCooper', '', 38),
        ('LauraPalmer', '', 190),
        ('TheLogLady', '', 420),
        ('BobbyBriggs', '', 38),
        ('AudreyHorne', '', 760),
        ('DeputyHawk', '', 190),
        ('ShellyJohnson', '', 38),
        ('BigEdHurley', '', 420),
        ('NadineHurley', '', 190),
        ('LelandPalmer', '', 760),
        ('DrJacoby', '', 38),
        ('GordonCole', '', 420),
        ('DianeEvans', '', 190),
        ('JosiePackard', '', 38),
        ('PeteMartell', '', 760),
        ('CatherineM', '', 420),
        ('AndyBrennan', '', 38),
        ('LucyMoran', '', 190),
        ('DonnaHayward', '', 420),
        ('JamesHurley', '', 38),
        ('MaddyFerguson', '', 190),
        ('WindomEarle', '', 760),
        ('TheGiant', '', 38),
        ('MrsTremond', '', 420),
        ('BenHorne', '', 190),
        ('NormaJennings', '', 38),
        ('LeoJohnson', '', 420),
        (_npc, '', 0),
      ];
  static const String _npc = 'Shopkeeper';

  static List<TabPlayer> _of(Sample sample) => <TabPlayer>[
    for (final (int index, (String name, String group, int ping))
        in _all.indexed)
      TabPlayer._(
        name,
        group: group,
        ping: ping,
        health: _healthOf(index),
        npc: name == _npc,
        scope: GlossConditionContext(
          variables: <String, Object?>{
            'viewer.op': false,
            'viewer.bedrock': false,
            ...sample.variables,
            'subject.name': name,
            'subject.op': group == 'owner',
            'subject.bedrock': false,
            'subject.ping': ping.toDouble(),
            'subject.health': _healthOf(index).toDouble(),
            'subject.maxHealth': 20.0,
            'subject.healthPercent': _healthOf(index) * 5.0,
            'subject.level': (index * 7 % 40).toDouble(),
          },
          groupsByRole: <String, Set<String>>{
            'viewer': sample.groups,
            'subject': <String>{if (group.isNotEmpty) group},
          },
          permissionsByRole: <String, Set<String>>{
            'viewer': sample.permissions,
          },
        ),
      ),
  ];

  static int _healthOf(int index) => 20 - index * 7 % 18;

  /// The players in the order of the client. [sort] is the block of the
  /// document.
  static List<TabPlayer> sorted(Object? sort, Sample sample) {
    final List<TabPlayer> players = _of(sample);
    if (sort case {'enabled': true, 'weight': final String weight}) {
      try {
        final PExpr expression = parsePreviewExpr(weight);
        for (final TabPlayer player in players) {
          player.order = glossTabListOrder(
            evalNumber(expression, player.scope),
          );
        }
      } on PExprException {
        for (final TabPlayer player in players) {
          player.order = 0;
        }
      }
    }
    return players..sort((TabPlayer a, TabPlayer b) {
      final int order = b.order.compareTo(a.order);
      return order != 0
          ? order
          : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  }

  /// The list of a server without a document for it. [score] and [points] fill
  /// the column of an objective.
  static HudTab plain(
    Sample sample, {
    HudLine? Function(TabPlayer player)? score,
    int? Function(TabPlayer player)? points,
  }) => HudTab(<HudTabCell>[
    for (final TabPlayer player in sorted(null, sample))
      if (!player.npc)
        HudTabCell(
          HudLine.plain(player.name),
          face: player.face,
          ping: player.ping,
          score: score?.call(player),
          points: points?.call(player),
        ),
  ]);
}
