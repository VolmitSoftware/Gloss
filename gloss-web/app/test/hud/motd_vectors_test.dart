library;

import 'package:gloss_editor/logic/motd_preview.dart';
import 'package:gloss_editor/model/gloss_motd.dart';
import 'package:test/test.dart';

import '../vectors/cases.dart';

GlossMotdSelector _selector(VectorCase row) =>
    GlossMotdSelector.fromJson(row['selector'], 'select');

void main() {
  vectors('motd-choice', (VectorCase row) {
    final double share = number(row['draw']);
    final MotdPreviewRequest request = MotdPreviewRequest(
      epochMillis: 0,
      hostname: row['hostname']! as String,
      protocol: row['protocol'] as int?,
    );
    final List<VectorCase> entries = <VectorCase>[
      for (final VectorCase entry in rowsOf(row['entries']))
        if (motdSelectorMatches(_selector(entry), request, '')) entry,
    ];
    final MotdRotation rotation = MotdRotation.of(
      GlossMotdDoc(
        entries: <GlossMotdEntry>[],
        rotation: GlossMotdRotation(
          mode: row['mode']! as String,
          intervalSeconds: whole(row['intervalSeconds']),
        ),
      ),
      ms: whole(row['time']),
      sequence: whole(row['sequence']),
      draw: (int bound) => (share * bound).toInt(),
    );
    expect(rotation.position, row['position']);
    final int? chosen = rotation.choose(<int>[
      for (final VectorCase entry in entries) whole(entry['weight']),
    ]);
    expect(chosen == null ? -1 : entries[chosen]['index'], row['chosen']);
  });

  vectors('motd-icon', (VectorCase row) {
    final double share = number(row['draw']);
    final MotdRotation rotation = MotdRotation(
      row['mode']! as String,
      position: whole(row['position']),
      draw: (int bound) => (share * bound).toInt(),
    );
    expect(rotation.icon(whole(row['count'])) ?? -1, row['icon']);
  });

  vectors('motd-request', (VectorCase row) {
    expect(
      motdSelectorMatches(
        _selector(row),
        MotdPreviewRequest(
          epochMillis: 0,
          hostname: row['hostname']! as String,
          protocol: row['protocol'] as int?,
        ),
        '',
      ),
      row['matches'],
    );
  });

  vectors('motd-moment', (VectorCase row) {
    expect(
      motdSelectorMatches(
        _selector(row),
        MotdPreviewRequest(
          epochMillis: whole(row['time']),
          online: whole(row['online']),
        ),
        row['state']! as String,
      ),
      row['matches'],
    );
  });

  vectors('motd-count', (VectorCase row) {
    expect(
      glossMotdCount(
        row['mode']! as String,
        whole(row['value']),
        whole(row['original']),
      ),
      row['count'],
    );
  });
}
