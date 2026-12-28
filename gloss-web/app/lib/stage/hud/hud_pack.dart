import 'dart:async';

import 'package:image/image.dart' as img;

import '../../host/editor_host.dart';
import '../../state/notifier.dart';
import '../stage_pictures.dart';
import '../world_pack.dart';
import 'hud_font.dart';

/// A sprite of the client on the sheet of the pack.
final class HudSprite {
  const HudSprite(
    this.x,
    this.y,
    this.width,
    this.height, {
    this.border,
    this.stretches = false,
  });

  factory HudSprite.fromJson(List<Object?> json) {
    final List<int> numbers = json.cast<int>();
    return HudSprite(
      numbers[0],
      numbers[1],
      numbers[2],
      numbers[3],
      border: numbers.length < 8
          ? null
          : (
              left: numbers[4],
              top: numbers[5],
              right: numbers[6],
              bottom: numbers[7],
            ),
      stretches: numbers.length > 8,
    );
  }

  final int x, y, width, height;

  /// A sprite with a border grows between it.
  final ({int left, int top, int right, int bottom})? border;

  /// Whether what is inside of the border is stretched instead of repeated.
  final bool stretches;
}

/// The font and the sprites of the player's screen, read once per page
/// (`tool/extract_screen_assets.dart`).
final class HudPack extends ChangeNotifier {
  HudPack._(this._files, this.pictures) {
    pictures.ready.addListener(notifyListeners);
    _letters = _load();
  }

  factory HudPack.of(EditorHost host) =>
      _packs[host] ??= HudPack._(host.files, host.pictures);

  static final Expando<HudPack> _packs = Expando<HudPack>();

  static final String _folder = '$worldPackFolder/screen';
  static final String _font = '$worldPackFolder/effects/font';

  final AppFiles _files;
  final StagePictures pictures;

  /// Null until it is read.
  HudFont? get font => _read;
  HudFont? _read;
  Map<String, HudSprite> _sprites = const <String, HudSprite>{};
  late final Future<void> _letters;

  /// Reads all of it, also what only some screens ask for.
  Future<void> readAll() async {
    await _letters;
    if (font == null) return;
    await Future.wait(<Future<void>>[_readSymbols(), _readPixels()]);
  }

  HudSprite? sprite(String name) => _sprites[name];

  StagePicture? get sheet => pictures.of('$_folder/sprites.png');

  final Map<String, img.Image> _cut = <String, img.Image>{};
  img.Image? _whole;

  /// The pixels of a sprite that gets another colour. Null until they are
  /// read.
  img.Image? pixelsOf(String name) {
    final HudSprite? sprite = _sprites[name];
    if (sprite == null) return null;
    if (_whole case final img.Image whole) {
      return _cut[name] ??= img.copyCrop(
        whole,
        x: sprite.x,
        y: sprite.y,
        width: sprite.width,
        height: sprite.height,
      );
    }
    unawaited(_readPixels());
    return null;
  }

  Future<void>? _reads;
  Future<void> _readPixels() => _reads ??= () async {
    try {
      _whole = img.decodePng(await _files.read('$_folder/sprites.png'));
    } on Object {
      return;
    }
    notifyListeners();
  }();

  Future<void> _load() async {
    try {
      final HudFont font = HudFont.read(
        await _files.read('$_font.json'),
        await _files.read('$_font.png'),
      )..onMissing = () => unawaited(_readSymbols());
      _sprites = <String, HudSprite>{
        for (final MapEntry<String, Object?> entry in (await _files.json(
          '$_folder/sprites.json',
        ) as Map<String, Object?>).entries)
          entry.key: HudSprite.fromJson(entry.value! as List<Object?>),
      };
      _read = font;
    } on Object {
      // The stage then shows the world without its screen.
      return;
    }
    notifyListeners();
  }

  Future<void>? _symbols;
  Future<void> _readSymbols() => _symbols ??= () async {
    try {
      _read!.addSymbols(
        await _files.read('$_folder/symbols.json'),
        await _files.read('$_folder/symbols.png'),
      );
    } on Object {
      return;
    }
    notifyListeners();
  }();
}
