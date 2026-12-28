import 'dart:io';

import 'package:gloss_editor/mc/assets/mc_pack_manifest.dart';
import 'package:gloss_editor/mc/mesh/item_mesh.dart';
import 'package:gloss_editor/stage/world_models.dart';
import 'package:gloss_editor/stage/world_pack.dart';
import 'package:image/image.dart' as img;

import 'memory_host.dart';

/// The things of the pack that ships with the editor.
Future<WorldModels> packModels() => _models ??= _read();
Future<WorldModels>? _models;

Future<WorldModels> _read() async {
  const DiskFiles files = DiskFiles();
  final Map<String, img.Image> pictures = <String, img.Image>{};
  return WorldModels(await WorldPackIndex.read(files), (
    McAtlas atlas,
    McAtlasEntry entry,
  ) {
    final img.Image picture = pictures[atlas.image] ??= img.decodePng(
      File('${files.web}/$worldPackFolder/${atlas.image}').readAsBytesSync(),
    )!;
    return McListPixels(entry.width, entry.height, <int>[
      for (int y = 0; y < entry.height; y++)
        for (int x = 0; x < entry.width; x++)
          picture.getPixel(entry.x + x, entry.y + y).a.toInt(),
    ]);
  });
}
