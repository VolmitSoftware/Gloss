/// Extracts the textures and model JSON the 3D stages draw from a client jar.
///
/// Usage:
///   dart run tool/extract_minecraft_world_assets.dart \
///     --jar="/path/to/minecraft-26.4-client.jar" --version=26.4 \
///     --player=Magic_Psycho [--output=../web/web/assets/mc]
///
/// Offline except for the player skin (Mojang profile API). Re-run whenever
/// the jar version changes; the output folder is versioned so an old pack is
/// never overwritten in place. `tool/world_still.cjs` of gloss-web then draws
/// the picture of the meadow.
library;

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'mc_extract/effect_assets.dart';
import 'mc_extract/jar_assets.dart';
import 'mc_extract/pack_writer.dart';
import 'mc_extract/sheet_assets.dart';
import 'mc_extract/skin_resolver.dart';

/// Rig id to `textures/` path. Only rigged mobs ship; everything else is a
/// catalog sprite (spec 3.3).
const Map<String, String> entityTextures = <String, String>{
  'zombie': 'entity/zombie/zombie.png',
  'skeleton': 'entity/skeleton/skeleton.png',
  'creeper': 'entity/creeper/creeper.png',
  'pig': 'entity/pig/pig_temperate.png',
  'cow': 'entity/cow/cow_temperate.png',
  'sheep': 'entity/sheep/sheep.png',
  'sheep_wool': 'entity/sheep/sheep_wool.png',
};

Future<void> main(List<String> arguments) async {
  final Map<String, String> options = _options(arguments);
  final File jarFile = File(_required(options, 'jar'));
  final String version = _required(options, 'version');
  final String player = _required(options, 'player');
  final Directory output = Directory(
    '${options['output'] ?? '../web/web/assets/mc'}/$version',
  );
  if (!jarFile.existsSync()) {
    stderr.writeln('No jar at ${jarFile.path}');
    exitCode = 66;
    return;
  }
  final String sha = sha256.convert(jarFile.readAsBytesSync()).toString();
  final JarAssets jar = JarAssets.fromFile(jarFile);
  final http.Client client = http.Client();
  try {
    final ResolvedSkin skin = await resolveSkin(player, client);
    await PackWriter(
      jar: jar,
      version: version,
      jarSha256: sha,
      skin: skin,
      generatedAt: DateTime.now().toUtc().toIso8601String(),
      entityTextures: entityTextures,
    ).write(output);
    EffectAssets(jar).write(output);
    SheetAssets(jar).write(output);
  } finally {
    client.close();
  }
  stdout.writeln('Wrote ${output.path}');
}

Map<String, String> _options(List<String> arguments) {
  final Map<String, String> options = <String, String>{};
  for (final String argument in arguments) {
    if (!argument.startsWith('--') || !argument.contains('=')) {
      throw ArgumentError('Expected --name=value, got $argument');
    }
    final int separator = argument.indexOf('=');
    options[argument.substring(2, separator)] = argument.substring(
      separator + 1,
    );
  }
  return options;
}

String _required(Map<String, String> options, String key) {
  final String? value = options[key];
  if (value == null || value.isEmpty) {
    throw ArgumentError('Missing --$key=value');
  }
  return value;
}
