import 'package:gloss_editor/config/kind_groups.dart';
import 'package:gloss_editor/doctype/doctype.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

void main() {
  test('every kind belongs to exactly one group', () {
    final List<WorkspaceDocKind> listed = <WorkspaceDocKind>[
      for (final KindInfo info in kindInfos) info.kind,
    ];
    expect(listed.toSet(), WorkspaceDocKind.values.toSet());
    expect(listed.length, WorkspaceDocKind.values.length);
  });

  test('groups hold the kinds the plan names, in order', () {
    List<WorkspaceDocKind> members(KindGroup group) => <WorkspaceDocKind>[
      for (final KindInfo info in kindsIn(group)) info.kind,
    ];
    expect(members(KindGroup.screens), <WorkspaceDocKind>[
      WorkspaceDocKind.menu,
      WorkspaceDocKind.containerPreview,
      WorkspaceDocKind.inventory,
      WorkspaceDocKind.panel,
    ]);
    expect(members(KindGroup.hud), <WorkspaceDocKind>[
      WorkspaceDocKind.scoreboard,
      WorkspaceDocKind.tablist,
      WorkspaceDocKind.surface,
      WorkspaceDocKind.motd,
      WorkspaceDocKind.leaderboard,
    ]);
    expect(members(KindGroup.chat), <WorkspaceDocKind>[
      WorkspaceDocKind.channel,
      WorkspaceDocKind.connections,
      WorkspaceDocKind.emoji,
      WorkspaceDocKind.bubbleStyle,
    ]);
    expect(members(KindGroup.world), <WorkspaceDocKind>[
      WorkspaceDocKind.hologram,
      WorkspaceDocKind.marker,
      WorkspaceDocKind.waypoint,
      WorkspaceDocKind.damageIndicators,
      WorkspaceDocKind.realDrops,
      WorkspaceDocKind.entityOverlays,
    ]);
    expect(members(KindGroup.players), <WorkspaceDocKind>[
      WorkspaceDocKind.nameplate,
      WorkspaceDocKind.nametag,
    ]);
    expect(members(KindGroup.shared), <WorkspaceDocKind>[
      WorkspaceDocKind.animation,
      WorkspaceDocKind.strings,
      WorkspaceDocKind.names,
      WorkspaceDocKind.glyph,
      WorkspaceDocKind.behavior,
      WorkspaceDocKind.presets,
    ]);
  });

  test('menus, container previews and chests can be played', () {
    expect(
      <WorkspaceDocKind>[
        for (final WorkspaceDocKind kind in WorkspaceDocKind.values)
          if (DocumentTypeRegistry.of(kind).plays) kind,
      ],
      <WorkspaceDocKind>[
        WorkspaceDocKind.menu,
        WorkspaceDocKind.containerPreview,
        WorkspaceDocKind.inventory,
      ],
    );
  });

  test('New choices are the kind noun alone, in sentence case', () {
    for (final KindInfo info in kindInfos) {
      final String label = info.singular;
      expect(label, isNot(startsWith('New ')), reason: label);
      expect(label.trim(), label);
      expect(label[0], label[0].toUpperCase(), reason: label);
      final List<String> words = label.split(' ');
      for (final String word in words.skip(1)) {
        expect(
          word == word.toLowerCase() || word == word.toUpperCase(),
          isTrue,
          reason: '$label: "$word" is not sentence case',
        );
      }
    }
  });

  test('tips are one short line without em dashes', () {
    for (final KindInfo info in kindInfos) {
      expect(info.tip.length, lessThanOrEqualTo(80), reason: info.kind.name);
      expect(info.tip, isNot(contains('—')), reason: info.kind.name);
      expect(info.label, isNotEmpty);
      expect(info.singular, isNotEmpty);
    }
  });
}
