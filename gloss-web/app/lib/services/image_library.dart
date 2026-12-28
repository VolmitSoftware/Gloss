/// Local image library backing `textImage` / `animatedTextImage` icons.
///
/// The plugin resolves every icon path against `plugins/Gloss/images/`, so the
/// stored path IS the JSON value and IS the zip entry name — keeping those three
/// identical is the whole point of this class. Browser uploads are normalized
/// to PNG; server-sync imports preserve supported source formats losslessly.
library;

import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:arcane_ui/arcane_ui.dart' show PageFile;
import 'package:archive/archive.dart';
import 'package:image/image.dart' as img;

import '../host/host_images.dart';
import '../l10n/hui_localizations.dart';
import '../logic/menu/menu_rules.dart' show menuImageMost;
import '../state/notifier.dart';
import '../state/workspace_repository.dart';
import 'gif_frame_codec.dart';

part 'images/images.dart';
part 'images/formats.dart';
part 'images/names.dart';
part 'images/uploads.dart';

/// Gloss reads paths with `new File(imagesFolder, path)`; anything longer than
/// this is rejected by common filesystems.
const int huiMaxImagePathLength = 256;

/// `FaviconCache.REQUIRED_SIZE` — the server list takes one size and no
/// other, so a server icon is never scaled to fit the way a text image is.
const int huiFaviconImageDimension = 64;

const int huiMaxStoredImageBytes = 512 * 1024;
const int huiMaxDecodedImageDimension = 4096;
const int huiMaxDecodedImagePixels = 4096 * 4096;
const int huiMaxImportedAnimationFrames = maxImportedGifFrames;
const String huiNormalizedPngDataUriPrefix = 'data:image/png;base64,';
final RegExp _animationFramePathPattern = RegExp(r'^(.*)/frame-\d{3}\.png$');

typedef ImageStorageWriter = FutureOr<bool> Function(String key, String value);
typedef ImageLocalizedMessage = String Function();

FutureOr<bool> _acceptImageStorage(String key, String value) => true;

NormalizedImageData? normalizeUploadedPng(
  String dataUri, {
  int maxDimension = menuImageMost,
}) {
  if (maxDimension <= 0) return null;
  final Uint8List? bytes = decodeDataUriBytes(dataUri);
  if (bytes == null) return null;
  final img.Image? decoded = img.decodePng(bytes);
  if (decoded == null || decoded.width <= 0 || decoded.height <= 0) return null;
  final ({int width, int height}) dimensions = fitImageDimensions(
    decoded.width,
    decoded.height,
    maxDimension,
  );
  final img.Image normalized =
      dimensions.width == decoded.width && dimensions.height == decoded.height
      ? decoded
      : img.copyResize(
          decoded,
          width: dimensions.width,
          height: dimensions.height,
          interpolation: img.Interpolation.average,
        );
  final Uint8List png = img.encodePng(normalized);
  return NormalizedImageData(
    dataUri: '$huiNormalizedPngDataUriPrefix${base64Encode(png)}',
    width: normalized.width,
    height: normalized.height,
  );
}

/// The server-list icon rule. `FaviconCache` refuses any file that is not
/// exactly [huiFaviconImageDimension] square and leaves the vanilla icon in
/// place (`FaviconCache.java:67-71`), so an upload that would have to be
/// resized is refused here instead of being stored as bytes the ping drops.
/// An accepted file keeps its own pixels: re-encoded to canonical PNG, never
/// scaled.
NormalizedImageData? normalizeUploadedFavicon(String dataUri) {
  final Uint8List? bytes = decodeDataUriBytes(dataUri);
  if (bytes == null) return null;
  final img.Image? decoded = img.decodePng(bytes);
  if (decoded == null) return null;
  if (decoded.width != huiFaviconImageDimension ||
      decoded.height != huiFaviconImageDimension) {
    return null;
  }
  return NormalizedImageData(
    dataUri:
        '$huiNormalizedPngDataUriPrefix${base64Encode(img.encodePng(decoded))}',
    width: decoded.width,
    height: decoded.height,
  );
}

/// Why [width]x[height] cannot be a server icon, or null when it can.
ImageLocalizedMessage? faviconSizeRefusal(String name, int width, int height) {
  if (width == huiFaviconImageDimension && height == huiFaviconImageDimension) {
    return null;
  }
  return () => huiText(
    '"{name}" is {width}x{height}; a server icon must be exactly {required}x{required}.',
    <String, Object?>{
      'name': name,
      'width': width,
      'height': height,
      'required': huiFaviconImageDimension,
    },
  );
}

({int width, int height}) fitImageDimensions(
  int width,
  int height,
  int maxDimension,
) {
  if (width <= 0 || height <= 0 || maxDimension <= 0) {
    return (width: 0, height: 0);
  }
  if (width <= maxDimension && height <= maxDimension) {
    return (width: width, height: height);
  }
  final double scale = maxDimension / (width > height ? width : height);
  return (
    width: (width * scale).round().clamp(1, maxDimension),
    height: (height * scale).round().clamp(1, maxDimension),
  );
}

NormalizedImageData? minecraftHeadFromSkinPng(String dataUri) {
  final Uint8List? bytes = decodeDataUriBytes(dataUri);
  if (bytes == null) return null;
  final img.Image? skin = img.decodePng(bytes);
  if (skin == null || skin.width < 64 || skin.width % 64 != 0) return null;
  final int scale = skin.width ~/ 64;
  if (skin.height != 32 * scale && skin.height != 64 * scale) return null;
  img.Image face = img.copyCrop(
    skin,
    x: 8 * scale,
    y: 8 * scale,
    width: 8 * scale,
    height: 8 * scale,
  );
  img.Image hat = img.copyCrop(
    skin,
    x: 40 * scale,
    y: 8 * scale,
    width: 8 * scale,
    height: 8 * scale,
  );
  if (scale != 1) {
    face = img.copyResize(
      face,
      width: 8,
      height: 8,
      interpolation: img.Interpolation.nearest,
    );
    hat = img.copyResize(
      hat,
      width: 8,
      height: 8,
      interpolation: img.Interpolation.nearest,
    );
  }
  if (_skinHasUsableHatLayer(skin, scale)) {
    img.compositeImage(face, hat);
  }
  final Uint8List png = img.encodePng(face);
  return NormalizedImageData(
    dataUri: '$huiNormalizedPngDataUriPrefix${base64Encode(png)}',
    width: 8,
    height: 8,
  );
}

/// The client's own legacy-skin transparency rule, so an old 64x32 skin does not
/// composite to a solid black head.
///
/// A 64x32 skin predates alpha in the format: accounts from that era encode "no
/// hat" as an opaque strip rather than a transparent one, and skin CDNs hand
/// those bytes back unchanged. Minecraft's own downloader checks the whole hat
/// strip (x 32..64, y 0..16) and, when every pixel in it is opaque, discards the
/// overlay entirely instead of drawing it. A 64x64 skin always has a real alpha
/// channel, so the rule never applies to one.
bool _skinHasUsableHatLayer(img.Image skin, int scale) {
  if (skin.height != 32 * scale) return true;
  for (int y = 0; y < 16 * scale; y++) {
    for (int x = 32 * scale; x < 64 * scale; x++) {
      if (skin.getPixel(x, y).a < 128) return true;
    }
  }
  return false;
}

class ImageLibrary extends ChangeNotifier {
  ImageLibrary({
    bool autoLoad = false,
    this._writer = _acceptImageStorage,
    this._workspaceId = 'memory',
    this._queueWrites = false,
    this.storageFailure,
    this.codec = const NoHostImages(),
  });

  static const String storageKeyPrefix = 'gloss.workspace.images.v3';

  static Future<ImageLibrary> open({
    required String workspaceId,
    required WorkspaceRepository repository,
    required HostImages codec,
  }) async {
    final ImageLibrary library = ImageLibrary(
      codec: codec,
      workspaceId: workspaceId,
      writer: repository.write,
      queueWrites: true,
      storageFailure: repository is RecoverableWorkspaceRepository
          ? () => (repository as RecoverableWorkspaceRepository).lastFailure
          : null,
    );
    final String key = '$storageKeyPrefix.$workspaceId';
    final String? raw = await Future<String?>.value(repository.read(key));
    library._loadPayload(raw);
    return library;
  }

  final List<StoredImage> _images = <StoredImage>[];
  late final List<StoredImage> _imagesView = UnmodifiableListView<StoredImage>(
    _images,
  );
  final Set<String> _paths = <String>{};
  late final Set<String> _pathsView = UnmodifiableSetView<String>(_paths);

  /// What is decoded of each path, with the data it came from.
  final Map<String, ({String dataUri, ImagePixels pixels})> _pixels =
      <String, ({String dataUri, ImagePixels pixels})>{};
  final Map<String, Future<ImagePixels?>> _pending =
      <String, Future<ImagePixels?>>{};
  final ImageStorageWriter _writer;
  final HostImages codec;

  /// Why the storage refused the last write, when it knows (another tab
  /// changed the workspace, IndexedDB unavailable). Null means quota.
  final String? Function()? storageFailure;
  String _workspaceId;
  final bool _queueWrites;
  Future<void>? _writeTail;
  int _saveRevision = 0;
  int _persistedRevision = 0;
  bool _quotaExceeded = false;
  ImageLocalizedMessage? _lastError;

  List<StoredImage> get images => _imagesView;

  /// Another number after every change, for what is drawn from the images.
  int get revision => _saveRevision;

  /// Live set of known paths — feed it to `validateHuiMenu(knownImagePaths:)`.
  Set<String> get paths => _pathsView;

  bool get isEmpty => _images.isEmpty;

  bool get quotaExceeded => _quotaExceeded;

  String get workspaceId => _workspaceId;

  String get _storageKey => '$storageKeyPrefix.$_workspaceId';

  bool get hasUnsavedChanges => _persistedRevision < _saveRevision;

  Future<void> get writesSettled => _writeTail ?? Future<void>.value();

  Future<void> useWorkspace(String workspaceId) async {
    await writesSettled;
    _workspaceId = workspaceId;
  }

  String? get lastError => _lastError?.call();

  ImageLocalizedMessage? get lastErrorMessage => _lastError;

  void clearError() {
    _lastError = null;
    _quotaExceeded = false;
  }

  bool contains(String path) => _paths.contains(path);

  StoredImage? byPath(String path) {
    for (final StoredImage image in _images) {
      if (image.path == path) {
        return image;
      }
    }
    return null;
  }

  List<StoredImage> animationFramesFor(String path) {
    final RegExpMatch? match = _animationFramePathPattern.firstMatch(path);
    if (match == null) return const <StoredImage>[];
    final String directory = match.group(1)!;
    final List<StoredImage> frames = _images
        .where(
          (StoredImage image) =>
              _animationFramePathPattern.firstMatch(image.path)?.group(1) ==
              directory,
        )
        .toList(growable: false);
    frames.sort(
      (StoredImage first, StoredImage second) =>
          first.path.compareTo(second.path),
    );
    return List<StoredImage>.unmodifiable(frames);
  }

  void _loadPayload(String? raw) {
    _images.clear();
    if (raw != null && raw.isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(raw);
        List<Object?> entries = const <Object?>[];
        if (decoded is List<Object?>) {
          entries = decoded;
        } else if (decoded is Map<String, Object?> &&
            decoded['images'] is List<Object?>) {
          entries = decoded['images']! as List<Object?>;
        }
        for (final Object? entry in entries) {
          final StoredImage? image = StoredImage.fromJson(entry);
          if (image != null &&
              isValidStoredImageData(image) &&
              !_images.any((StoredImage e) => e.path == image.path)) {
            _images.add(image);
          }
        }
      } catch (_) {
        _lastError = () =>
            huiText('The stored image library was unreadable and was ignored.');
      }
    }
    _reindex();
    notifyListeners();
  }

  /// False when the target path is invalid, unknown, or already taken; the
  /// reason is left in [lastError].
  bool rename(String oldPath, String newPath) {
    final int index = _images.indexWhere((StoredImage e) => e.path == oldPath);
    if (index < 0) {
      _lastError = () => huiText(
        'No image stored at "{path}".',
        <String, Object?>{'path': oldPath},
      );
      return false;
    }
    final String sanitized = _withPngExtension(sanitizeImagePath(newPath));
    if (sanitized == oldPath) {
      return true;
    }
    final ImageLocalizedMessage? problem = _validateImagePathMessage(sanitized);
    if (problem != null) {
      _lastError = problem;
      return false;
    }
    if (_paths.contains(sanitized)) {
      _lastError = () => huiText(
        'An image named "{name}" already exists.',
        <String, Object?>{'name': sanitized},
      );
      return false;
    }
    return _commit(() {
      _images[index] = _images[index].copyWith(path: sanitized);
    });
  }

  void remove(String path) {
    if (!_paths.contains(path)) {
      return;
    }
    _commit(() => _images.removeWhere((StoredImage e) => e.path == path));
  }

  /// Puts back images [remove] took, unless their path is used again.
  bool restore(Iterable<StoredImage> images) {
    final List<StoredImage> missing = <StoredImage>[
      for (final StoredImage image in images)
        if (!_paths.contains(image.path)) image,
    ];
    if (missing.isEmpty) return false;
    return _commit(() => _images.addAll(missing));
  }

  bool clear() => _commit(_images.clear);

  bool replaceAll(Iterable<StoredImage> replacements) {
    final List<StoredImage> next = List<StoredImage>.of(replacements);
    final Set<String> paths = <String>{};
    for (final StoredImage image in next) {
      if (_validateImagePathMessage(image.path) != null ||
          !paths.add(image.path) ||
          !isValidStoredImageData(image)) {
        _lastError = () =>
            huiText('The imported image library contains an invalid entry.');
        _quotaExceeded = false;
        notifyListeners();
        return false;
      }
    }
    return _commit(() {
      _images
        ..clear()
        ..addAll(next);
    });
  }

  bool upsertAll(Iterable<StoredImage> replacements) {
    final List<StoredImage> next = List<StoredImage>.of(replacements);
    final Set<String> paths = <String>{};
    for (final StoredImage image in next) {
      if (_validateImagePathMessage(image.path) != null ||
          !paths.add(image.path) ||
          !isValidStoredImageData(image)) {
        _lastError = () =>
            huiText('The server sync contains an invalid image.');
        _quotaExceeded = false;
        notifyListeners();
        return false;
      }
    }
    return _commit(() {
      for (final StoredImage image in next) {
        final int index = _images.indexWhere(
          (StoredImage current) => current.path == image.path,
        );
        if (index < 0) {
          _images.add(image);
        } else {
          _images[index] = image;
        }
      }
    });
  }

  /// Removes every image in one write (a forgotten server's workspace).
  bool removeAll() => _commit(_images.clear);

  /// Cached pixel grid, decoding it in the background on the first miss. Built
  /// for synchronous draw loops: null means "not ready yet, a repaint is coming".
  ImagePixels? pixelsFor(String path) {
    final ImagePixels? cached = _pixels[path]?.pixels;
    if (cached != null) {
      return cached;
    }
    unawaited(decode(path));
    return null;
  }

  Future<ImagePixels?> decode(String path) {
    final ImagePixels? cached = _pixels[path]?.pixels;
    if (cached != null) {
      return Future<ImagePixels?>.value(cached);
    }
    final Future<ImagePixels?>? pending = _pending[path];
    if (pending != null) {
      return pending;
    }
    final StoredImage? image = byPath(path);
    if (image == null) {
      return Future<ImagePixels?>.value();
    }
    final Future<ImagePixels?> future = _decode(image);
    _pending[path] = future;
    return future;
  }

  Future<ImagePixels?> _decode(StoredImage image) async {
    try {
      final DecodedPixels? decoded = await codec.pixels(image.dataUri);
      if (decoded == null) {
        return null;
      }
      final List<List<int>> rows = List<List<int>>.generate(
        decoded.height,
        (int y) =>
            decoded.argb.sublist(y * decoded.width, (y + 1) * decoded.width),
        growable: false,
      );
      final ImagePixels pixels = ImagePixels(
        width: decoded.width,
        height: decoded.height,
        rows: rows,
      );
      // Another image may have taken the path meanwhile.
      if (byPath(image.path)?.dataUri != image.dataUri) return null;
      _pixels[image.path] = (dataUri: image.dataUri, pixels: pixels);
      notifyListeners();
      return pixels;
    } catch (_) {
      return null;
    } finally {
      _pending.remove(image.path);
    }
  }

  /// Zip whose entry names are exactly the stored paths, so unzipping it into
  /// `plugins/Gloss/images/` resolves every icon.
  Future<List<int>> exportZipBytes() async {
    final Archive archive = Archive();
    for (final StoredImage image in _images) {
      final Uint8List? bytes = decodeDataUriBytes(image.dataUri);
      if (bytes == null) {
        continue;
      }
      archive.add(ArchiveFile.bytes(image.path, bytes));
    }
    return ZipEncoder().encodeBytes(archive);
  }

  int estimateUsageBytes() {
    int total = _storageKey.length * 2;
    for (final StoredImage image in _images) {
      total += image.approximateBytes;
    }
    return total;
  }

  /// Marks a refused write: the storage's own reason when it gave one,
  /// otherwise a full disk.
  void _refused() {
    final String? reason = storageFailure?.call();
    if (reason != null && reason.isNotEmpty) {
      _quotaExceeded = false;
      _lastError = () => reason;
      return;
    }
    _quotaExceeded = true;
    _lastError = _quotaMessage;
  }

  ImageLocalizedMessage get _quotaMessage =>
      () => huiText(
        'Browser storage is full, so nothing was saved. Remove images or shrink them (Gloss images are usually under {maximum}x{maximum} pixels).',
        <String, Object?>{'maximum': menuImageMost},
      );

  bool _commit(void Function() mutation) {
    final List<StoredImage> snapshot = List<StoredImage>.of(_images);
    mutation();
    final String payload = jsonEncode(
      _images
          .map((StoredImage image) => image.toJson())
          .toList(growable: false),
    );
    final int revision = ++_saveRevision;
    if (_queueWrites) {
      final Future<void> previous = _writeTail ?? Future<void>.value();
      _writeTail = previous.then((_) async {
        final bool stored = await _writer(_storageKey, payload);
        if (stored) {
          _persistedRevision = revision;
          _quotaExceeded = false;
          _lastError = null;
        } else {
          _refused();
        }
        notifyListeners();
      });
      _quotaExceeded = false;
      _lastError = null;
      _reindex();
      notifyListeners();
      return true;
    }
    final FutureOr<bool> write = _writer(_storageKey, payload);
    if (write is bool && !write) {
      _images
        ..clear()
        ..addAll(snapshot);
      _saveRevision--;
      _refused();
    } else {
      _quotaExceeded = false;
      _lastError = null;
      if (write is bool) {
        _persistedRevision = revision;
      } else {
        final Future<void> previous = _writeTail ?? Future<void>.value();
        _writeTail = previous.then((_) async {
          final bool stored = await write;
          if (stored) {
            _persistedRevision = revision;
          } else {
            _refused();
            notifyListeners();
          }
        });
      }
    }
    _reindex();
    notifyListeners();
    return write is! bool || write;
  }

  void _reindex() {
    _paths
      ..clear()
      ..addAll(_images.map((StoredImage image) => image.path));
    final Map<String, String> stored = <String, String>{
      for (final StoredImage image in _images) image.path: image.dataUri,
    };
    _pixels.removeWhere(
      (String path, ({String dataUri, ImagePixels pixels}) decoded) =>
          stored[path] != decoded.dataUri,
    );
    _pending.clear();
  }

  String _uniquePath(String path, List<StoredImage> pending) {
    final int dot = path.lastIndexOf('.');
    final int slash = path.lastIndexOf('/');
    final String stem = dot > slash && dot > 0 ? path.substring(0, dot) : path;
    final String extension = dot > slash && dot > 0 ? path.substring(dot) : '';
    for (int i = 2; i < 1000; i++) {
      final String candidate = '$stem-$i$extension';
      if (!_paths.contains(candidate) &&
          !pending.any((StoredImage c) => c.path == candidate)) {
        return candidate;
      }
    }
    return path;
  }

  /// Uploads are re-encoded as PNG, so the stored path must say so.
  String _withPngExtension(String path) {
    final int dot = path.lastIndexOf('.');
    final int slash = path.lastIndexOf('/');
    if (dot > slash && dot > 0) {
      return '${path.substring(0, dot)}.png';
    }
    return '$path.png';
  }

  String _playerHeadPath(String sourceName) {
    final String path = sanitizeImagePath(sourceName);
    final int dot = path.lastIndexOf('.');
    final int slash = path.lastIndexOf('/');
    final String stem = dot > slash && dot > 0 ? path.substring(0, dot) : path;
    return _withPngExtension(sanitizeImagePath('heads/$stem-head'));
  }
}

String animationFrameImagePath(String sourceName, int frameIndex) {
  final String path = sanitizeImagePath(sourceName);
  final int dot = path.lastIndexOf('.');
  final int slash = path.lastIndexOf('/');
  String stem = dot > slash && dot > 0 ? path.substring(0, dot) : path;
  const int reserved = 14;
  if (stem.length > huiMaxImagePathLength - reserved) {
    stem = stem.substring(0, huiMaxImagePathLength - reserved);
  }
  final String number = (frameIndex + 1).toString().padLeft(3, '0');
  return '$stem/frame-$number.png';
}
