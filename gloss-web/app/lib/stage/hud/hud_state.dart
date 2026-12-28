import 'hud_text.dart';
import 'parts/boss_bars.dart';
import 'parts/chat.dart';
import 'parts/hotbar.dart';
import 'parts/messages.dart';
import 'parts/sidebar.dart';
import 'parts/tab_list.dart';
import 'parts/window.dart';
import 'hud_mark.dart';

/// A part of the player's screen, such as the sidebar.
abstract interface class HudPart {
  void lay(HudSheet sheet);

  /// What it says, from top to bottom, for somebody who cannot see it.
  Iterable<String> get spoken;
}

/// Everything on the player's screen at one moment.
final class HudState {
  const HudState({
    this.behind = const <HudPart>[],
    this.hotbar,
    this.bossBars = const <HudBossBar>[],
    this.sidebar,
    this.actionBar,
    this.title,
    this.chat,
    this.tab,
    this.window,
    this.onNamed,
  });

  /// Texts in the world, seen through the screen.
  final List<HudPart> behind;

  /// Null for a spectator.
  final HudHotbar? hotbar;

  /// The first one is the uppermost.
  final List<HudBossBar> bossBars;
  final HudSidebar? sidebar;
  final HudActionBar? actionBar;
  final HudTitle? title;
  final HudChat? chat;

  /// While the Tab key is held.
  final HudTab? tab;

  /// A chest, a dialog or a menu in front of the world.
  final HudWindow? window;

  /// Takes the presses on whatever has none of its own.
  final void Function(Object id)? onNamed;

  HudState copyWith({
    List<HudPart>? behind,
    HudHotbar? hotbar,
    List<HudBossBar>? bossBars,
    HudSidebar? sidebar,
    HudActionBar? actionBar,
    HudTitle? title,
    HudChat? chat,
    HudTab? tab,
    HudWindow? window,
    void Function(Object id)? onNamed,
  }) => HudState(
    behind: behind ?? this.behind,
    hotbar: hotbar ?? this.hotbar,
    bossBars: bossBars ?? this.bossBars,
    sidebar: sidebar ?? this.sidebar,
    actionBar: actionBar ?? this.actionBar,
    title: title ?? this.title,
    chat: chat ?? this.chat,
    tab: tab ?? this.tab,
    window: window ?? this.window,
    onNamed: onNamed ?? this.onNamed,
  );

  /// In the order in which the client draws them (`Hud.extractRenderState`).
  List<HudPart> get parts => <HudPart>[
    if (window == null || !window!.fillsScreen) ...<HudPart>[
      ...behind,
      ?hotbar,
      if (bossBars.isNotEmpty) HudBossBars(bossBars),
      ?sidebar,
      ?actionBar,
      ?title,
      ?chat,
      ?tab,
    ],
    ?window,
  ];

  HudSheet lay(HudSheet sheet) {
    for (final HudPart part in parts) {
      // A window takes the pointer from everything behind it.
      if (part is HudWindow) {
        sheet.spots.clear();
        if (part.blurs) sheet.behind = sheet.marks.length;
      }
      part.lay(sheet);
    }
    if (onNamed case final void Function(Object id) named) {
      sheet.spots.setAll(0, <HudSpot>[
        for (final HudSpot spot in sheet.spots)
          spot.onPress == null ? spot.pressing(() => named(spot.id)) : spot,
      ]);
    }
    return sheet;
  }

  Iterable<String> get spoken =>
      parts.expand((HudPart part) => part.spoken).where(_says);

  static bool _says(String line) => line.trim().isNotEmpty;
}

/// Text of a part for [HudPart.spoken].
Iterable<String> spokenLines(Iterable<HudLine?> lines) =>
    lines.nonNulls.map((HudLine line) => line.plain);
