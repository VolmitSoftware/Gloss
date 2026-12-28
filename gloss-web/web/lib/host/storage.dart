import 'dart:async';
import 'dart:js_interop';

import 'package:gloss_editor/services/server/storage_area.dart';
import 'package:gloss_editor/services/storage_service.dart';
import 'package:web/web.dart' as web;

/// localStorage or sessionStorage.
final class BrowserStorage implements PageStorage {
  const BrowserStorage(this._open);

  static const BrowserStorage local = BrowserStorage(_local);
  static const BrowserStorage session = BrowserStorage(_session);

  static web.Storage _local() => web.window.localStorage;
  static web.Storage _session() => web.window.sessionStorage;

  /// A browser that blocks storage throws here, so it is asked every time.
  final web.Storage Function() _open;

  /// Whether the browser takes a value now. It refuses in some private
  /// windows, with blocked cookies and when the space is full.
  bool get writes {
    const String probe = '${StorageService.keyPrefix}probe';
    try {
      setItem(probe, '1');
      removeItem(probe);
      return true;
    } on Object {
      return false;
    }
  }

  @override
  List<String> get keys {
    final web.Storage storage = _open();
    return <String>[
      for (int index = 0; index < storage.length; index++) ?storage.key(index),
    ];
  }

  @override
  bool get lasts => true;

  @override
  String? getItem(String key) => _open().getItem(key);

  @override
  void setItem(String key, String value) => _open().setItem(key, value);

  @override
  void removeItem(String key) => _open().removeItem(key);
}

StorageAreaKeyValueStore openLocalStore() => StorageAreaKeyValueStore(
  BrowserStorage.local,
  otherTabs: _writesOfOtherTabs(),
);

StorageAreaKeyValueStore openSessionStore() =>
    StorageAreaKeyValueStore(BrowserStorage.session);

Stream<String?> _writesOfOtherTabs() {
  final StreamController<String?> keys = StreamController<String?>.broadcast(
    sync: true,
  );
  web.window.addEventListener(
    'storage',
    ((web.StorageEvent event) => keys.add(event.key)).toJS,
  );
  return keys.stream;
}
