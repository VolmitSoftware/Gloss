import '../../../l10n/hui_localizations.dart';
import '../hud_mark.dart';
import '../hud_text.dart';
import 'controls.dart';
import 'window.dart';

/// `PauseScreen` of a player on a server.
final class HudPauseMenu implements HudWindow {
  const HudPauseMenu({required this.links});

  /// Whether the server has links. Their button is [serverLinks], the last one
  /// is [leave].
  final bool links;

  static const Object serverLinks = 'server-links', leave = 'server-leave';

  @override
  bool get fillsScreen => false;
  @override
  bool get blurs => true;

  @override
  void lay(HudSheet sheet) {
    sheet
      ..fill(0, 0, sheet.width, sheet.height, 0x40000000)
      ..centered(HudLine.plain(huiText('Game Menu')), sheet.middle, 40);
    // Six rows of 24, of which the first has 50 above it.
    final int height = 70 + 24 * (links ? 5 : 4);
    final int left = sheet.middle - 102;
    int y = ((sheet.height - height) * .25).toInt() + 50;
    void wide(String label, {Object? id}) {
      layButton(sheet, HudLine.plain(label), left, y, 204, id: id);
      y += 24;
    }

    void halves(String one, String other) {
      layButton(sheet, HudLine.plain(one), left, y, 98);
      layButton(sheet, HudLine.plain(other), left + 106, y, 98);
      y += 24;
    }

    wide(huiText('Back to Game'));
    halves(huiText('Advancements'), huiText('Statistics'));
    for (final (int i, (String icon, int size)) in _icons.indexed) {
      final int x = sheet.middle - 46 + i * 24;
      layButton(sheet, HudLine.empty, x, y, 20);
      sheet.image(icon, x + 10 - size ~/ 2, y + 10 - size ~/ 2);
    }
    y += 24;
    if (links) wide(huiText('Server Links...'), id: serverLinks);
    halves(huiText('Options...'), huiText('World Options...'));
    wide(huiText('Disconnect'), id: leave);
  }

  static const List<(String, int)> _icons = <(String, int)>[
    ('friends/friends', 16),
    ('pause_menu/other_players', 16),
    ('pause_menu/bug', 13),
    ('pause_menu/feedback', 20),
  ];

  @override
  Iterable<String> get spoken => <String>[huiText('Game Menu')];
}
