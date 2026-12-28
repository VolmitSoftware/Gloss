import 'dart:convert';
import 'dart:typed_data';

/// The files that ship with the app, by their path below the page.
abstract class AppFiles {
  const AppFiles();

  Future<Uint8List> read(String path);

  /// An address for a picture whose pixels are read, such as a texture. A page
  /// on disk may show its own pictures but not read them.
  Future<String> picture(String path);

  Future<String> text(String path) async => utf8.decode(await read(path));

  Future<Object?> json(String path) async => jsonDecode(await text(path));
}
