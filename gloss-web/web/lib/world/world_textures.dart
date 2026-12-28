import 'dart:async';
import 'dart:typed_data';

import 'package:block_stage/block_stage.dart';
import 'package:block_stage/web.dart';
import 'package:gloss_editor/host/app_files.dart';
import 'package:gloss_editor/mc/assets/mc_pack_manifest.dart';
import 'package:gloss_editor/mc/mesh/item_mesh.dart';
import 'package:gloss_editor/stage/world_models.dart';
import 'package:gloss_editor/stage/world_pack.dart';
import 'package:gloss_editor/state/notifier.dart';

/// The world pack with its pictures decoded. All stages of a page share one.
final class BrowserWorldPack extends ChangeNotifier implements WorldPack {
  BrowserWorldPack(this._files);

  final AppFiles _files;

  /// For what a painter with [textures] meets that the pack does not have.
  LoosePictures loose(StageTextures textures) =>
      LoosePictures(_files, textures);

  Future<void>? _loading;
  WorldTextures? _textures;
  int _done = 0;
  int _wanted = 0;

  /// Null until [state] is ready.
  WorldTextures? get textures => _textures;

  @override
  WorldPackIndex? get index => _models.index;

  @override
  WorldModels get models => _models;
  WorldModels _models = WorldModels.none;

  @override
  WorldPackState state = WorldPackState.idle;

  @override
  double get progress => switch (state) {
    WorldPackState.ready => 1,
    _ => _wanted == 0 ? 0 : _done / _wanted,
  };

  @override
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    _done = 0;
    _wanted = 0;
    _enter(WorldPackState.loading);
    try {
      final WorldPackIndex index = await WorldPackIndex.read(_files);
      final Map<String, String> addresses = index.textures;
      _wanted = addresses.length + _effects.length;
      final WorldTextures textures = WorldTextures._();
      Future<_Pixels> read(String path) async {
        final _Pixels pixels = await loadPixels(await _files.picture(path));
        _done++;
        notifyListeners();
        return pixels;
      }

      await Future.wait(<Future<void>>[
        for (final MapEntry<String, String> texture in addresses.entries)
          () async {
            final (int width, int height, Uint8List rgba) = await read(
              texture.value,
            );
            textures._own[texture.key] = switch (texture.key) {
              WorldPackIndex.blocks ||
              WorldPackIndex.items => TileImage(width, height, rgba),
              _ => TileImage.skin(width, height, rgba),
            };
          }(),
        for (final String name in _effects)
          () async {
            textures._effects['$name.png'] = await read(
              '${WorldPackIndex.effects}/$name.png',
            );
          }(),
      ]);
      _textures = textures;
      _models = WorldModels(index, textures._pixelsOf);
      _enter(WorldPackState.ready);
    } on Object {
      _loading = null;
      _enter(WorldPackState.failed);
    }
  }

  void _enter(WorldPackState next) {
    state = next;
    notifyListeners();
  }

  /// What [putEffects] asks for.
  static const List<String> _effects = <String>[
    'font',
    'particles',
    'sky',
    'clouds',
    'shadow',
    'beam',
    'glint',
    'glint_armor',
    'water',
    'lava',
    'fire',
  ];
}

typedef _Pixels = (int width, int height, Uint8List rgba);

/// Decoded once, and given to every canvas that draws a world.
final class WorldTextures {
  WorldTextures._();

  final Map<String, TileImage> _own = <String, TileImage>{};
  final Map<String, _Pixels> _effects = <String, _Pixels>{};

  Future<void> giveTo(StageTextures textures) async {
    _own.forEach(textures.put);
    await putEffects(textures, (String file) async => _effects[file]!);
  }

  McPixelSource _pixelsOf(McAtlas atlas, McAtlasEntry entry) =>
      _Tile(_own[WorldPackIndex.items]!, entry);
}

/// The pictures of a stage that do not come with the pack at its start: the
/// ones of the catalog for things without a model, and the sheets of
/// containers. A part names them by their address.
final class LoosePictures {
  LoosePictures(this._files, this._textures);

  final AppFiles _files;
  final StageTextures _textures;
  final Set<String> _asked = <String>{};

  void load(Iterable<StageThing> things) {
    for (final StageThing thing in things) {
      if (thing is! Figure) continue;
      for (final FigurePart part in thing.parts) {
        if (_textures.has(part.texture) || !_asked.add(part.texture)) continue;
        unawaited(_load(part.texture));
      }
    }
  }

  Future<void> _load(String address) async {
    try {
      final (int width, int height, Uint8List rgba) = await loadPixels(
        address.startsWith(RegExp('data:|blob:'))
            ? address
            : await _files.picture(address),
      );
      _textures.put(
        address,
        address.startsWith(worldPackFolder)
            ? TileImage.skin(width, height, rgba)
            : TileImage(width, height, rgba),
      );
    } on Object {
      // The thing stays away, as it does without its model.
    }
  }
}

/// The first frame of a texture on the sheet of the items.
final class _Tile implements McPixelSource {
  const _Tile(this._sheet, this._entry);

  final TileImage _sheet;
  final McAtlasEntry _entry;

  @override
  int get width => _entry.width;
  @override
  int get height => _entry.height ~/ _entry.frames;

  @override
  int alphaAt(int x, int y) => x < 0 || y < 0 || x >= width || y >= height
      ? 0
      : _sheet.rgba[((_entry.y + y) * _sheet.width + _entry.x + x) * 4 + 3];
}
