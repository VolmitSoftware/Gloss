import '../../state/notifier.dart';

/// Which entry of a document a stage shows: the first one, the one that was
/// written last, or the next one after a press.
final class ShownEntry<K extends Object> extends ChangeNotifier {
  Map<K, String> _known = <K, String>{};
  K? _now;
  final List<K> _before = <K>[];

  static const int _kept = 10;

  /// The one of [entries] that shows. Null without entries.
  K? among(Map<K, String> entries) {
    final List<K> written = _known.isEmpty
        ? <K>[]
        : <K>[
            for (final MapEntry<K, String> entry in entries.entries)
              if (_known[entry.key] != entry.value) entry.key,
          ];
    _known = Map<K, String>.of(entries);
    _before.removeWhere((K key) => !entries.containsKey(key));
    if (!entries.containsKey(_now)) _now = null;
    // More than one at a time is another file or an undo.
    if (written.length == 1) {
      _go(written.single);
    } else {
      _now ??= entries.keys.firstOrNull;
      _before.remove(_now);
    }
    return _now;
  }

  /// What showed before, the last one at the end.
  List<K> get before => _before;

  void next() {
    final List<K> keys = _known.keys.toList();
    final K? now = _now;
    if (now == null || keys.isEmpty) return;
    _go(keys[(keys.indexOf(now) + 1) % keys.length]);
    notifyListeners();
  }

  void _go(K key) {
    final K? now = _now;
    if (now == key) return;
    _before.remove(key);
    if (now != null) {
      _before
        ..remove(now)
        ..add(now);
      if (_before.length > _kept) _before.removeAt(0);
    }
    _now = key;
  }
}
