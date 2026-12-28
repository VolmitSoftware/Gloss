import 'package:gloss_editor/logic/gloss_text.dart';
import 'package:gloss_editor/logic/leaderboard_ranking.dart';
import 'package:gloss_editor/model/gloss_names.dart';
import 'package:test/test.dart';

import 'cases.dart';

final class _Entries implements GlossEmojiResolver {
  const _Entries(this.entries);

  @override
  final List<GlossEmojiEntry> entries;
}

void main() {
  vectors('names-title-case', (VectorCase row) {
    expect(glossReadableName(row['source'] as String? ?? ''), row['name']);
  });

  final GlossNamesCatalog own = GlossNamesDoc.fromJson(<String, Object?>{
    'schemaVersion': 1,
    'revision': 1,
    'materials': <String, Object?>{
      'minecraft:DIAMOND_SWORD': 'Blade',
      ' Oak_Log ': 'Log',
    },
    'worlds': <String, Object?>{'World_Nether': 'Below'},
    'groups': <String, Object?>{'vip': ''},
  }).catalog;
  vectors('names-resolve', (VectorCase row) {
    final GlossNameCategory category = GlossNameCategory.values.firstWhere(
      (GlossNameCategory it) =>
          it.name.toLowerCase() ==
          (row['category']! as String).replaceAll('_', '').toLowerCase(),
    );
    final String key = row['key']! as String;
    expect(const GlossNamesCatalog().name(category, key), row['standard']);
    expect(own.name(category, key), row['own']);
  });

  final VectorCase emoji = readCases('emoji-entries').single;
  final List<String> locked = texts(emoji['locked']);
  final _Entries entries = _Entries(<GlossEmojiEntry>[
    for (final VectorCase entry in rowsOf(emoji['entries']))
      GlossEmojiEntry(
        id: entry['id']! as String,
        trigger: entry['trigger'] as String? ?? '',
        glyph: entry['emoji']! as String,
        enabled: entry['enabled']! as bool && !locked.contains(entry['id']),
      ),
  ]);
  vectors('emoji-replace', (VectorCase row) {
    expect(glossApplyEmoji(row['text']! as String, entries), row['shown']);
  });

  vectors('leaderboard-rank', (VectorCase row) {
    expect(<String>[
      for (final LeaderboardEntry entry in rankLeaderboard(
        <LeaderboardEntry>[
          for (final VectorCase entry in rowsOf(row['entries']))
            (
              name: entry['name']! as String,
              allTime: number(entry['allTime']),
              period: number(entry['period']),
            ),
        ],
        size: whole(row['size']),
        order: (row['order']! as String).toLowerCase(),
        reset: (row['reset']! as String).toLowerCase(),
      ))
        entry.name,
    ], row['names']);
  });

  vectors('leaderboard-period', (VectorCase row) {
    final int now = whole(row['nowMs']);
    final String reset = (row['reset']! as String).toLowerCase();
    expect(leaderboardPeriodStart(reset, now), row['start']);
    expect(leaderboardNextReset(reset, now), row['next']);
  });
}
