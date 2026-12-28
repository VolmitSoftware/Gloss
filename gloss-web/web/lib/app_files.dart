import 'dart:js_interop';
import 'dart:typed_data';

import 'package:gloss_editor/host/app_files.dart';
import 'package:web/web.dart' as web;

@JS('appFile')
external JSPromise<JSUint8Array> _file(JSString path);

/// Files next to the page. They come over the network, or through script tags
/// when the page was opened from disk (`web/app_files.js`).
class BrowserFiles extends AppFiles {
  const BrowserFiles();

  static bool get fromDisk => web.window.location.protocol == 'file:';

  static final Map<String, Future<String>> _pictures =
      <String, Future<String>>{};

  @override
  Future<Uint8List> read(String path) async =>
      (await _file(path.toJS).toDart).toDart;

  @override
  Future<String> picture(String path) async =>
      fromDisk ? _pictures[path] ??= _copy(path) : path;

  Future<String> _copy(String path) async {
    final String kind = path.split('.').last;
    final web.Blob blob = web.Blob(
      <JSUint8Array>[(await read(path)).toJS].toJS,
      web.BlobPropertyBag(type: 'image/${kind == 'svg' ? 'svg+xml' : kind}'),
    );
    return web.URL.createObjectURL(blob);
  }
}
