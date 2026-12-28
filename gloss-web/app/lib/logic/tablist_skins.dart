import 'dart:convert';

import 'package:crypto/crypto.dart';

/// The skins that a client gives to players without one, in its order
/// (`DefaultPlayerSkin`).
const List<String> _names = <String>[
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

/// The skin that the client picks for [id], such as `slim/alex`. [id] is the
/// text that `UUID.nameUUIDFromBytes` gets.
String defaultSkinOf(String id) {
  final List<int> bytes = md5.convert(utf8.encode(id)).bytes.toList();
  bytes[6] = bytes[6] & 0x0F | 0x30;
  bytes[8] = bytes[8] & 0x3F | 0x80;
  int hash = 0;
  for (int at = 0; at < 16; at += 4) {
    hash ^=
        bytes[at] << 24 |
        bytes[at + 1] << 16 |
        bytes[at + 2] << 8 |
        bytes[at + 3];
  }
  hash = hash.toUnsigned(32);
  final int signed = hash < 0x80000000 ? hash : hash - 0x100000000;
  final int at = signed % (_names.length * 2);
  return '${at < _names.length ? 'slim' : 'wide'}/${_names[at % _names.length]}';
}

/// The skin of a player that nothing but his name is known of.
String playerSkinOf(String name) => defaultSkinOf('OfflinePlayer:$name');

/// The skin of a cell of a fixed layout.
String cellSkinOf(int index) => defaultSkinOf('gloss:tab:$index');
