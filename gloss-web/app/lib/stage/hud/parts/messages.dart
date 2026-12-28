import '../hud_mark.dart';
import '../hud_state.dart';
import '../hud_text.dart';

/// The line over the hotbar.
final class HudActionBar implements HudPart {
  const HudActionBar(this.line, {this.alpha = 1});

  final HudLine line;
  final double alpha;

  /// How long the client keeps a line that is not sent again.
  static const int ticks = 60;

  /// `Hud.extractOverlayMessage`: whole until [left] is 20 ticks, then even.
  /// Gloss clears its own texts, so only a line of others comes to that.
  static double alphaFor(double left) =>
      (left * 255 / 20).truncate().clamp(0, 255) / 255;

  @override
  void lay(HudSheet sheet) {
    final int left = sheet.middle - sheet.font.width(line) ~/ 2;
    final int top = sheet.height - 68 - 4;
    sheet
      ..words(line, left, top, alpha: alpha)
      ..tagged(line, left, top);
  }

  @override
  Iterable<String> get spoken => spokenLines(<HudLine>[line]);
}

/// The large text in the middle, and the smaller one under it.
final class HudTitle implements HudPart {
  const HudTitle(this.title, {this.subtitle, this.alpha = 1, this.id});

  final HudLine title;
  final HudLine? subtitle;
  final double alpha;

  /// Answers a press on the title.
  final Object? id;

  /// `Hud.extractTitle`: even in, whole, even out. [age] counts from the
  /// moment it arrived.
  static double alphaFor(double age, int fadeIn, int stay, int fadeOut) {
    final double left = fadeIn + stay + fadeOut - age;
    if (age < 0 || left <= 0) return 0;
    final double alpha = left > fadeOut + stay
        ? age * 255 / fadeIn
        : left <= fadeOut
        ? left * 255 / fadeOut
        : 255;
    return alpha.truncate().clamp(0, 255) / 255;
  }

  @override
  void lay(HudSheet sheet) {
    final int middle = sheet.height ~/ 2;
    final int half = sheet.font.width(title) ~/ 2 * 4;
    if (id case final Object id) {
      sheet.spot(
        id,
        sheet.middle - half,
        middle - 40,
        half * 2,
        36,
        label: title.plain,
      );
    }
    sheet.words(
      title,
      sheet.middle - half,
      middle - 40,
      scale: 4,
      alpha: alpha,
    );
    if (subtitle case final HudLine subtitle) {
      sheet.words(
        subtitle,
        sheet.middle - sheet.font.width(subtitle) ~/ 2 * 2,
        middle + 10,
        scale: 2,
        alpha: alpha,
      );
    }
  }

  @override
  Iterable<String> get spoken => spokenLines(<HudLine?>[title, subtitle]);
}
