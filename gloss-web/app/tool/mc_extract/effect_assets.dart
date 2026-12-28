/// Writes `effects/` of a pack: what `block_stage` needs beside the block, item
/// and entity textures. Everything is copied from the jar; sheets lie on a grid
/// of 16 pixels so that smaller versions of a tile stay inside it.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'jar_assets.dart';

const String _textures = 'assets/minecraft/textures';
const int _cell = 16;

final class EffectAssets {
  const EffectAssets(this.jar);

  final JarAssets jar;

  static const List<String> _moon = <String>[
    'full_moon',
    'waning_gibbous',
    'third_quarter',
    'waning_crescent',
    'new_moon',
    'waxing_crescent',
    'first_quarter',
    'waxing_gibbous',
  ];

  static const Map<String, String> _copies = <String, String>{
    'clouds': 'environment/clouds',
    'glint': 'misc/enchanted_glint_item',
    'glint_armor': 'misc/enchanted_glint_armor',
    'beam': 'entity/beacon/beacon_beam',
    'shadow': 'misc/shadow',
    'water': 'block/water_still',
    'lava': 'block/lava_still',
  };

  void write(Directory pack) {
    final Directory output = Directory('${pack.path}/effects')
      ..createSync(recursive: true);
    for (final MapEntry<String, String> copy in _copies.entries) {
      _png(output, copy.key, _read('$_textures/${copy.value}.png'));
    }
    _writeFire(output);
    _writeSky(output);
    _writeParticles(output);
    _writeFont(output);
  }

  /// Both flames side by side, with their frames in the order they play.
  void _writeFire(Directory output) {
    final List<img.Image> flames = <img.Image>[
      _read('$_textures/block/fire_0.png'),
      _read('$_textures/block/fire_1.png'),
    ];
    final int side = flames.first.width;
    final int count = flames.first.height ~/ side;
    final img.Image sheet = _sheet(side * 2, side * count);
    for (int i = 0; i < 2; i++) {
      final Map<String, Object?> json = jsonDecode(
        jar.text('$_textures/block/fire_$i.png.mcmeta')!,
      ) as Map<String, Object?>;
      final List<int> order =
          ((json['animation']! as Map<String, Object?>)['frames']
                      as List<Object?>? ??
                  List<int>.generate(count, (int frame) => frame))
              .cast<int>();
      for (int frame = 0; frame < count; frame++) {
        img.compositeImage(
          sheet,
          img.copyCrop(
            flames[i],
            x: 0,
            y: order[frame] * side,
            width: side,
            height: side,
          ),
          dstX: i * side,
          dstY: frame * side,
          blend: img.BlendMode.direct,
        );
      }
    }
    _png(output, 'fire', sheet);
  }

  /// The eight moons in a row and the sun behind them.
  void _writeSky(Directory output) {
    final List<img.Image> discs = <img.Image>[
      for (final String phase in _moon)
        _read('$_textures/environment/celestial/moon/$phase.png'),
      _read('$_textures/environment/celestial/sun.png'),
    ];
    final int side = discs.map((img.Image disc) => disc.width).reduce(math.max);
    final img.Image sheet = _sheet(side * discs.length, side);
    for (int i = 0; i < discs.length; i++) {
      img.compositeImage(
        sheet,
        discs[i],
        dstX: i * side,
        dstY: 0,
        blend: img.BlendMode.direct,
      );
    }
    _png(output, 'sky', sheet);
  }

  void _writeParticles(Directory output) {
    const String folder = 'assets/minecraft/particles/';
    final Map<String, Object?> types = <String, Object?>{};
    final Set<String> names = <String>{};
    for (final String path in jar.paths(folder, '.json')) {
      final Map<String, Object?> json =
          jsonDecode(jar.text(path)!) as Map<String, Object?>;
      final List<String> sprites = <String>[
        for (final Object? id
            in json['textures'] as List<Object?>? ?? const <Object?>[])
          '$id'.replaceFirst('minecraft:', ''),
      ];
      types[path.substring(folder.length, path.length - 5)] = sprites;
      names.addAll(sprites);
    }
    final Map<String, img.Image> images = <String, img.Image>{
      for (final String name in names.toList()..sort())
        name: _firstFrame(_read('$_textures/particle/$name.png')),
    };
    final List<String> tallFirst = images.keys.toList()
      ..sort((String a, String b) {
        final int taller = images[b]!.height.compareTo(images[a]!.height);
        return taller != 0 ? taller : a.compareTo(b);
      });
    const int width = 512;
    final Map<String, Object?> places = <String, Object?>{};
    int x = 0, y = 0, row = 0;
    for (final String name in tallFirst) {
      final img.Image image = images[name]!;
      final int w = _grown(image.width), h = _grown(image.height);
      if (x + w > width) {
        x = 0;
        y += row;
        row = 0;
      }
      places[name] = <int>[x, y, image.width, image.height];
      x += w;
      row = math.max(row, h);
    }
    final img.Image sheet = _sheet(width, y + row);
    for (final MapEntry<String, Object?> place in places.entries) {
      final List<int> at = place.value! as List<int>;
      img.compositeImage(
        sheet,
        images[place.key]!,
        dstX: at[0],
        dstY: at[1],
        blend: img.BlendMode.direct,
      );
    }
    _png(output, 'particles', sheet);
    File('${output.path}/particles.json').writeAsStringSync(
      jsonEncode(<String, Object?>{
        'width': sheet.width,
        'height': sheet.height,
        'sprites': places,
        'types': types,
      }),
    );
  }

  /// Every glyph of the default font in a cell of its own, with the width the
  /// client measures: up to the last column that holds a pixel.
  void _writeFont(Directory output) {
    final Map<String, Object?> source = jsonDecode(
      jar.text('assets/minecraft/font/include/default.json')!,
    ) as Map<String, Object?>;
    const int across = 64;
    final List<img.Image> glyphs = <img.Image>[];
    final List<Object?> groups = <Object?>[];
    final Set<int> seen = <int>{0, 32};
    for (final Object? entry in source['providers']! as List<Object?>) {
      final Map<String, Object?> provider = entry! as Map<String, Object?>;
      if (provider['type'] != 'bitmap') continue;
      final String file = '${provider['file']}'.replaceFirst('minecraft:', '');
      final img.Image image = _read('$_textures/$file');
      final List<String> rows = (provider['chars']! as List<Object?>)
          .cast<String>();
      final int h = image.height ~/ rows.length;
      final StringBuffer chars = StringBuffer();
      final List<int> widths = <int>[];
      for (int row = 0; row < rows.length; row++) {
        final List<int> runes = rows[row].runes.toList();
        final int w = image.width ~/ runes.length;
        for (int column = 0; column < runes.length; column++) {
          if (!seen.add(runes[column])) continue;
          final img.Image glyph = img.copyCrop(
            image,
            x: column * w,
            y: row * h,
            width: w,
            height: h,
          );
          glyphs.add(glyph);
          chars.writeCharCode(runes[column]);
          widths.add(_inkWidth(glyph));
        }
      }
      groups.add(<String, Object?>{
        'ascent': provider['ascent'],
        'height': provider['height'] ?? 8,
        'cell': <int>[image.width ~/ rows.first.runes.length, h],
        'chars': chars.toString(),
        'widths': widths,
      });
    }
    // The first cell is plain white, for plates and lines.
    final int rows = (glyphs.length + 1 + across - 1) ~/ across;
    final img.Image sheet = _sheet(across * _cell, rows * _cell);
    img.fillRect(
      sheet,
      x1: 0,
      y1: 0,
      x2: _cell - 1,
      y2: _cell - 1,
      color: img.ColorRgba8(255, 255, 255, 255),
    );
    for (int i = 0; i < glyphs.length; i++) {
      img.compositeImage(
        sheet,
        glyphs[i],
        dstX: (i + 1) % across * _cell,
        dstY: (i + 1) ~/ across * _cell,
        blend: img.BlendMode.direct,
      );
    }
    _png(output, 'font', sheet);
    File('${output.path}/font.json').writeAsStringSync(
      jsonEncode(<String, Object?>{
        'width': sheet.width,
        'height': sheet.height,
        'spaces': <String, int>{' ': 4, '\u200c': 0},
        'groups': groups,
      }),
    );
  }

  static int _inkWidth(img.Image glyph) {
    for (int x = glyph.width - 1; x >= 0; x--) {
      for (int y = 0; y < glyph.height; y++) {
        if (glyph.getPixel(x, y).a != 0) return x + 1;
      }
    }
    return 0;
  }

  static int _grown(int size) => (size + _cell - 1) ~/ _cell * _cell;

  static img.Image _firstFrame(img.Image image) => image.height <= image.width
      ? image
      : img.copyCrop(
          image,
          x: 0,
          y: 0,
          width: image.width,
          height: image.width,
        );

  static img.Image _sheet(int width, int height) =>
      img.Image(width: width, height: height, numChannels: 4);

  img.Image _read(String path) {
    final Uint8List? bytes = jar.bytes(path);
    final img.Image? image = bytes == null ? null : img.decodePng(bytes);
    if (image == null) throw StateError('The jar has no picture $path');
    // Copied by hand: a palette with a transparent entry loses it in convert().
    final img.Image out = _sheet(image.width, image.height);
    for (final img.Pixel pixel in image) {
      out.setPixelRgba(pixel.x, pixel.y, pixel.r, pixel.g, pixel.b, pixel.a);
    }
    return out;
  }

  static void _png(Directory output, String name, img.Image image) =>
      File('${output.path}/$name.png')
          .writeAsBytesSync(img.encodePng(image, level: 9));
}
