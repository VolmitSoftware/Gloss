part of 'workspaces.dart';

web.IDBKeyRange _documentRange(String key) {
  final String prefix = workspaceDocumentPrefix(key);
  return web.IDBKeyRange.bound(prefix.toJS, '$prefix\uffff'.toJS);
}

/// Puts a workspace's layout and document records next to its header,
/// replacing every document record it had.
void _putRecords(
  web.IDBObjectStore records,
  String key,
  WorkspaceRecordSet set,
) {
  records.delete(_documentRange(key));
  set.documents.forEach((String id, String value) {
    records.put(value.toJS, workspaceDocumentKey(key, id).toJS);
  });
  records.put(set.layout.toJS, workspaceLayoutKey(key).toJS);
}

/// [value] as records when it is a workspace written whole; other records
/// (image libraries) are stored as they are.
WorkspaceRecordSet? _layered(String value) {
  final Map<String, Object?>? whole = wholeWorkspaceOf(value);
  return whole == null ? null : splitWorkspaceRecord(whole);
}

/// The workspace of [key] as one record, from [header] and the layout and
/// document records stored beside it.
Future<String> _assemble(web.IDBDatabase database, String key, String header) {
  final Completer<String> completer = Completer<String>();
  try {
    final web.IDBTransaction transaction = database.transaction(
      IndexedDbWorkspaceRepository._recordsStore.toJS,
      'readonly',
    );
    final web.IDBObjectStore records = transaction.objectStore(
      IndexedDbWorkspaceRepository._recordsStore,
    );
    final web.IDBRequest layout = records.get(workspaceLayoutKey(key).toJS);
    final web.IDBKeyRange range = _documentRange(key);
    final web.IDBRequest keys = records.getAllKeys(range);
    final web.IDBRequest values = records.getAll(range);
    transaction.oncomplete = ((web.Event event) {
      try {
        final List<JSAny?> names = (keys.result! as JSArray<JSAny?>).toDart;
        final List<JSAny?> bodies = (values.result! as JSArray<JSAny?>).toDart;
        final Map<String, String> documents = <String, String>{};
        for (int index = 0; index < names.length; index++) {
          final String? id = workspaceDocumentIdOf(
            key,
            (names[index]! as JSString).toDart,
          );
          final JSAny? body = bodies[index];
          if (id != null && body != null && body.isA<JSString>()) {
            documents[id] = (body as JSString).toDart;
          }
        }
        final JSAny? shape = layout.result;
        completer.complete(
          assembleWorkspaceRecord(
            header: header,
            layout: shape != null && shape.isA<JSString>()
                ? (shape as JSString).toDart
                : null,
            documents: documents,
          ),
        );
      } catch (error, stackTrace) {
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      }
    }).toJS;
    transaction.onabort = ((web.Event event) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('IndexedDB read failed.'));
      }
    }).toJS;
  } catch (error, stackTrace) {
    completer.completeError(error, stackTrace);
  }
  return completer.future;
}

JSAny _encodeRecord(_StoredRecord record) => <String, Object>{
  'value': record.value,
  'revision': record.revision,
}.jsify()!;

_RecordReadResult _decodeRecord(JSAny? raw) {
  if (raw == null) return const _RecordReadResult.missing();
  if (raw.isA<JSString>()) {
    final JSString value = raw as JSString;
    return _RecordReadResult.valid(
      _StoredRecord(value: value.toDart, revision: 0),
    );
  }
  final Object? decoded = raw.dartify();
  if (decoded is! Map) return const _RecordReadResult.malformed();
  final Object? value = decoded['value'];
  final Object? revision = decoded['revision'];
  final bool validRevision =
      revision is num &&
      revision.toDouble().isFinite &&
      revision.toInt() >= 0 &&
      revision.toDouble() == revision.toInt().toDouble();
  if (value is! String || !validRevision) {
    return _RecordReadResult.malformed(
      revision: validRevision ? revision.toInt() : 0,
    );
  }
  return _RecordReadResult.valid(
    _StoredRecord(value: value, revision: revision.toInt()),
  );
}

enum _RecordReadKind { missing, valid, malformed }

final class _RecordReadResult {
  const _RecordReadResult.missing()
    : kind = _RecordReadKind.missing,
      record = null,
      revision = 0;

  _RecordReadResult.valid(_StoredRecord value)
    : kind = _RecordReadKind.valid,
      record = value,
      revision = value.revision;

  const _RecordReadResult.malformed({this.revision = 0})
    : kind = _RecordReadKind.malformed,
      record = null;

  final _RecordReadKind kind;
  final _StoredRecord? record;
  final int revision;
}

final class _StoredRecord {
  const _StoredRecord({required this.value, required this.revision});

  final String value;
  final int revision;
}

void _complete(Completer<bool> completer, bool value) {
  if (!completer.isCompleted) completer.complete(value);
}
