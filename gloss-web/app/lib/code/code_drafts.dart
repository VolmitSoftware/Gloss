/// Text that was typed in Code and not applied yet, one per document.
///
/// Nothing in here is dropped by anybody but the person: Code leaves the page
/// with its tab, and the document can change from outside, so the text waits
/// here until it is applied or reverted.
library;

import 'dart:async';
import 'dart:convert';

import '../services/server/server_profiles.dart' show KeyValueStore;
import '../state/notifier.dart';

final class CodeDraft {
  const CodeDraft(this.text, this.base);

  final String text;

  /// The text of the document when typing began, or null when it is unknown.
  final String? base;
}

/// Where the texts outlive a reload of the page.
typedef DraftPlace = ({KeyValueStore store, String key});

final class CodeDrafts extends ChangeNotifier {
  /// Reads the texts of [place] for the documents that still [exists].
  CodeDrafts([this.place, bool Function(String documentId)? exists]) {
    if (place case (:final KeyValueStore store, :final String key)) {
      for (final MapEntry<String, CodeDraft> entry in _stored(
        store.read(key),
      ).entries) {
        if (exists?.call(entry.key) ?? true) {
          _byDocument[entry.key] = entry.value;
        }
      }
    }
  }

  final DraftPlace? place;
  final Map<String, CodeDraft> _byDocument = <String, CodeDraft>{};
  Timer? _writes;

  static Map<String, CodeDraft> _stored(String? text) {
    if (text == null) return const <String, CodeDraft>{};
    try {
      return <String, CodeDraft>{
        for (final MapEntry<String, Object?> entry
            in (jsonDecode(text) as Map<String, Object?>).entries)
          if (entry.value case {'text': final String text})
            entry.key: CodeDraft(
              text,
              (entry.value! as Map<String, Object?>)['base'] as String?,
            ),
      };
    } on Object {
      // Somebody else wrote there.
      return const <String, CodeDraft>{};
    }
  }

  /// Writes what waits, such as before the page is gone.
  void flush() {
    if (_writes == null) return;
    _writes!.cancel();
    _writes = null;
    final (:KeyValueStore store, :String key) = place!;
    if (_byDocument.isEmpty) {
      store.remove(key);
      return;
    }
    store.write(
      key,
      jsonEncode(<String, Object?>{
        for (final MapEntry<String, CodeDraft> entry in _byDocument.entries)
          entry.key: <String, String?>{
            'text': entry.value.text,
            'base': entry.value.base,
          },
      }),
    );
  }

  @override
  void dispose() {
    flush();
    super.dispose();
  }

  /// Goes up with every change, for what is drawn from it.
  int get revision => _revision;
  int _revision = 0;

  /// Keeps [text] for [documentId]. [base] counts for the first text only: a
  /// draft stays based on the document it was started from. An empty id is
  /// ignored, because nothing is open to come back to.
  void park(String documentId, String text, {String? base}) {
    if (documentId.isEmpty) return;
    final CodeDraft? before = _byDocument[documentId];
    if (before != null && before.text == text) return;
    _byDocument[documentId] = CodeDraft(
      text,
      before == null ? base : before.base,
    );
    _changed();
  }

  /// The person decided to keep the text over a document that changed.
  void rebase(String documentId, String base) {
    final CodeDraft? before = _byDocument[documentId];
    if (before == null || before.base == base) return;
    _byDocument[documentId] = CodeDraft(before.text, base);
    _changed();
  }

  CodeDraft? of(String documentId) => _byDocument[documentId];

  String? peek(String documentId) => _byDocument[documentId]?.text;

  void drop(String documentId) {
    if (_byDocument.remove(documentId) != null) _changed();
  }

  bool has(String documentId) => _byDocument.containsKey(documentId);

  /// Whether the document changed since the text was started from it.
  bool isStale(String documentId, String current) {
    final String? base = _byDocument[documentId]?.base;
    return base != null && base != current;
  }

  int get length => _byDocument.length;

  static const Duration _pause = Duration(milliseconds: 500);

  void _changed() {
    _revision++;
    if (place != null) _writes ??= Timer(_pause, flush);
    notifyListeners();
  }
}
