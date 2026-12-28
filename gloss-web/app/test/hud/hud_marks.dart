import 'dart:io';

import 'package:gloss_editor/stage/hud/hud_font.dart';

const String _pack = '../web/web/assets/mc/26.4';
const String screenPack = '$_pack/screen';

/// The font of the shipped pack.
HudFont clientFont({bool symbols = true}) {
  final HudFont font = HudFont.read(
    File('$_pack/effects/font.json').readAsBytesSync(),
    File('$_pack/effects/font.png').readAsBytesSync(),
  );
  if (symbols) {
    font.addSymbols(
      File('$screenPack/symbols.json').readAsBytesSync(),
      File('$screenPack/symbols.png').readAsBytesSync(),
    );
  }
  return font;
}
