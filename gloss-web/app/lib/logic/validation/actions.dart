part of '../validation.dart';

extension _Actions on _Validator {
  void _validateActions(List<HuiAction> actions, String path) {
    for (int i = 0; i < actions.length; i++) {
      final HuiAction action = actions[i];
      final String actionPath = '$path[$i]';
      if (!huiActionTriggers.contains(action.trigger)) {
        _add(
          HuiSeverity.error,
          '$actionPath.trigger',
          "Action trigger \"{trigger}\" is not recognized",
          fix: "Use {join}",
          messageArguments: <String, Object?>{'trigger': action.trigger},
          fixArguments: <String, Object?>{'join': huiActionTriggers.join(", ")},
        );
      }
      switch (action) {
        case HuiRuntimeAction():
          break;

        case final HuiCommandAction command:
          _validateCommand(command, actionPath);
        case final HuiSoundAction sound:
          _validateSound(sound, actionPath);
        case final HuiMessageAction message:
          _validateMessage(message, actionPath);
        case final HuiTeleportAction teleport:
          _validateTeleport(teleport, actionPath);
        case final HuiConnectAction connect:
          _validateConnect(connect, actionPath);
        case final HuiNavigateAction navigation:
          _validateNavigation(navigation, actionPath);
          if (_hasMatchingActionAfter(actions, i, navigation.trigger)) {
            _add(
              HuiSeverity.warning,
              actionPath,
              'Navigation stops later actions with the same click trigger',
              fix: 'Move navigation after actions bound to the same trigger',
            );
          }
      }
    }
  }

  bool _hasMatchingActionAfter(
    List<HuiAction> actions,
    int index,
    String navigationTrigger,
  ) {
    for (int next = index + 1; next < actions.length; next++) {
      final String nextTrigger = actions[next].trigger;
      if (navigationTrigger == 'any' ||
          nextTrigger == 'any' ||
          nextTrigger == navigationTrigger) {
        return true;
      }
    }
    return false;
  }

  void _validateMessage(HuiMessageAction action, String path) {
    if (action.message.trim().isEmpty) {
      _add(
        HuiSeverity.error,
        '$path.message',
        'Message is empty; the plugin logs the invalid action and drops it',
        fix: 'Enter the MiniMessage text sent to the clicking player',
      );
    }
    final String lowercase = action.message.toLowerCase();
    if (lowercase.contains('<click:') || lowercase.contains('<insert:')) {
      _add(
        HuiSeverity.warning,
        '$path.message',
        'Message click and insertion events are stripped by the runtime',
        fix: 'Keep MiniMessage formatting, but remove interactive tags',
      );
    }
  }

  void _validateTeleport(HuiTeleportAction action, String path) {
    if (action.world.length > 255 || !_worldKeyPattern.hasMatch(action.world)) {
      _add(
        HuiSeverity.error,
        '$path.world',
        'World must be an explicit lowercase namespace:key',
        fix: 'Use a loaded world key such as minecraft:overworld',
      );
    }
    _validateActionNumber(action.x, '$path.x', 'Teleport X');
    _validateActionNumber(action.y, '$path.y', 'Teleport Y');
    _validateActionNumber(action.z, '$path.z', 'Teleport Z');
    _validateActionNumber(action.yaw, '$path.yaw', 'Teleport yaw');
    _validateActionNumber(action.pitch, '$path.pitch', 'Teleport pitch');
  }

  void _validateConnect(HuiConnectAction action, String path) {
    if (!_proxyServerPattern.hasMatch(action.server)) {
      _add(
        HuiSeverity.error,
        '$path.server',
        'Proxy server name must be 1-64 letters, numbers, dots, underscores, or hyphens',
        fix: 'Enter the exact server name configured on BungeeCord or Velocity',
      );
    }
  }

  void _validateActionNumber(double value, String path, String label) {
    if (!value.isFinite) {
      _add(
        HuiSeverity.error,
        path,
        "{label} must be a finite number",
        fix: 'Enter a normal numeric value',
        messageArguments: <String, Object?>{'label': label},
      );
    }
  }

  void _validateNavigation(HuiNavigateAction action, String path) {
    if (!huiNavigationModes.contains(action.mode)) {
      _add(
        HuiSeverity.error,
        '$path.mode',
        "Navigation mode \"{mode}\" is not recognized",
        fix: "Use {join}",
        messageArguments: <String, Object?>{'mode': action.mode},
        fixArguments: <String, Object?>{'join': huiNavigationModes.join(", ")},
      );
    }
    if (action.requiresTarget && action.target.trim().isEmpty) {
      _add(
        HuiSeverity.error,
        '$path.target',
        'Push and replace navigation require a target menu',
        fix: 'Choose the menu page this action should open',
      );
    }
    final String? targetProblem = action.targetIsMenuId
        ? validateMenuId(action.target)
        : null;
    if (targetProblem != null && action.target.trim().isNotEmpty) {
      _add(
        HuiSeverity.error,
        '$path.target',
        targetProblem,
        fix: 'Use a canonical id such as shops/confirm',
      );
    }
  }

  void _validateCommand(HuiCommandAction action, String path) {
    if (action.command.trim().isEmpty) {
      _add(
        HuiSeverity.error,
        '$path.command',
        'Command is empty; the plugin logs the invalid action and drops it',
        fix: 'Enter a command, for example /warp shop',
      );
    } else if (action.command
        .replaceAll('%player_name%', '')
        .replaceAll('%player%', '')
        .contains('%')) {
      _add(
        HuiSeverity.info,
        '$path.command',
        "%player% and %player_name% become the clicking player's name; all other command tokens stay literal.",
      );
    }
    // The merged plugin has no /holoui root: the command still dispatches,
    // but Bukkit answers with its unknown-command line. Old imports must
    // never hard-fail on this, so it warns and names the /gloss spelling.
    final String? replacement = huiRetiredCommandReplacement(action.command);
    if (replacement != null) {
      _add(
        HuiSeverity.warning,
        '$path.command',
        'This command targets the retired /holoui root; the merged Gloss '
            'plugin does not register it, so clicking prints an '
            'unknown-command message',
        fix: "Use \"{replacement}\"",
        fixArguments: <String, Object?>{'replacement': replacement},
      );
    }

    // Imported Java enum names have already been canonicalized. A genuinely
    // unknown spelling resolves to null and takes the player default.
    final bool consoleForCertain = action.source == 'server';
    final String? playerOnly = huiPlayerOnlyCommandLabel(action.command);

    if (playerOnly != null && consoleForCertain) {
      _add(
        HuiSeverity.warning,
        '$path.source',
        "\"{playerOnly}\" only works for a player, and source \"server\" runs this action from the console, so clicking does nothing but print a player-only notice to the server log",
        fix: 'Set the source to "player"',
        messageArguments: <String, Object?>{'playerOnly': playerOnly},
      );
    } else if (!huiCommandSources.contains(action.source)) {
      _add(
        HuiSeverity.warning,
        '$path.source',
        "Command source \"{source}\" is not recognized; Gloss resolves it to null and uses the player default",
        fix: 'Use "player" or "server"',
        messageArguments: <String, Object?>{'source': action.source},
      );
    }
  }

  void _validateSound(HuiSoundAction action, String path) {
    final String sound = action.sound;
    if (sound.isEmpty) {
      _add(
        HuiSeverity.error,
        '$path.sound',
        'Sound key is empty',
        fix: 'Pick a sound such as ui.button.click',
      );
    } else if (sound != sound.toLowerCase()) {
      _add(
        HuiSeverity.error,
        '$path.sound',
        'Sound key must be lowercase: NamespacedKey rejects uppercase and the '
            'sound resolves to null',
        fix: "Use {toLowerCase}",
        fixArguments: <String, Object?>{'toLowerCase': sound.toLowerCase()},
      );
    } else if (!_registryKeyPattern.hasMatch(sound)) {
      _add(
        HuiSeverity.error,
        '$path.sound',
        'Sound key contains invalid characters',
        fix: 'Use a registry key such as block.note_block.harp',
      );
    } else {
      final Set<String>? known = knownSounds;
      if (known != null && !_inCatalog(sound, known)) {
        _add(
          HuiSeverity.warning,
          '$path.sound',
          "Sound \"{sound}\" is not in the sound catalog; it may still be valid on a newer server",
          fix: 'Double-check the spelling against the sound picker',
          messageArguments: <String, Object?>{'sound': sound},
        );
      }
    }

    // An absent or unknown category is null to Gson and the plugin plays the
    // sound on master, so a bad spelling costs the category, not the click.
    if (action.source.trim().isNotEmpty &&
        !huiSoundSources.contains(action.source)) {
      _add(
        HuiSeverity.warning,
        '$path.source',
        "Sound source \"{source}\" is not one of {join}, so the sound falls back to master",
        fix: 'Pick a sound category, for example master',
        messageArguments: <String, Object?>{
          'source': action.source,
          'join': huiSoundSources.join(", "),
        },
      );
    }

    if (!action.volume.isFinite) {
      _add(
        HuiSeverity.error,
        '$path.volume',
        'Volume must be a finite number',
        fix: 'Use a finite volume such as 1',
      );
    } else if (action.volume == 0) {
      _add(
        HuiSeverity.warning,
        '$path.volume',
        'Volume 0 is inaudible; an omitted volume would default to 1',
        fix: 'Set the volume to 1',
      );
    }
    if (!action.pitch.isFinite) {
      _add(
        HuiSeverity.error,
        '$path.pitch',
        'Pitch must be a finite number',
        fix: 'Use a finite pitch such as 1',
      );
    } else if (action.pitch == 0) {
      _add(
        HuiSeverity.warning,
        '$path.pitch',
        'Pitch 0 is clamped up to 0.5 by the client; an omitted pitch would '
            'default to 1',
        fix: 'Set the pitch to 1',
      );
    } else if (action.pitch < 0.5 || action.pitch > 2.0) {
      _add(
        HuiSeverity.info,
        '$path.pitch',
        'Pitch is outside the 0.5-2.0 range Minecraft accepts and will be '
            'clamped by the client',
        fix: 'Use a pitch between 0.5 and 2.0',
      );
    }
  }

  bool _inCatalog(String key, Set<String> catalog) {
    if (catalog.contains(key)) return true;
    if (key.startsWith('minecraft:')) {
      return catalog.contains(key.substring('minecraft:'.length));
    }
    return catalog.contains('minecraft:$key');
  }
}
