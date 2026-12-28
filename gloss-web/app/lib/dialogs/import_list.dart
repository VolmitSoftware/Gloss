import 'dart:async';
import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart' show PageFile;

import '../attention/connection_words.dart' show countsLine;
import '../config/kind_groups.dart';
import '../doctype/doctype.dart';
import '../host/host_images.dart';
import '../l10n/hui_localizations.dart';
import '../logic/advanced_notice.dart';
import '../logic/validation.dart' show HuiIssue;
import '../model/model.dart' show HuiFormatException;
import '../services/catalogs.dart';
import '../services/image_library.dart';
import '../services/storage_service.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../state/editor_store.dart';
import '../state/notifier.dart';
import '../state/workspace.dart';
import '../state/workspace_bundle.dart';
import '../state/workspace_route.dart';
import 'custom_items.dart';
import 'workspace_merge.dart';

/// What a file turned out to be.
enum ImportKind { reading, document, workspace, catalog, image, nothing }

enum ImportChoice { add, replace, skip }

/// One file in the list of Import.
final class ImportEntry {
  ImportEntry(this.id, this.name);

  final String id;
  final String name;

  ImportKind kind = ImportKind.reading;

  /// What it is, in words, and why it cannot be used.
  String line = '';
  String? failure;

  List<ImportChoice> choices = const <ImportChoice>[ImportChoice.skip];
  ImportChoice choice = ImportChoice.skip;

  /// Its text, for a document that a server handed over.
  String? text;
  PageFile? file;
  DocumentTypeAdapter? type;
  List<HuiIssue> problems = const <HuiIssue>[];

  /// The document that Replace changes.
  WorkspaceDoc? replaces;
  WorkspaceBundle? workspace;
  HuiCustomItemCatalog? catalog;

  bool get isTaken => choice != ImportChoice.skip;
}

/// The files that somebody wants to import, what each is, and what happens
/// with it.
final class ImportList extends ChangeNotifier {
  ImportList(this.session) {
    _shown[session] = this;
  }

  /// The list of the open dialog, for files that are dropped meanwhile.
  static ImportList? of(EditorSession session) => _shown[session];
  static final Expando<ImportList> _shown = Expando<ImportList>();

  static const String pastedId = 'pasted';

  /// Reading that takes longer than this is said.
  static const Duration _patience = Duration(milliseconds: 200);

  final EditorSession session;

  List<ImportEntry> get entries => <ImportEntry>[
    ..._files,
    if (_pasted case final ImportEntry pasted) pasted,
  ];
  final List<ImportEntry> _files = <ImportEntry>[];
  ImportEntry? _pasted;

  /// Whether the import runs.
  bool get isBusy => _isBusy;
  bool _isBusy = false;

  bool _disposed = false;
  int _next = 0;

  OpenWorkspace get _open => session.open!;
  EditorStore get _store => _open.store;
  Workspace get _workspace => _open.workspace;

  bool get canWrite => !(session.open?.readOnly ?? true);

  /// How many files the button takes.
  int get count => <ImportEntry>[
    for (final ImportEntry entry in entries)
      if (entry.isTaken) entry,
  ].length;

  ImportEntry? get replacement {
    for (final ImportEntry entry in entries) {
      if (entry.kind == ImportKind.workspace &&
          entry.choice == ImportChoice.replace) {
        return entry;
      }
    }
    return null;
  }

  void choose(ImportEntry entry, ImportChoice choice) {
    entry.choice = choice;
    _tell();
  }

  // --- reading ---------------------------------------------------------------------

  Future<void> add(List<PageFile> files) async {
    final List<ImportEntry> added = <ImportEntry>[
      for (final PageFile file in files)
        ImportEntry('file-${_next++}', file.name)..file = file,
    ];
    final Timer late = Timer(_patience, () {
      _files.addAll(
        added.where((ImportEntry entry) => !_files.contains(entry)),
      );
      _tell();
    });
    for (final ImportEntry entry in added) {
      await _readFile(entry);
      if (_disposed) {
        late.cancel();
        return;
      }
      if (!late.isActive) _tell();
    }
    if (late.isActive) {
      late.cancel();
      _files.addAll(added);
    }
    _tell();
  }

  /// Reads what stands in the field. An empty one has no row.
  void paste(String text) {
    if (text.trim().isEmpty) {
      _pasted = null;
    } else {
      final ImportEntry entry = ImportEntry(pastedId, huiText('Pasted text'));
      _readText(entry, text);
      _pasted = entry;
    }
    _tell();
  }

  void take(WorkspaceMenuImportEnvelope handover) {
    final ImportEntry entry = ImportEntry(
      'file-${_next++}',
      '${handover.runtimeId}.json',
    );
    _readText(entry, handover.json);
    _files.add(entry);
    _tell();
  }

  static final RegExp _picture = RegExp(
    r'\.(png|jpe?g|jfif|gif|webp|bmp|avif|svg|tiff?)$',
    caseSensitive: false,
  );

  Future<void> _readFile(ImportEntry entry) async {
    final PageFile file = entry.file!;
    try {
      if ((file.mimeType?.startsWith('image/') ?? false) ||
          _picture.hasMatch(file.name)) {
        await _readPicture(entry, file);
      } else {
        _readText(entry, await file.readText());
      }
    } on Object {
      _refuse(entry, huiText('The browser could not read this file.'));
    }
  }

  Future<void> _readPicture(ImportEntry entry, PageFile file) async {
    final DecodedImageBatch? picture = await session.host.images.decode(file);
    if (picture == null || picture.frames.isEmpty) {
      _refuse(entry, huiText('The browser could not read this file.'));
      return;
    }
    final DecodedImageFile first = picture.frames.first;
    entry
      ..kind = ImportKind.image
      ..line = <String>[
        huiText('Image {width} x {height}', <String, Object?>{
          'width': first.width,
          'height': first.height,
        }),
        if (picture.totalFrames > 1)
          huiPlural(
            'import.frames.count',
            picture.totalFrames,
            oneEnglish: '{count} frame',
            otherEnglish: '{count} frames',
          ),
      ].join(', ')
      ..choices = const <ImportChoice>[ImportChoice.add, ImportChoice.skip]
      ..choice = ImportChoice.add;
  }

  static void _refuse(ImportEntry entry, String? why) => entry
    ..kind = ImportKind.nothing
    ..line = ''
    ..failure = why ?? huiText('Not a Gloss file');

  void _readText(ImportEntry entry, String text) {
    final Object? file;
    try {
      file = jsonDecode(text);
    } on FormatException {
      _refuse(entry, huiText('That is not valid JSON.'));
      return;
    }
    entry.text = text;
    if (file is Map && file['format'] == WorkspaceBundle.format) {
      _readWorkspace(entry, text);
      return;
    }
    if (file is Map &&
        file['items'] is List &&
        !file.containsKey('schemaVersion')) {
      final HuiCustomItemCatalog? items = HuiCustomItemCatalog.parse(text);
      if (items != null && items.isNotEmpty) {
        entry
          ..kind = ImportKind.catalog
          ..catalog = items
          ..line =
              '${huiText('Custom item catalog')}, ${customItemsLine(items)}'
          ..choices = const <ImportChoice>[ImportChoice.add, ImportChoice.skip]
          ..choice = ImportChoice.add;
        return;
      }
    }
    try {
      _readDocument(entry, text);
    } on HuiFormatException catch (error) {
      _refuse(
        entry,
        huiText('{message} (at {path})', <String, Object?>{
          'message': error.message,
          'path': error.path,
        }),
      );
    } on FormatException catch (error) {
      _refuse(entry, error.message);
    } on Object {
      _refuse(
        entry,
        huiText('That JSON is not a supported Gloss runtime document.'),
      );
    }
  }

  void _readDocument(ImportEntry entry, String text) {
    final DocumentTypeAdapter type = _store.readDocument(text).type;
    final WorkspaceDoc? open = _workspace.active;
    final bool isOnce = type.fixedRuntimeId != null;
    final WorkspaceDoc? replaces = isOnce
        ? _workspace.docs
              .where((WorkspaceDoc doc) => doc.kind == type.kind)
              .firstOrNull
        : open?.kind == type.kind
        ? open
        : null;
    final String id = _store.runtimeIdFromFile(
      type.kind,
      _fileNameOf(entry, type),
    );
    final Object? file = jsonDecode(text);
    entry
      ..kind = ImportKind.document
      ..type = type
      ..replaces = replaces
      ..problems = _store.problemsIn(type.kind, text)
      ..line = <String>[
        kindSingular(type.kind),
        // Its file says the name already, unless that one is taken.
        if (!isOnce && '$id.json' != entry.name)
          huiText('id {id}', <String, Object?>{'id': id}),
        ..._facts(file),
        ..._traits(type.kind, file),
      ].join(', ')
      ..choices = <ImportChoice>[
        if (!isOnce || replaces == null) ImportChoice.add,
        if (replaces != null) ImportChoice.replace,
        ImportChoice.skip,
      ];
    entry.choice = entry.choices.first;
  }

  static String _fileNameOf(ImportEntry entry, DocumentTypeAdapter type) =>
      entry.id == pastedId ? '${type.syncWireKind}.json' : entry.name;

  /// What tells two versions of a document apart, or decides whether it fits.
  static List<String> _traits(WorkspaceDocKind kind, Object? file) {
    if (file is! Map<String, Object?>) return const <String>[];
    return <String>[
      if (kind == DocumentTypes.menu.kind)
        switch (file['maxDistance']) {
          final num distance => huiText(
            'up to {distance} blocks away',
            <String, Object?>{'distance': distance},
          ),
          _ => huiText('from any distance'),
        },
      if (kind == DocumentTypes.containerPreview.kind)
        file['card'] == null ? huiText('no card') : huiText('with a card'),
      if (kind == DocumentTypes.animation.kind)
        switch ('${file['mode']}'.toLowerCase()) {
          'ascend' => huiText('Ascend'),
          'descend' => huiText('Descend'),
          'ascend_descend' => huiText('Ping-pong'),
          'random' => huiText('Random'),
          final String other => other,
        },
      if (file['revision'] case final num revision)
        huiText('revision {revision}', <String, Object?>{'revision': revision}),
    ];
  }

  /// How much there is of what a kind is made of.
  static List<String> _facts(Object? file) {
    int lengthOf(String key, [Object? place]) => switch (place ?? file) {
      final Map<Object?, Object?> map => switch (map[key]) {
        final List<Object?> list => list.length,
        _ => 0,
      },
      _ => 0,
    };
    final int components = lengthOf('components');
    final int elements = lengthOf('elements');
    final int frames = lengthOf('frames');
    final int lines = switch (file) {
      {'presentation': final Map<Object?, Object?> shown} => lengthOf(
        'lines',
        shown,
      ),
      _ => lengthOf('lines'),
    };
    final int entries = lengthOf('entries');
    final int variants = lengthOf('variants');
    return <String>[
      if (components > 0)
        huiPlural(
          'import.components.count',
          components,
          oneEnglish: '{count} component',
          otherEnglish: '{count} components',
        ),
      if (elements > 0)
        huiPlural(
          'import.elements.count',
          elements,
          oneEnglish: '{count} element',
          otherEnglish: '{count} elements',
        ),
      if (frames > 0)
        huiPlural(
          'import.frames.count',
          frames,
          oneEnglish: '{count} frame',
          otherEnglish: '{count} frames',
        ),
      if (lines > 0)
        huiPlural(
          'import.lines.count',
          lines,
          oneEnglish: '{count} line',
          otherEnglish: '{count} lines',
        ),
      if (entries > 0)
        huiPlural(
          'import.entries.count',
          entries,
          oneEnglish: '{count} entry',
          otherEnglish: '{count} entries',
        ),
      if (variants > 0)
        huiPlural(
          'import.looks.count',
          variants,
          oneEnglish: '{count} look',
          otherEnglish: '{count} looks',
        ),
    ];
  }

  void _readWorkspace(ImportEntry entry, String text) {
    final WorkspaceBundleDecodeResult read = decodeWorkspaceBundle(
      text,
      _workspace,
    );
    final WorkspaceBundle? bundle = read.bundle;
    if (bundle == null) {
      _refuse(entry, read.error);
      return;
    }
    entry
      ..kind = ImportKind.workspace
      ..workspace = bundle
      ..failure = read.workspaceCheck?.warning
      ..line =
          '${huiText('Workspace')}, '
          '${countsLine(documents: read.workspaceCheck?.documentCount ?? 0, images: bundle.images.length)}'
      ..choices = <ImportChoice>[
        ImportChoice.add,
        // The copy of a server's workspace belongs to that server.
        if (!_open.isServer) ImportChoice.replace,
        ImportChoice.skip,
      ]
      ..choice = ImportChoice.add;
  }

  // --- importing --------------------------------------------------------------------

  /// Takes in every file that is not skipped. What failed stays in the list
  /// with its reason. True when everything went well.
  Future<bool> run() async {
    if (_isBusy || !canWrite) return false;
    _isBusy = true;
    _tell();
    final _Import import = _Import(session, _open);
    try {
      for (final ImportEntry entry in _inOrder()) {
        entry.failure = await import.take(entry);
        if (entry.failure == null) {
          _files.remove(entry);
          if (identical(entry, _pasted)) _pasted = null;
        }
      }
    } finally {
      import.finish();
      _isBusy = false;
      _tell();
    }
    return !entries.any((ImportEntry entry) => entry.isTaken);
  }

  /// A workspace comes first, since it may replace everything, and what
  /// documents refer to comes before them.
  List<ImportEntry> _inOrder() {
    int rank(ImportEntry entry) => switch (entry.kind) {
      ImportKind.workspace => entry.choice == ImportChoice.replace ? 0 : 1,
      ImportKind.catalog => 2,
      ImportKind.image => 3,
      _ => entry.choice == ImportChoice.replace ? 4 : 5,
    };
    final List<ImportEntry> all = entries;
    return <ImportEntry>[
      for (int wanted = 0; wanted <= 5; wanted++)
        for (final ImportEntry entry in all)
          if (entry.isTaken && rank(entry) == wanted) entry,
    ];
  }

  void _tell() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    if (identical(_shown[session], this)) _shown[session] = null;
    super.dispose();
  }
}

/// One press on Import: what it did, and how it is undone.
final class _Import {
  _Import(this.session, this.open)
    : _sink = open.store.onImported,
      _errors = open.store.onError,
      _before = open.workspace.activeId {
    // One answer for all of them, at the end.
    open.store
      ..onImported = ((List<ArrivedDocument> documents, String? _) =>
          _arrived.addAll(documents))
      ..onError = (String message) => _failure = message;
  }

  final EditorSession session;
  final OpenWorkspace open;
  final EditorImportSink? _sink;
  final EditorMessageSink? _errors;
  final String? _before;

  final List<ArrivedDocument> _arrived = <ArrivedDocument>[];

  /// From the first change to the last.
  final List<void Function()> _back = <void Function()>[];
  final List<String> _notes = <String>[];
  String? _failure;
  String? _first;
  int _documents = 0, _images = 0;
  bool _isFinal = false;

  EditorStore get _store => open.store;
  Workspace get _workspace => open.workspace;

  /// Takes [entry] in. Returns why it could not.
  Future<String?> take(ImportEntry entry) async {
    _failure = null;
    final bool taken = switch (entry.kind) {
      ImportKind.document =>
        entry.choice == ImportChoice.replace ? _replace(entry) : _add(entry),
      ImportKind.workspace =>
        entry.choice == ImportChoice.replace
            ? await _replaceAll(entry.workspace!)
            : _addAll(entry.workspace!),
      ImportKind.catalog => _use(entry),
      ImportKind.image => await _addImage(entry.file!),
      ImportKind.reading || ImportKind.nothing => true,
    };
    return taken
        ? null
        : _failure ?? huiText('The browser could not save this.');
  }

  bool _add(ImportEntry entry) {
    final String name = ImportList._fileNameOf(entry, entry.type!);
    if (!_store.importJsonAsNewDocument(name, entry.text!)) return false;
    final String id = _workspace.activeId!;
    _first ??= id;
    _documents++;
    _back.add(() => _store.deleteDocument(id));
    return true;
  }

  bool _replace(ImportEntry entry) {
    final String id = entry.replaces!.id;
    if (!_store.openDocument(id)) return false;
    final Map<String, Object?> before = _store.authoredJson;
    _failure = _store.writeAuthored(
      'import JSON',
      jsonDecode(entry.text!) as Map<String, Object?>,
      step: true,
    );
    if (_failure != null) return false;
    _first ??= id;
    _documents++;
    _arrived.add((id: id, kind: entry.type!.kind));
    _back.add(() {
      if (_store.openDocument(id)) {
        _store.writeAuthored('import JSON', before, step: true);
      }
    });
    return true;
  }

  bool _addAll(WorkspaceBundle bundle) {
    final ({List<WorkspaceDoc> documents, List<WorkspaceFolder> folders})?
    content = _workspace.portableContent(bundle.workspaceState);
    if (content == null) return false;
    final WorkspaceAdditions added = WorkspaceAdditions.of(
      _workspace,
      folders: content.folders,
      documents: content.documents,
    );
    _store.flushAutosave();
    if (!_workspace.applyBatch(
      folders: added.folders,
      documents: added.documents,
    )) {
      _failure = _workspace.lastError;
      return false;
    }
    _first ??= added.documents.firstOrNull?.id;
    _documents += added.documents.length;
    _arrived.addAll(<ArrivedDocument>[
      for (final WorkspaceDoc doc in added.documents)
        (id: doc.id, kind: doc.kind),
    ]);
    if (added.taken.isNotEmpty) {
      _notes.add(
        huiText('Already here and not changed: {names}', <String, Object?>{
          'names': <String>[
            for (final WorkspaceDoc doc in added.taken) kindSingular(doc.kind),
          ].join(', '),
        }),
      );
    }
    _addPictures(<StoredImage>[
      for (final StoredImage image in bundle.images)
        if (!open.images.contains(image.path)) image,
    ]);
    _back.add(() {
      _workspace.applyBatch(
        removals: <String>{
          for (final WorkspaceDoc doc in added.documents)
            if (_workspace.byId(doc.id) != null) doc.id,
        },
      );
      for (final WorkspaceFolder folder in added.folders.reversed) {
        _workspace.deleteFolder(folder.id);
      }
    });
    return true;
  }

  void _addPictures(List<StoredImage> missing) {
    if (missing.isEmpty) return;
    if (!open.images.restore(missing)) {
      _notes.add(
        open.images.lastError ??
            huiText('The bundled images could not be saved.'),
      );
      return;
    }
    _images += missing.length;
    _back.add(() {
      for (final StoredImage image in missing) {
        open.images.remove(image.path);
      }
    });
  }

  Future<bool> _replaceAll(WorkspaceBundle bundle) async {
    if (!await _store.importBundle(bundle)) return false;
    _isFinal = true;
    _documents += _workspace.docs.length;
    _images += bundle.images.length;
    _first ??= _workspace.activeId;
    _arrived.addAll(<ArrivedDocument>[
      for (final WorkspaceDoc doc in _workspace.docs)
        (id: doc.id, kind: doc.kind),
    ]);
    return true;
  }

  bool _use(ImportEntry entry) {
    final HuiCustomItemCatalog before = session.catalogs.customItems;
    final String? text = StorageService.read(HuiCustomItemCatalog.storageKey);
    if (useCustomItems(session, entry.catalog!, entry.text!)
        case final String warning) {
      _notes.add(warning);
    } else if (_documents == 0) {
      _catalog = customItemsLine(entry.catalog!);
    }
    _back.add(() => restoreCustomItems(session, before, text));
    return true;
  }

  String? _catalog;

  Future<bool> _addImage(PageFile file) async {
    final ImageAddOutcome outcome = await open.images.addFromFiles(<PageFile>[
      file,
    ]);
    if (outcome.added.isEmpty) {
      _failure = outcome.errors.firstOrNull;
      return false;
    }
    _notes.addAll(outcome.warnings);
    _images += outcome.added.length;
    _back.add(() {
      for (final StoredImage image in outcome.added) {
        open.images.remove(image.path);
      }
    });
    return true;
  }

  /// Opens the first new document and says what happened, once.
  void finish() {
    _store
      ..onImported = _sink
      ..onError = _errors;
    if (_first case final String first when _workspace.byId(first) != null) {
      session.documents.open(first);
    }
    if (_arrived.isNotEmpty) session.announce(Arrival.imported, _arrived);
    if (_said() case final String said) {
      if (_isFinal || _back.isEmpty) {
        session.messages.done(said, slot: 'import');
      } else {
        session.messages.undo(said, _undo, slot: 'import');
      }
    }
    if (_notes.isNotEmpty) session.messages.warn(_notes.join(' '));
  }

  String? _said() {
    if (_documents > 0) {
      return huiText('Imported {what}', <String, Object?>{
        'what': countsLine(documents: _documents, images: _images),
      });
    }
    if (_images > 0) {
      return huiPlural(
        'images.added_count_short',
        _images,
        oneEnglish: 'Added {count} image',
        otherEnglish: 'Added {count} images',
      );
    }
    return _catalog == null
        ? null
        : '${huiText('Custom item catalog')}: $_catalog';
  }

  void _undo() {
    if (!identical(session.open, open)) return;
    for (final void Function() back in _back.reversed) {
      back();
    }
    if (_before case final String before when _workspace.byId(before) != null) {
      session.documents.open(before);
    }
  }
}
