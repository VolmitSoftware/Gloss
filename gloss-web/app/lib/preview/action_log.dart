import '../l10n/hui_localizations.dart';
import '../model/hui_actions.dart';
import '../stage/hud/stage_event.dart';

/// What an action of a press did, as the list of Play says it.
sealed class LoggedAction {
  const LoggedAction();
}

/// A kind of action that needs no more than its name and its text.
final class LoggedRuntimeAction extends LoggedAction {
  const LoggedRuntimeAction(this.type, [this.detail = '']);

  final String type, detail;
}

/// An action that lacks what it needs: a command, a message, a server or a
/// place. The server passes over it.
final class LoggedNothing extends LoggedAction {
  const LoggedNothing(this.type);

  final String type;
}

/// A variable and what it has now. Null once it is cleared.
final class LoggedValue extends LoggedAction {
  const LoggedValue(this.name, this.value);

  final String name;
  final Object? value;
}

/// As `CommandMenuAction.execute` runs it.
final class LoggedCommand extends LoggedAction {
  LoggedCommand({required String command, required String? source})
    : command = _withoutSlash(command),
      rawSource = source ?? '';

  /// Without one leading slash, so `//me` reaches the server as `/me`.
  final String command;

  /// As it is written.
  final String rawSource;

  /// `GLOBAL` is the name that Gson also reads.
  bool get asPlayer => rawSource != 'server' && rawSource != 'GLOBAL';
  bool get asConsole => !asPlayer;

  /// Another name counts as the player.
  bool get sourceRecognized =>
      huiCommandSources.contains(rawSource) ||
      rawSource == 'PLAYER' ||
      rawSource == 'GLOBAL';

  static String _withoutSlash(String raw) {
    final String trimmed = raw.trim();
    return trimmed.startsWith('/') ? trimmed.substring(1) : trimmed;
  }
}

final class LoggedSound extends LoggedAction {
  const LoggedSound({
    required this.key,
    required this.category,
    required this.volume,
    required this.pitch,
  });

  final String key;

  /// The `source` of the action.
  final String category;
  final double volume, pitch;

  bool get inaudible => volume == 0;
  bool get categoryMissing => category.trim().isEmpty;
}

final class LoggedMessage extends LoggedAction {
  const LoggedMessage(this.message);

  final String message;

  bool get hasStrippedInteractions {
    final String lowercase = message.toLowerCase();
    return lowercase.contains('<click:') || lowercase.contains('<insert:');
  }
}

final class LoggedTeleport extends LoggedAction {
  const LoggedTeleport(this.action);

  final HuiTeleportAction action;
}

final class LoggedConnect extends LoggedAction {
  const LoggedConnect(this.server);

  final String server;
}

final class LoggedNavigation extends LoggedAction {
  const LoggedNavigation({required this.mode, required this.target});

  final String mode, target;
}

/// The line of [action], whose texts are filled in. [values] are the variables
/// after it.
LoggedAction loggedActionFrom(
  HuiAction action, {
  Map<String, Object> values = const <String, Object>{},
}) => switch (action) {
  HuiCommandAction(:final String command, :final String source) =>
    _isCommand(command)
        ? LoggedCommand(command: command, source: source)
        : LoggedNothing(action.type),
  HuiSoundAction() => LoggedSound(
    key: action.sound,
    category: action.source,
    volume: action.volume,
    pitch: action.pitch,
  ),
  HuiMessageAction(:final String message) =>
    message.trim().isEmpty
        ? LoggedNothing(action.type)
        : LoggedMessage(message),
  HuiTeleportAction() || HuiConnectAction()
      when StageEvent.ofAction(action.toJson()) == null =>
    LoggedNothing(action.type),
  HuiTeleportAction() => LoggedTeleport(action),
  HuiConnectAction(:final String server) => LoggedConnect(server),
  HuiNavigateAction(:final String mode, :final String target) =>
    LoggedNavigation(mode: mode, target: target),
  HuiRuntimeAction() => _runtime(action.toJson(), values),
};

LoggedAction _runtime(Map<String, Object?> action, Map<String, Object> values) {
  final String type = '${action['type']}';
  final String? variable = switch (type) {
    'setSession' => 'session.${action['var']}',
    'setState' || 'addState' || 'clearState' => 'state.${action['key']}',
    _ => null,
  };
  if (variable != null) return LoggedValue(variable, values[variable]);
  if (_needy.contains(type) && StageEvent.ofAction(action) == null) {
    return LoggedNothing(type);
  }
  return LoggedRuntimeAction(type, _detailOf(action));
}

/// The server passes over these when something is missing.
const Set<String> _needy = <String>{
  'title',
  'actionbar',
  'bossbar',
  'broadcast',
  'book',
  'surface',
  'inventory',
  'emit',
  'give',
  'take',
  'effect',
  'particle',
  'sky',
  'camera',
  'glow',
};

/// Where the kinds of actions have what tells one from another.
const List<String> _tellingKeys = <String>[
  'title',
  'text',
  'message',
  'label',
  'item',
  'surface',
  'id',
  'name',
  'effect',
  'particle',
  'color',
  'purpose',
  'amount',
];

String _detailOf(Map<String, Object?> action) {
  for (final String key in _tellingKeys) {
    final String said = switch (action[key]) {
      final String text => text.trim(),
      final num number => '$number',
      {'item': final String item} => item,
      {'block': final String block} => block,
      _ => '',
    };
    if (said.isNotEmpty) return said;
  }
  return '';
}

String actionClickTriggerLabel(String trigger) => switch (trigger) {
  'left_click' => huiText('left click'),
  'right_click' => huiText('right click'),
  'shift_left_click' => huiText('sneak + left click'),
  'shift_right_click' => huiText('sneak + right click'),
  'any' => huiText('any click'),
  _ => trigger,
};

bool _isCommand(String command) {
  final String trimmed = command.trim();
  return trimmed.isNotEmpty && trimmed != '/';
}
