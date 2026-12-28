import 'dart:async';

import 'package:gloss_editor/services/server/server_profiles.dart';

class MemoryKeyValueStore implements KeyValueStore {
  MemoryKeyValueStore({this.refuseWrites = false});

  final Map<String, String> values = <String, String>{};

  /// Acts like a private window that refuses storage.
  final bool refuseWrites;
  final StreamController<String?> _changes =
      StreamController<String?>.broadcast(sync: true);

  @override
  String? read(String key) => values[key];

  @override
  bool write(String key, String value) {
    values[key] = value;
    return !refuseWrites;
  }

  @override
  void remove(String key) => values.remove(key);

  @override
  Stream<String?> get changes => _changes.stream;

  /// What another tab sharing this storage does: write [key] and say so.
  void writeFromOtherTab(String key, String? value) {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
    _changes.add(key);
  }
}
