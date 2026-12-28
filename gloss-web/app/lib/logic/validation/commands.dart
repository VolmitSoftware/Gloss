part of '../validation.dart';

/// Stack sizes above this are refused by the client, not by Gloss.
const int huiMaxStackCount = 99;

/// The merged plugin's one root plus its Director aliases
/// (`CommandGloss.java:10`). Director resolves both command and subcommand
/// names with `equalsIgnoreCase`.
const Set<String> _glossCommandRoots = <String>{'gloss', 'gl', 'glo', 'gg'};

/// The retired `/holoui` root and its aliases (`HoloCommand.java:38` in the
/// pre-merger plugin). The merged plugin registers NONE of these — a click
/// dispatching one prints Bukkit's unknown-command line — but imports
/// carrying them stay recognized forever so old documents never hard-fail;
/// validation warns and names the `/gloss` replacement instead.
const Set<String> _retiredHoloCommandRoots = <String>{
  'holoui',
  'holo',
  'hui',
  'holou',
  'hu',
};

/// The `/gloss menu` subtree's group name plus its alias
/// (`CommandGlossMenu.java:36`).
const Set<String> _glossMenuGroupNames = <String>{'menu', 'menus'};

/// `/gloss menu` subcommands (`CommandGlossMenu.java`), used to spell the
/// replacement for a retired `/holoui <sub>` — the old tree's root-level
/// subs moved under `menu` wholesale.
const Set<String> _glossMenuSubcommands = <String>{
  'list',
  'create',
  'open',
  'back',
  'close',
  'move',
  'builder',
  'edit',
  'addrow',
  'insertrow',
  'setrow',
  'removerow',
  'offsetrow',
  'seticon',
  'style',
  'image',
  'new',
  'copy',
};

/// Subcommands that return early unless the sender is a `Player`.
const Set<String> _huiPlayerOnlySubcommands = <String>{
  'open',
  'back',
  'close',
  'move',
};

final RegExp _whitespacePattern = RegExp(r'\s+');

List<String> _commandTokens(String command) {
  final String trimmed = command.trim();
  final String body = trimmed.startsWith('/') ? trimmed.substring(1) : trimmed;
  return body
      .split(_whitespacePattern)
      .where((String token) => token.isNotEmpty)
      .toList();
}

/// The player-only command as the file spells its tree, `gloss menu move`
/// or `holoui move`, for messages that quote it. Null when [command] is not
/// player-only. Recognizes both trees: the merged `/gloss menu <sub>`
/// (`CommandGlossMenu.java`) and the retired flat `/holoui <sub>`.
///
/// `open` is the exception in both: its menu argument defaults to `*`, and
/// `*` returns through `list(sender)` before the Player check
/// (`CommandGlossMenu.java:134-137`), so a bare `open` genuinely does work
/// from the console.
String? huiPlayerOnlyCommandLabel(String command) {
  final List<String> tokens = _commandTokens(command);
  if (tokens.length < 2) return null;
  final String root = tokens[0].toLowerCase();
  final String subcommand;
  final String label;
  final List<String> arguments;
  if (_glossCommandRoots.contains(root)) {
    // The merged tree: the player-only subs live under `gloss menu`.
    if (tokens.length < 3 ||
        !_glossMenuGroupNames.contains(tokens[1].toLowerCase())) {
      return null;
    }
    subcommand = tokens[2].toLowerCase();
    label = 'gloss menu $subcommand';
    arguments = tokens.sublist(3);
  } else if (_retiredHoloCommandRoots.contains(root)) {
    // The retired flat tree, kept recognized for imported documents.
    subcommand = tokens[1].toLowerCase();
    label = 'holoui $subcommand';
    arguments = tokens.sublist(2);
  } else {
    return null;
  }
  if (!_huiPlayerOnlySubcommands.contains(subcommand)) return null;
  if (subcommand == 'open' && (arguments.isEmpty || arguments[0] == '*')) {
    return null;
  }
  return label;
}

/// The `/gloss` spelling a retired `/holoui` command should use, or null
/// when [command] does not target a retired root. Known old subcommands
/// moved under `gloss menu`; anything else at least moves to the `/gloss`
/// root.
String? huiRetiredCommandReplacement(String command) {
  final List<String> tokens = _commandTokens(command);
  if (tokens.isEmpty) return null;
  if (!_retiredHoloCommandRoots.contains(tokens[0].toLowerCase())) {
    return null;
  }
  if (tokens.length >= 2 &&
      _glossMenuSubcommands.contains(tokens[1].toLowerCase())) {
    return <String>[
      'gloss menu',
      tokens[1].toLowerCase(),
      ...tokens.sublist(2),
    ].join(' ');
  }
  return <String>['gloss', ...tokens.sublist(1)].join(' ');
}
