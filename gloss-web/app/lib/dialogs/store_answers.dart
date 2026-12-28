import '../state/editor_store.dart';

/// Runs [change] on [store] and gives back what the store would have said in
/// a message, so that the dialog that asked for it can say it in its own
/// place.
({T result, String? problem}) answered<T>(
  EditorStore store,
  T Function() change,
) {
  final EditorMessageSink? onError = store.onError, onInfo = store.onInfo;
  final EditorImportSink? onImported = store.onImported;
  String? problem;
  store
    ..onError = ((String text) => problem = text)
    ..onInfo = null
    ..onImported = null;
  try {
    return (result: change(), problem: problem);
  } finally {
    store
      ..onError = onError
      ..onInfo = onInfo
      ..onImported = onImported;
  }
}
