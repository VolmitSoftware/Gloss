part of '../image_library.dart';

/// Applies Gloss's path rules without rejecting the input: backslashes become
/// forward slashes, `..`/`.`/empty segments and `:` are dropped, leading slashes
/// are removed.
String sanitizeImagePath(String raw) {
  final String normalized = raw
      .replaceAll('\\', '/')
      .replaceAll(':', '')
      .trim();
  final List<String> segments = <String>[];
  for (final String segment in normalized.split('/')) {
    final String trimmed = segment.trim();
    if (trimmed.isEmpty || trimmed == '.' || trimmed == '..') {
      continue;
    }
    segments.add(trimmed);
  }
  String path = segments.join('/');
  if (path.isEmpty) {
    path = 'image.png';
  }
  if (path.length > huiMaxImagePathLength) {
    final int dot = path.lastIndexOf('.');
    final String extension = dot > 0 && path.length - dot <= 8
        ? path.substring(dot)
        : '';
    path =
        path.substring(0, huiMaxImagePathLength - extension.length) + extension;
  }
  return path;
}

/// Null when [path] is a legal Gloss image path, otherwise the reason.
String? validateImagePath(String path) {
  return _validateImagePathMessage(path)?.call();
}

ImageLocalizedMessage? _validateImagePathMessage(String path) {
  if (path.trim().isEmpty) {
    return () => huiText('Image path must not be empty.');
  }
  if (path.length > huiMaxImagePathLength) {
    return () => huiText(
      'Image path must be at most {count} characters.',
      <String, Object?>{'count': huiMaxImagePathLength},
    );
  }
  if (path.startsWith('/')) {
    return () => huiText(
      'Image path must be relative to plugins/Gloss/images (no leading slash).',
    );
  }
  if (path.contains('\\')) {
    return () => huiText('Image path must use forward slashes.');
  }
  if (path.contains(':')) {
    return () => huiText('Image path must not contain ":".');
  }
  if (path.endsWith('/')) {
    return () => huiText('Image path must point at a file.');
  }
  for (final String segment in path.split('/')) {
    if (segment == '..') {
      return () => huiText('Image path must not contain "..".');
    }
    if (segment.trim().isEmpty) {
      return () => huiText('Image path must not contain empty segments.');
    }
  }
  return null;
}
