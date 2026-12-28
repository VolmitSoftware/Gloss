/// Copies the sheets that a stage loads when it first shows them: chests,
/// shulker boxes, pots and minecarts, whose bodies stand in
/// `lib/mc/rigs/mc_container_rigs.dart`, and the skins of the client.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:gloss_editor/mc/rigs/mc_container_rigs.dart';
import 'package:gloss_editor/mc/rigs/mc_player_rig.dart';

import 'jar_assets.dart';

final class SheetAssets {
  const SheetAssets(this.jar);

  final JarAssets jar;

  static const String _textures = 'assets/minecraft/textures/';

  void write(Directory output) {
    for (final String path in <String>[
      ...mcContainerSheets.map(mcContainerSheet),
      for (final String path in jar.paths('$_textures$mcSkins', '.png'))
        path.substring(_textures.length),
    ]) {
      final Uint8List? bytes = jar.bytes('$_textures$path');
      if (bytes == null) throw StateError('no $path in the jar');
      File('${output.path}/$path')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(bytes);
    }
  }
}
