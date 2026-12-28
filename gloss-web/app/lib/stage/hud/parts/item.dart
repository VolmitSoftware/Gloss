import '../hud_mark.dart';
import '../hud_text.dart';

/// A stack of items as a slot shows it.
final class HudItem {
  const HudItem(this.name, {this.picture, this.count = 1});

  /// Stands in the slot while there is no picture of the item.
  final String name;
  final String? picture;
  final int count;

  void lay(HudSheet sheet, int x, int y) {
    if (picture case final String picture) {
      sheet.picture(picture, x, y, 16, 16);
    } else {
      final HudLine letters = HudLine.plain(_initials);
      sheet.words(letters, x + 8 - sheet.font.width(letters) ~/ 2, y + 4);
    }
    if (count > 1) {
      final HudLine number = HudLine.plain('$count');
      sheet.words(number, x + 17 - sheet.font.width(number), y + 9);
    }
  }

  String get _initials => <String>[
    for (final String word in name.split(' ').take(2))
      if (word.isNotEmpty) word[0].toUpperCase(),
  ].join();
}
