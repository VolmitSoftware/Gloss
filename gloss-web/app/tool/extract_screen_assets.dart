/// Takes what the player's screen is drawn with from a client jar: one sheet
/// of sprites with its list, and the symbols the bitmap fonts of the jar lack.
///
/// Usage:
///   dart run tool/extract_screen_assets.dart \
///     --jar="/path/to/minecraft-26.4-client.jar" --version=26.4 \
///     --unifont="/path/to/unifont.zip" [--output=../web/web/assets/mc]
///
/// `unifont.zip` is `minecraft/font/unifont.zip` of the asset index of a
/// launcher. Nothing is read from the network.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'mc_extract/jar_assets.dart';

/// Sprites that keep their path below `gui/sprites/` as their name.
final List<String> _sprites = <String>[
  for (final String color in _bossBarColors) ...<String>[
    'boss_bar/${color}_background',
    'boss_bar/${color}_progress',
  ],
  for (final int notches in <int>[6, 10, 12, 20]) ...<String>[
    'boss_bar/notched_${notches}_background',
    'boss_bar/notched_${notches}_progress',
  ],
  'hud/hotbar',
  'hud/hotbar_selection',
  'hud/hotbar_offhand_left',
  'hud/crosshair',
  'hud/heart/container',
  'hud/heart/full',
  'hud/heart/half',
  'hud/food_empty',
  'hud/food_full',
  'hud/food_half',
  'hud/armor_empty',
  'hud/armor_full',
  'hud/armor_half',
  'hud/experience_bar_background',
  'hud/experience_bar_progress',
  'hud/locator_bar_background',
  'hud/locator_bar_arrow_up',
  'hud/locator_bar_arrow_down',
  'hud/locator_bar_dot/default_0',
  'hud/locator_bar_dot/default_1',
  'hud/locator_bar_dot/default_2',
  'hud/locator_bar_dot/default_3',
  'hud/locator_bar_dot/bowtie',
  for (int bars = 1; bars <= 5; bars++) ...<String>[
    'icon/ping_$bars',
    'server_list/ping_$bars',
    'server_list/pinging_$bars',
  ],
  'icon/ping_unknown',
  'server_list/unreachable',
  'server_list/incompatible',
  'server_list/join',
  'server_list/join_highlighted',
  'server_list/move_down',
  'server_list/move_down_highlighted',
  'container/slot_highlight_back',
  'container/slot_highlight_front',
  'container/anvil/error',
  'container/anvil/text_field',
  'tooltip/background',
  'tooltip/frame',
  'widget/button',
  'widget/button_highlighted',
  'widget/button_disabled',
  'widget/text_field',
  'widget/text_field_highlighted',
  'widget/checkbox',
  'widget/checkbox_selected',
  'widget/checkbox_highlighted',
  'widget/checkbox_selected_highlighted',
  'widget/slider',
  'widget/slider_handle',
  'widget/slider_handle_highlighted',
  'widget/scroller',
  'widget/scroller_background',
  'widget/page_backward',
  'widget/page_forward',
  'dialog/warning_button',
  'dialog/warning_button_highlighted',
  'friends/friends',
  'pause_menu/other_players',
  'pause_menu/bug',
  'pause_menu/feedback',
];

const List<String> _bossBarColors = <String>[
  'pink',
  'blue',
  'red',
  'green',
  'yellow',
  'purple',
  'white',
];

typedef _Part = ({String name, String path, int x, int y, int w, int h});

/// The used part of the large textures.
const List<_Part> _parts = <_Part>[
  (
    name: 'container/generic_54',
    path: 'gui/container/generic_54',
    x: 0,
    y: 0,
    w: 176,
    h: 222,
  ),
  (
    name: 'container/hopper',
    path: 'gui/container/hopper',
    x: 0,
    y: 0,
    w: 176,
    h: 133,
  ),
  (
    name: 'container/dispenser',
    path: 'gui/container/dispenser',
    x: 0,
    y: 0,
    w: 176,
    h: 166,
  ),
  (
    name: 'container/anvil',
    path: 'gui/container/anvil',
    x: 0,
    y: 0,
    w: 176,
    h: 166,
  ),
  (name: 'book', path: 'gui/book', x: 0, y: 0, w: 192, h: 192),
  (name: 'sign/oak', path: 'gui/signs/oak', x: 0, y: 0, w: 24, h: 26),
  (
    name: 'menu_background',
    path: 'gui/menu_background',
    x: 0,
    y: 0,
    w: 16,
    h: 16,
  ),
  (
    name: 'header_separator',
    path: 'gui/header_separator',
    x: 0,
    y: 0,
    w: 32,
    h: 2,
  ),
  (
    name: 'footer_separator',
    path: 'gui/footer_separator',
    x: 0,
    y: 0,
    w: 32,
    h: 2,
  ),
  (
    name: 'unknown_server',
    path: 'misc/unknown_server',
    x: 0,
    y: 0,
    w: 64,
    h: 64,
  ),
];

/// The order of `DefaultPlayerSkin.DEFAULT_SKINS`, which the client indexes.
const List<String> _skins = <String>[
  'alex',
  'ari',
  'efe',
  'kai',
  'makena',
  'noor',
  'steve',
  'sunny',
  'zuri',
];

/// Punctuation, letter-like signs, arrows, shapes, small capitals and emoji.
const List<(int, int)> _symbols = <(int, int)>[
  (0x0250, 0x02AF),
  (0x1D00, 0x1DBF),
  (0x2000, 0x27BF),
  (0x2900, 0x297F),
  (0x2B00, 0x2BFF),
  (0x3000, 0x30FF),
  (0xA720, 0xA7FF),
  (0xFF01, 0xFF5E),
  (0x1F300, 0x1F64F),
  (0x1F680, 0x1F6FF),
  (0x1F900, 0x1F9FF),
];

const int _sheetWidth = 512;
const String _textures = 'assets/minecraft/textures';

final class _Tile {
  _Tile(this.name, this.image, {this.border, this.stretches = false});

  final String name;
  final img.Image image;

  /// Left, top, right and bottom of a sprite that grows in its middle.
  final List<int>? border;
  final bool stretches;
  int x = 0, y = 0;
}

void main(List<String> arguments) {
  final Map<String, String> options = <String, String>{
    for (final String argument in arguments)
      if (RegExp(r'^--(\w+)=(.+)$').firstMatch(argument)
          case final RegExpMatch found)
        found.group(1)!: found.group(2)!,
  };
  final String? jarPath = options['jar'];
  final String? unifont = options['unifont'];
  final String? version = options['version'];
  if (jarPath == null || unifont == null || version == null) {
    stderr.writeln('Needs --jar, --unifont and --version');
    exitCode = 64;
    return;
  }
  final Directory output = Directory(
    '${options['output'] ?? '../web/web/assets/mc'}/$version/screen',
  )..createSync(recursive: true);
  _writeSprites(JarAssets.fromFile(File(jarPath)), output);
  _writeSymbols(JarAssets.fromFile(File(unifont)), output);
  for (final FileSystemEntity file in output.listSync()) {
    stdout.writeln('${file.path} ${(file as File).lengthSync()} bytes');
  }
}

void _writeSprites(JarAssets jar, Directory output) {
  final List<_Tile> tiles = <_Tile>[
    for (final String name in _sprites) _sprite(jar, name),
    for (final _Part part in _parts)
      _Tile(
        part.name,
        img.copyCrop(
          _read(jar, part.path),
          x: part.x,
          y: part.y,
          width: part.w,
          height: part.h,
        ),
      ),
    for (final String model in <String>['slim', 'wide'])
      for (final String skin in _skins) ...<_Tile>[
        _face(jar, 'face/$model/$skin', model, skin, 8),
        _face(jar, 'hat/$model/$skin', model, skin, 40),
      ],
  ];
  final List<_Tile> byHeight = <_Tile>[...tiles]
    ..sort((_Tile a, _Tile b) {
      final int height = b.image.height.compareTo(a.image.height);
      return height != 0 ? height : a.name.compareTo(b.name);
    });
  int x = 0, y = 0, shelf = 0;
  for (final _Tile tile in byHeight) {
    if (x + tile.image.width > _sheetWidth) {
      x = 0;
      y += shelf + 1;
      shelf = 0;
    }
    tile
      ..x = x
      ..y = y;
    x += tile.image.width + 1;
    shelf = math.max(shelf, tile.image.height);
  }
  final img.Image sheet = img.Image(
    width: _sheetWidth,
    height: y + shelf,
    numChannels: 4,
  );
  for (final _Tile tile in tiles) {
    img.compositeImage(
      sheet,
      tile.image,
      dstX: tile.x,
      dstY: tile.y,
      blend: img.BlendMode.direct,
    );
  }
  File('${output.path}/sprites.png')
      .writeAsBytesSync(img.encodePng(sheet, level: 9));
  File('${output.path}/sprites.json').writeAsStringSync(
    jsonEncode(<String, List<int>>{
      for (final _Tile tile in tiles)
        tile.name: <int>[
          tile.x,
          tile.y,
          tile.image.width,
          tile.image.height,
          ...?tile.border,
          if (tile.stretches) 1,
        ],
    }),
  );
}

img.Image _read(JarAssets jar, String path) {
  final Uint8List? bytes = jar.bytes('$_textures/$path.png');
  if (bytes == null) throw StateError('The jar has no $path');
  return img
      .decodePng(bytes)!
      .convert(format: img.Format.uint8, numChannels: 4);
}

_Tile _sprite(JarAssets jar, String name) {
  final img.Image image = _read(jar, 'gui/sprites/$name');
  final String? meta = jar.text('$_textures/gui/sprites/$name.png.mcmeta');
  if (meta == null) return _Tile(name, image);
  final Map<String, Object?> json = jsonDecode(meta) as Map<String, Object?>;
  final Map<String, Object?>? scaling =
      (json['gui'] as Map<String, Object?>?)?['scaling']
          as Map<String, Object?>?;
  if (scaling == null) return _Tile(name, image);
  return _Tile(
    name,
    image,
    border: switch (scaling['border']) {
      final int all => <int>[all, all, all, all],
      final Map<String, Object?> sides => <int>[
        for (final String side in <String>['left', 'top', 'right', 'bottom'])
          sides[side]! as int,
      ],
      _ => throw FormatException('The border of $name'),
    },
    stretches: scaling['stretch_inner'] == true,
  );
}

_Tile _face(JarAssets jar, String name, String model, String skin, int x) =>
    _Tile(
      name,
      img.copyCrop(
        _read(jar, 'entity/player/$model/$skin'),
        x: x,
        y: 8,
        width: 8,
        height: 8,
      ),
    );

/// White on black, 64 cells of 16 pixels in a row, in the order of the list.
void _writeSymbols(JarAssets unifont, Directory output) {
  final Map<int, String> found = <int, String>{};
  for (final String path in unifont.paths('', '.hex')) {
    for (final String line in const LineSplitter().convert(
      unifont.text(path)!,
    )) {
      final int colon = line.indexOf(':');
      final int code = int.parse(line.substring(0, colon), radix: 16);
      if (_symbols.any(
        ((int, int) range) => code >= range.$1 && code <= range.$2,
      )) {
        found[code] = line.substring(colon + 1);
      }
    }
  }
  final List<int> codes = found.keys.toList()..sort();
  final img.Image sheet = img.Image(
    width: 1024,
    height: (codes.length / 64).ceil() * 16,
    numChannels: 1,
    format: img.Format.uint1,
  );
  for (int i = 0; i < codes.length; i++) {
    final String hex = found[codes[i]]!;
    final int digits = hex.length ~/ 16;
    for (int row = 0; row < 16; row++) {
      final int bits = int.parse(
        hex.substring(row * digits, (row + 1) * digits),
        radix: 16,
      );
      for (int column = 0; column < digits * 4; column++) {
        if ((bits >> (digits * 4 - 1 - column)) & 1 == 1) {
          sheet.setPixelR(i % 64 * 16 + column, i ~/ 64 * 16 + row, 1);
        }
      }
    }
  }
  File('${output.path}/symbols.png')
      .writeAsBytesSync(img.encodePng(sheet, level: 9));
  final List<List<int>> runs = <List<int>>[];
  for (final int code in codes) {
    if (runs.isNotEmpty && runs.last[0] + runs.last[1] == code) {
      runs.last[1]++;
    } else {
      runs.add(<int>[code, 1]);
    }
  }
  File('${output.path}/symbols.json').writeAsStringSync(jsonEncode(runs));
}
