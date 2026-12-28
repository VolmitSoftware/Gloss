import '../../doctype/doctype.dart';
import '../../logic/document_presets.dart';
import '../../logic/gloss_text.dart';
import '../../logic/leaderboard_ranking.dart';
import '../../model/gloss_leaderboard.dart';
import '../../model/json_codec.dart';
import '../../stage/sample.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart';

/// A row as the texts read it: `LeaderboardView.Row`.
typedef BoardRow = ({String player, String name, double value, String text});

/// A leaderboard filled with ten players, as `LeaderboardView` shows it.
final class SampleBoard {
  SampleBoard(
    this.id,
    this.doc,
    this.sample, {
    this.gained = const <String, double>{},
  });

  final String id;
  final GlossLeaderboardDoc doc;
  final Sample sample;

  /// What a player has more than at first.
  final Map<String, double> gained;

  static const int players = 10;
  static const int _online = 6;

  /// Two have the same, so that the names decide between them.
  static const List<double> _values = <double>[
    1250, 1190, 1042, 1042, 873, 640, 512, 388, 214, 97, //
  ];
  static const List<String> _others = <String>[
    'Cyberpwn',
    'SwiftSwamp',
    'Puretie',
    'AgentCooper',
    'LauraPalmer',
    'BobbyBriggs',
    'AudreyHorne',
    'DeputyHawk',
    'BigEdHurley',
    'NormaJennings',
  ];

  /// What one point of the sample is in the unit of the statistic: the game
  /// counts times in ticks and ways in centimetres.
  double get step {
    if (doc.sourceKey != 'statistic') return 1;
    final String statistic = doc.sourceValue.toUpperCase();
    return statistic.contains('MINUTE') || statistic.contains('TIME')
        ? 7200
        : statistic.endsWith('_ONE_CM')
        ? 10000
        : 1;
  }

  List<LeaderboardEntry> get _entries {
    // The one who looks is among them.
    final List<String> names = <String>[
      ..._others.where((String name) => name != sample.name).take(players - 1),
    ]..insert(1, sample.name);
    return <LeaderboardEntry>[
      for (final (int at, String name) in names.indexed)
        if (doc.includeOffline || at < _online)
          (
            name: name,
            allTime: _values[at] * step + (gained[name] ?? 0),
            period: (_values[at] / 4).floor() * step + (gained[name] ?? 0),
          ),
    ];
  }

  late final List<BoardRow> rows = <BoardRow>[
    for (final LeaderboardEntry entry in rankLeaderboard(
      _entries,
      size: doc.size,
      order: doc.order == 'ascending' ? 'asc' : doc.order,
      reset: doc.reset,
    ))
      (
        player: entry.name,
        name: _format(doc.nameFormat, entry),
        value: leaderboardValue(entry, doc.reset),
        text: _format(doc.valueFormat, entry),
      ),
  ];

  String _format(String template, LeaderboardEntry entry) => renderGlossLine(
    template,
    viewerAware: false,
    expressionSamples: sample.texts(
      more: <String, Object>{
        'name': entry.name,
        'value': leaderboardValue(entry, doc.reset),
      },
    ),
  ).renderedText;

  /// How far down a text can ask in the sample.
  static const int _deepest = 100;

  /// The names of `LeaderboardNamespace`.
  Map<String, Object> variables(int nowMs) {
    final int own = rows.indexWhere(
      (BoardRow row) => row.player == sample.name,
    );
    Map<String, Object> of(String place, int rank) {
      final BoardRow? row = rank < 1 || rank > rows.length
          ? null
          : rows[rank - 1];
      return <String, Object>{
        'leaderboard.$id.$place.rank': row == null ? 0.0 : rank.toDouble(),
        'leaderboard.$id.$place.name': row?.name ?? '',
        'leaderboard.$id.$place.value': row?.value ?? 0.0,
        'leaderboard.$id.$place.formatted': row?.text ?? '',
        'leaderboard.$id.$place.uuid': '',
      };
    }

    return <String, Object>{
      'leaderboard.$id.size': rows.length.toDouble(),
      'leaderboard.$id.resetAt': leaderboardNextReset(doc.reset, nowMs) / 1000,
      for (int rank = 1; rank <= _deepest; rank++) ...of('$rank', rank),
      ...of('me', own + 1),
    };
  }
}

/// What the leaderboards of a workspace answer in its texts.
final class SampleBoards {
  SampleBoards._(this._made, this.values);

  static final Expando<SampleBoards> _known = Expando<SampleBoards>();

  final List<Object?> _made;
  final Map<String, Object> values;

  static Map<String, Object> valuesOf(EditorStore store, Sample sample) {
    final List<(String, String)> written = <(String, String)>[
      for (final WorkspaceDoc doc in store.workspace.docs)
        if (doc.kind == DocumentTypes.leaderboard.kind)
          if (doc.runtimeId case final String id) (id, doc.json),
    ];
    if (written.isEmpty) return const <String, Object>{};
    final String? shared = <String>[
      for (final WorkspaceDoc doc in store.workspace.docs)
        if (doc.kind == DocumentTypes.presets.kind) doc.json,
    ].firstOrNull;
    final List<Object?> made = <Object?>[
      sample.name,
      shared,
      for (final (String id, String json) in written) ...<Object?>[id, json],
    ];
    final SampleBoards? before = _known[store];
    if (before != null && _same(before._made, made)) return before.values;
    final DocumentPresets presets = DocumentPresets.shared(shared);
    final Map<String, Object> values = <String, Object>{};
    for (final (String id, String json) in written) {
      try {
        values.addAll(
          SampleBoard(
            id,
            decodeGlossLeaderboardDoc(presets.resolve('leaderboard', json)),
            sample,
          ).variables(DateTime.now().millisecondsSinceEpoch),
        );
      } on FormatException {
        continue;
      } on HuiFormatException {
        continue;
      }
    }
    _known[store] = SampleBoards._(made, values);
    return values;
  }

  static bool _same(List<Object?> a, List<Object?> b) =>
      a.length == b.length &&
      a.indexed.every(((int, Object?) it) => b[it.$1] == it.$2);
}
