import '../../../l10n/hui_localizations.dart';
import '../hud_mark.dart';
import '../hud_state.dart';
import '../hud_text.dart';

final class HudBossBar {
  const HudBossBar(
    this.name,
    this.progress, {
    double? goal,
    this.color = 'white',
    this.notches = 0,
    this.priority = 40,
    this.flags = const <String>[],
    this.id,
  }) : goal = goal ?? progress;

  final HudLine name;

  /// From 0 to 1.
  final double progress;

  /// Where a bar that moves is going.
  final double goal;

  /// One of the seven colours of the game.
  final String color;

  /// 6, 10, 12, 20, or 0 for a bar without notches.
  final int notches;

  /// The higher one stays when there are too many.
  final int priority;

  /// What it does to the world around it: `darken_sky`, `create_fog` and
  /// `play_boss_music`.
  final List<String> flags;

  /// Answers a press on the bar.
  final Object? id;

  /// `LerpingBossEvent`: a bar goes to a new value within 100 milliseconds.
  static double moved(double from, double to, double milliseconds) =>
      from + (to - from) * (milliseconds / 100).clamp(0, 1);
}

final class HudBossBars implements HudPart {
  const HudBossBars(this.bars);

  final List<HudBossBar> bars;

  static const int width = 182, height = 5;

  /// `Mth.lerpDiscrete`: something is left of a bar until it is empty.
  static int filled(double progress) =>
      (progress * (width - 1)).floor() + (progress > 0 ? 1 : 0);

  @override
  void lay(HudSheet sheet) {
    final int left = sheet.middle - 91;
    int y = 12;
    for (final HudBossBar bar in bars) {
      _bar(sheet, bar, left, y);
      sheet.words(
        bar.name,
        sheet.middle - sheet.font.width(bar.name) ~/ 2,
        y - 9,
      );
      if (bar.id case final Object id) {
        sheet.spot(id, left, y - 9, width, height + 9, label: bar.name.plain);
      }
      y += 19;
      if (y >= sheet.height ~/ 3) break;
    }
  }

  static void _bar(HudSheet sheet, HudBossBar bar, int x, int y) {
    final int full = filled(bar.progress);
    for (final (String part, int cut) in <(String, int)>[
      ('background', width),
      if (full > 0) ('progress', full),
    ]) {
      sheet.image('boss_bar/${bar.color}_$part', x, y, cut: cut);
      if (bar.notches > 0) {
        sheet.image('boss_bar/notched_${bar.notches}_$part', x, y, cut: cut);
      }
    }
  }

  @override
  Iterable<String> get spoken => <String>[
    for (final HudBossBar bar in bars) ...<String>[
      bar.name.plain,
      '${huiText('Progress')} ${(bar.goal * 100).round()}%',
    ],
  ];
}
