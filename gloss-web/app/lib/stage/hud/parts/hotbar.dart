import 'dart:math' as math;

import '../../sample.dart';
import '../hud_mark.dart';
import '../hud_state.dart';
import '../hud_text.dart';
import 'item.dart';

/// A dot of the locator bar.
final class HudDot {
  const HudDot(
    this.angle, {
    required this.sprite,
    required this.color,
    this.address,
    this.pitch = 0,
    this.id,
    this.label,
    this.onPress,
  });

  /// Where the target is from the middle of the view, in degrees.
  final double angle;

  /// Below `hud/locator_bar_dot/`.
  final String sprite;

  /// An image of the workspace that takes the place of [sprite].
  final String? address;

  /// `0xRRGGBB`.
  final int color;

  /// 1 for a target over the view, -1 for one under it.
  final int pitch;
  final Object? id;
  final String? label;
  final void Function()? onPress;
}

/// The hotbar with everything that stands on it.
final class HudHotbar implements HudPart {
  const HudHotbar({
    this.health = 20,
    this.maxHealth = 20,
    this.food = 20,
    this.armor = 0,
    this.level = 0,
    this.experience = 0,
    this.survives = true,
    this.holds = true,
    this.items = const <HudItem?>[],
    this.selected = 0,
    this.dots,
  });

  /// As the sample is. A spectator has only the locator bar.
  static HudHotbar? of(
    Sample sample, {
    List<HudItem?> items = const <HudItem?>[],
    List<HudDot>? dots,
  }) => switch (sample.gameMode) {
    SampleGameMode.spectator =>
      dots == null
          ? null
          : HudHotbar(survives: false, holds: false, dots: dots),
    _ => HudHotbar(
      health: sample.health,
      maxHealth: sample.maxHealth,
      level: sample.level,
      experience: .62,
      survives: sample.gameMode != SampleGameMode.creative,
      items: items,
      dots: dots,
    ),
  };

  /// In half hearts.
  final double health, maxHealth;

  /// In halves.
  final int food, armor;
  final int level;

  /// How full the bar is, from 0 to 1.
  final double experience;

  /// Whether the player has hearts, food and experience.
  final bool survives;

  /// Whether the player has the slots.
  final bool holds;
  final List<HudItem?> items;
  final int selected;

  /// The locator bar takes the place of the experience, also when it is empty.
  final List<HudDot>? dots;

  @override
  void lay(HudSheet sheet) {
    final int left = sheet.middle - 91;
    if (holds) {
      sheet
        ..image('hud/hotbar', left, sheet.height - 22)
        ..image(
          'hud/hotbar_selection',
          left - 1 + selected * 20,
          sheet.height - 23,
        );
    }
    for (final (int i, HudItem? item) in items.indexed) {
      item?.lay(sheet, left + 3 + i * 20, sheet.height - 19);
    }
    if (dots case final List<HudDot> dots) {
      _locator(sheet, dots);
    } else if (survives) {
      _experience(sheet);
    }
    if (survives) {
      _hearts(sheet, left);
      _food(sheet, left + 182);
      if (level > 0) _level(sheet);
    }
  }

  void _experience(HudSheet sheet) {
    final int left = (sheet.width - 182) ~/ 2, top = sheet.height - 29;
    sheet.image('hud/experience_bar_background', left, top);
    final int full = (experience * 183).truncate();
    if (full > 0) {
      sheet.image('hud/experience_bar_progress', left, top, cut: full);
    }
  }

  void _level(HudSheet sheet) {
    final HudLine number = HudLine.plain('$level', color: 0x80FF20);
    final HudLine outline = HudLine.plain('$level', color: 0x000000);
    final int x = (sheet.width - sheet.font.width(number)) ~/ 2;
    final int y = sheet.height - 35;
    for (final (int dx, int dy) in const <(int, int)>[
      (1, 0),
      (-1, 0),
      (0, 1),
      (0, -1),
    ]) {
      sheet.words(outline, x + dx, y + dy, shadow: false);
    }
    sheet.words(number, x, y, shadow: false);
  }

  /// `Hud.extractPlayerHealth` and `extractHearts`.
  void _hearts(HudSheet sheet, int left) {
    final int top = sheet.height - 39;
    final int now = health.ceil();
    final double most = math.max(maxHealth, now.toDouble());
    final int rows = (most / 20).ceil();
    final int rowHeight = math.max(10 - (rows - 2), 3);
    if (armor > 0) {
      final int y = top - (rows - 1) * rowHeight - 10;
      for (int i = 0; i < 10; i++) {
        final String part = i * 2 + 1 < armor
            ? 'full'
            : i * 2 + 1 == armor
            ? 'half'
            : 'empty';
        sheet.image('hud/armor_$part', left + i * 8, y);
      }
    }
    final math.Random shake = math.Random(sheet.tick);
    for (int i = (most / 2).ceil() - 1; i >= 0; i--) {
      final int x = left + i % 10 * 8;
      int y = top - i ~/ 10 * rowHeight;
      if (now <= 4) y += shake.nextInt(2);
      sheet.image('hud/heart/container', x, y);
      if (i * 2 < now) {
        sheet.image('hud/heart/${i * 2 + 1 == now ? 'half' : 'full'}', x, y);
      }
    }
  }

  void _food(HudSheet sheet, int right) {
    final int top = sheet.height - 39;
    for (int i = 0; i < 10; i++) {
      final int x = right - i * 8 - 9;
      sheet.image('hud/food_empty', x, top);
      if (i * 2 + 1 < food) sheet.image('hud/food_full', x, top);
      if (i * 2 + 1 == food) sheet.image('hud/food_half', x, top);
    }
  }

  /// `LocatorBar`.
  void _locator(HudSheet sheet, List<HudDot> dots) {
    final int top = sheet.height - 29;
    final int middle = ((sheet.width - 9) / 2).ceil();
    sheet.image(
      'hud/locator_bar_background',
      (sheet.width - 182) ~/ 2,
      top,
      width: 182,
      height: 5,
    );
    for (final HudDot dot in dots) {
      if (dot.angle <= -60 || dot.angle > 60) continue;
      final int x = middle + (dot.angle * 173 / 2 / 60).floor();
      if (dot.address case final String address) {
        sheet.picture(address, x, top - 2, 9, 9, tint: dot.color);
      } else {
        sheet.image(
          'hud/locator_bar_dot/${dot.sprite}',
          x,
          top - 2,
          tint: dot.color,
        );
      }
      if (dot.id case final Object id) {
        sheet.spot(
          id,
          x - 2,
          top - 6,
          13,
          17,
          label: dot.label,
          onPress: dot.onPress,
        );
      }
      if (dot.pitch != 0) {
        // Two pictures: 10 ticks the first, 4 ticks the second.
        final bool up = dot.pitch > 0;
        sheet.image(
          'hud/locator_bar_arrow_${up ? 'up' : 'down'}',
          x + 1,
          top + (up ? -6 : 6),
          height: 5,
          top: sheet.tick % 14 < 10 ? 0 : 5,
        );
      }
    }
  }

  @override
  Iterable<String> get spoken => const <String>[];
}
