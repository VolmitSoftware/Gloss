import 'dart:math' as math;

import '../../logic/surface_line.dart';
import '../../logic/surface_selection.dart' show glossSurfaceStyleSegments;
import 'parts/boss_bars.dart' show HudBossBar;

/// Something that reaches the player: what an action, a trigger or a sent
/// message does on the screen. Texts are as they are written in the document.
///
/// ```dart
/// for (final StageEvent event in run.press(...)) {
///   hud.answer(event, playback.ticks);
/// }
/// ```
sealed class StageEvent {
  const StageEvent();

  /// What an action of a document does, or null for one that has nothing to do
  /// with the screen or that Gloss leaves out because something is missing.
  static StageEvent? ofAction(Map<String, Object?> action) {
    String? text(String key) => switch (action[key]) {
      final String text when text.trim().isNotEmpty => text,
      _ => null,
    };
    int ticks(String key, int fallback, int least, int most) =>
        switch (action[key]) {
          final num value => value.toInt().clamp(least, most),
          _ => fallback,
        };
    final int priority =
        surfacePriorities[text('priority') ?? 'notice'] ??
        surfacePriorities['notice']!;
    switch (action['type']) {
      case 'message' || 'broadcast':
        final String? message = text('message');
        return message == null ? null : MessageEvent(message);
      case 'title':
        final String? title = text('title');
        return title == null
            ? null
            : TitleEvent(
                title,
                subtitle: text('subtitle'),
                fadeIn: ticks('fadeInTicks', 10, 0, 1200),
                stay: ticks('stayTicks', 40, 0, 1200),
                fadeOut: ticks('fadeOutTicks', 10, 0, 1200),
                priority: priority,
              );
      case 'actionbar':
        final String? line = text('text');
        final Object? slots = action['slots'];
        return line == null
            ? null
            : ActionBarEvent(
                line,
                ticks: ticks('ticks', 60, 1, 1728000),
                slots: slots is List<Object?> && slots.isNotEmpty
                    ? slots.whereType<String>().toSet().toList()
                    : const <String>['center'],
                priority: priority,
              );
      case 'bossbar':
        final String? id = text('id'), title = text('title');
        if (id == null || title == null) return null;
        return BossBarEvent(
          id,
          title,
          // Only a number counts here, unlike in a surface.
          progress: (double.tryParse('${action['progress']}') ?? 1)
              .clamp(0, 1)
              .toDouble(),
          color: text('color') ?? 'white',
          notches: glossSurfaceStyleSegments(text('style') ?? 'solid'),
          ticks: ticks('ticks', 100, 0, 1728000),
          priority: priority,
        );
      case 'sound':
        final String? sound = text('sound');
        return sound == null ? null : SoundEvent(sound);
      case 'command':
        final String? command = text('command');
        return command == null ? null : CommandEvent(command);
      case 'teleport':
        final String world = text('world') ?? '';
        if (world.length > 255 || !_worldKey.hasMatch(world)) return null;
        return switch (<Object?>[
          for (final String key in const <String>[
            'x',
            'y',
            'z',
            'yaw',
            'pitch',
          ])
            action[key],
        ]) {
          <Object?>[
            final num x,
            final num y,
            final num z,
            final num yaw,
            final num pitch,
          ]
              when <num>[x, y, z, yaw, pitch].every((num it) => it.isFinite) =>
            TeleportEvent(
              world,
              x: x.toDouble(),
              y: y.toDouble(),
              z: z.toDouble(),
              yaw: yaw.toDouble(),
              pitch: pitch.toDouble(),
            ),
          _ => null,
        };
      case 'connect':
        final String server = text('server') ?? '';
        return _serverName.hasMatch(server) ? ConnectEvent(server) : null;
      case 'book':
        return switch (action['pages']) {
          final List<Object?> pages when pages.isNotEmpty => BookEvent(<String>[
            for (final Object? page in pages) '${page ?? ''}',
          ]),
          _ => null,
        };
      case 'prompt':
        return PromptEvent(action);
      case 'dialog':
        return DialogEvent(action);
      case 'surface':
        final String? id = text('surface');
        return id == null ? null : SurfaceEvent(id);
      case 'inventory':
        final String? id = text('id');
        return id == null
            ? null
            : InventoryEvent(
                id,
                args: switch (action['args']) {
                  final Map<String, Object?> args => args,
                  _ => const <String, Object?>{},
                },
              );
      case 'navigate':
        final String mode = text('mode') ?? 'push';
        final String? target = text('target');
        return target == null &&
                const <String>{'push', 'replace', 'page'}.contains(mode)
            ? null
            : NavigateEvent(mode, target);
      case 'close':
        return const CloseEvent();
      case 'emit' ||
          'give' ||
          'take' ||
          'effect' ||
          'particle' ||
          'sky' ||
          'camera' ||
          'glow':
        return _reachesWorld(action) ? WorldEvent(action) : null;
      default:
        return null;
    }
  }

  static final RegExp _worldKey = RegExp(r'^[a-z0-9._-]+:[a-z0-9/._-]+$');
  static final RegExp _serverName = RegExp(
    r'^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$',
  );

  /// The `invalidReason` of these actions.
  static bool _reachesWorld(Map<String, Object?> action) {
    bool says(String key) => switch (action[key]) {
      final String text => text.trim().isNotEmpty,
      _ => false,
    };
    return switch (action['type']) {
      'emit' => says('name'),
      'give' || 'take' => action['item'] is Map<String, Object?>,
      'effect' =>
        says('effect') &&
            switch (action['ticks']) {
              final num ticks => ticks >= 1,
              _ => false,
            },
      'particle' => says('particle'),
      'sky' =>
        says('purpose') &&
            (action['time'] != null ||
                action['weather'] != null ||
                action['border'] != null),
      'camera' => switch (action['path']) {
        final List<Object?> path => path.isNotEmpty,
        _ => false,
      },
      _ => says('color'),
    };
  }
}

/// A line in chat.
final class MessageEvent extends StageEvent {
  const MessageEvent(this.text);

  final String text;
}

final class TitleEvent extends StageEvent {
  const TitleEvent(
    this.title, {
    this.subtitle,
    this.fadeIn = 10,
    this.stay = 40,
    this.fadeOut = 10,
    this.priority = 30,
  });

  final String title;
  final String? subtitle;
  final int fadeIn, stay, fadeOut, priority;

  int get ticks => math.max(1, fadeIn + stay + fadeOut);
}

/// A text over the hotbar, for [ticks]. [purpose] is who sends it: one that
/// sends again changes its own text.
final class ActionBarEvent extends StageEvent {
  const ActionBarEvent(
    this.text, {
    this.ticks = 60,
    this.slots = const <String>['center'],
    this.priority = 30,
    this.purpose = 'action',
  });

  final String text, purpose;
  final int ticks, priority;
  final List<String> slots;
}

/// A boss bar for [ticks]; 0 takes the one with this [id] away.
final class BossBarEvent extends StageEvent {
  const BossBarEvent(
    this.id,
    this.title, {
    this.progress = 1,
    this.color = 'white',
    this.notches = 0,
    this.ticks = 100,
    this.priority = 30,
    this.flags = const <String>[],
  });

  final String id, title, color;
  final double progress;
  final int notches, ticks, priority;

  /// See [HudBossBar.flags]. The bar of an action has none.
  final List<String> flags;
}

/// Never heard. The stage names it.
final class SoundEvent extends StageEvent {
  const SoundEvent(this.sound);

  final String sound;
}

/// Shown in chat, because the stage has no server that runs it.
final class CommandEvent extends StageEvent {
  const CommandEvent(this.command);

  final String command;
}

/// Takes the player to another place, [world] by its key.
final class TeleportEvent extends StageEvent {
  const TeleportEvent(
    this.world, {
    required this.x,
    required this.y,
    required this.z,
    required this.yaw,
    required this.pitch,
  });

  final String world;
  final double x, y, z, yaw, pitch;
}

/// Sends the player to another server of the proxy.
final class ConnectEvent extends StageEvent {
  const ConnectEvent(this.server);

  final String server;
}

final class BookEvent extends StageEvent {
  const BookEvent(this.pages);

  final List<String> pages;
}

/// Asks for a text. [action] is the action of the document.
final class PromptEvent extends StageEvent {
  const PromptEvent(this.action);

  final Map<String, Object?> action;
}

final class DialogEvent extends StageEvent {
  const DialogEvent(this.action);

  final Map<String, Object?> action;
}

/// Sends the surface with this id.
final class SurfaceEvent extends StageEvent {
  const SurfaceEvent(this.id);

  final String id;
}

/// Opens the chest with this id. Its texts read [args].
final class InventoryEvent extends StageEvent {
  const InventoryEvent(this.id, {this.args = const <String, Object?>{}});

  final String id;
  final Map<String, Object?> args;
}

/// Goes to another page of a list, or to another menu or chest.
final class NavigateEvent extends StageEvent {
  const NavigateEvent(this.mode, this.target);

  /// `page`, `push`, `replace`, `back`, `home` or `close`.
  final String mode;

  /// Null where the mode says enough.
  final String? target;
}

/// Closes what is open.
final class CloseEvent extends StageEvent {
  const CloseEvent();
}

/// What an action does in the world: `emit`, `give`, `take`, `effect`,
/// `particle`, `sky`, `camera` or `glow`. The texts in [action] are filled in,
/// and the `args` of an emit have their values.
final class WorldEvent extends StageEvent {
  const WorldEvent(this.action);

  final Map<String, Object?> action;

  String get type => '${action['type']}';
}
