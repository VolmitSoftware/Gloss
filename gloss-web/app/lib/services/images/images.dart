part of '../image_library.dart';

final class StoredPngData {
  const StoredPngData({
    required this.bytes,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;
  final int width;
  final int height;
}

final class StoredImageData {
  const StoredImageData({
    required this.bytes,
    required this.width,
    required this.height,
    required this.mediaType,
  });

  final Uint8List bytes;
  final int width;
  final int height;
  final String mediaType;
}

final class NormalizedImageData {
  const NormalizedImageData({
    required this.dataUri,
    required this.width,
    required this.height,
  });

  final String dataUri;
  final int width;
  final int height;
}

class StoredImage {
  const StoredImage({
    required this.path,
    required this.dataUri,
    required this.width,
    required this.height,
  });

  /// Path relative to `plugins/Gloss/images/`, forward slashes, no leading `/`.
  final String path;

  /// Validated base64 data URI. Uploads are PNG; synced assets may retain JPEG,
  /// GIF, WebP or BMP bytes.
  final String dataUri;
  final int width;
  final int height;

  bool get isOversized =>
      width > menuImageMost ||
      height > menuImageMost;

  int get approximateBytes => (dataUri.length + path.length + 48) * 2;

  StoredImage copyWith({
    String? path,
    String? dataUri,
    int? width,
    int? height,
  }) => StoredImage(
    path: path ?? this.path,
    dataUri: dataUri ?? this.dataUri,
    width: width ?? this.width,
    height: height ?? this.height,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'path': path,
    'dataUri': dataUri,
    'width': width,
    'height': height,
  };

  static StoredImage? fromJson(Object? raw) {
    if (raw is! Map<String, Object?>) {
      return null;
    }
    final Object? path = raw['path'];
    final Object? dataUri = raw['dataUri'];
    if (path is! String ||
        dataUri is! String ||
        path.isEmpty ||
        dataUri.isEmpty) {
      return null;
    }
    final Object? width = raw['width'];
    final Object? height = raw['height'];
    return StoredImage(
      path: path,
      dataUri: dataUri,
      width: width is num ? width.toInt() : 0,
      height: height is num ? height.toInt() : 0,
    );
  }
}

/// Row-major pixel grid, `rows[y][x]` packed as 0xAARRGGBB — the exact shape the
/// canvas needs to emit one block character per source pixel.
class ImagePixels {
  const ImagePixels({
    required this.width,
    required this.height,
    required this.rows,
  });

  final int width;
  final int height;
  final List<List<int>> rows;

  /// Transparent black outside the grid so callers can skip bounds checks.
  int at(int x, int y) {
    if (x < 0 || y < 0 || y >= rows.length) {
      return 0;
    }
    final List<int> row = rows[y];
    if (x >= row.length) {
      return 0;
    }
    return row[x];
  }
}

/// Result of an upload batch: what landed, what did not, and whether the browser
/// refused the write (in which case nothing was kept).
class ImageAddOutcome {
  const ImageAddOutcome({
    required this.added,
    required List<String> errors,
    required List<String> warnings,
    required this.quotaExceeded,
  }) : _literalErrors = errors,
       _literalWarnings = warnings,
       _localizedErrors = null,
       _localizedWarnings = null;

  ImageAddOutcome._localized({
    required this.added,
    required List<ImageLocalizedMessage> errors,
    required List<ImageLocalizedMessage> warnings,
    required this.quotaExceeded,
  }) : _literalErrors = null,
       _literalWarnings = null,
       _localizedErrors = errors,
       _localizedWarnings = warnings;

  static const ImageAddOutcome empty = ImageAddOutcome(
    added: <StoredImage>[],
    errors: <String>[],
    warnings: <String>[],
    quotaExceeded: false,
  );

  final List<StoredImage> added;
  final List<String>? _literalErrors;
  final List<String>? _literalWarnings;
  final List<ImageLocalizedMessage>? _localizedErrors;
  final List<ImageLocalizedMessage>? _localizedWarnings;
  final bool quotaExceeded;

  List<String> get errors {
    final List<ImageLocalizedMessage>? messages = _localizedErrors;
    if (messages == null) return _literalErrors!;
    return messages
        .map((ImageLocalizedMessage message) => message())
        .toList(growable: false);
  }

  List<String> get warnings {
    final List<ImageLocalizedMessage>? messages = _localizedWarnings;
    if (messages == null) return _literalWarnings!;
    return messages
        .map((ImageLocalizedMessage message) => message())
        .toList(growable: false);
  }

  bool get hasErrors =>
      _localizedErrors?.isNotEmpty ?? _literalErrors!.isNotEmpty;

  bool get hasWarnings =>
      _localizedWarnings?.isNotEmpty ?? _literalWarnings!.isNotEmpty;

  bool get isSuccess => added.isNotEmpty && !hasErrors && !quotaExceeded;
}
