part of '../image_library.dart';

/// Bytes behind a `data:` URI, or null when it is not decodable.
Uint8List? decodeDataUriBytes(String dataUri) {
  final int comma = dataUri.indexOf(',');
  if (comma < 0) {
    return null;
  }
  final String meta = dataUri.substring(0, comma);
  final String payload = dataUri.substring(comma + 1);
  try {
    if (meta.contains(';base64')) {
      return base64Decode(payload);
    }
    return Uint8List.fromList(utf8.encode(Uri.decodeComponent(payload)));
  } catch (_) {
    return null;
  }
}

StoredPngData? decodeNormalizedPngData(String dataUri) {
  if (!dataUri.startsWith(huiNormalizedPngDataUriPrefix)) return null;
  final String payload = dataUri.substring(
    huiNormalizedPngDataUriPrefix.length,
  );
  final Uint8List bytes;
  try {
    bytes = base64Decode(payload);
  } catch (_) {
    return null;
  }
  if (base64Encode(bytes) != payload || bytes.length < 33) return null;
  const List<int> signature = <int>[137, 80, 78, 71, 13, 10, 26, 10];
  for (int index = 0; index < signature.length; index++) {
    if (bytes[index] != signature[index]) return null;
  }
  if (_pngUint32(bytes, 8) != 13 ||
      bytes[12] != 73 ||
      bytes[13] != 72 ||
      bytes[14] != 68 ||
      bytes[15] != 82) {
    return null;
  }
  if (!_hasValidPngChunks(bytes)) return null;
  final int width = _pngUint32(bytes, 16);
  final int height = _pngUint32(bytes, 20);
  if (width <= 0 ||
      height <= 0 ||
      width > huiMaxDecodedImageDimension ||
      height > huiMaxDecodedImageDimension ||
      width * height > huiMaxDecodedImagePixels) {
    return null;
  }
  return StoredPngData(bytes: bytes, width: width, height: height);
}

bool isValidStoredImageData(StoredImage image) {
  final StoredImageData? decoded = decodeSupportedImageData(image.dataUri);
  return decoded != null &&
      decoded.bytes.length <= huiMaxStoredImageBytes &&
      decoded.width == image.width &&
      decoded.height == image.height;
}

StoredImageData? decodeSupportedImageData(String dataUri) {
  final RegExpMatch? match = RegExp(
    r'^data:(image/(?:png|jpeg|gif|webp|bmp));base64,([A-Za-z0-9+/]*={0,2})$',
  ).firstMatch(dataUri);
  if (match == null) return null;
  final String mediaType = match.group(1)!;
  final Uint8List bytes;
  try {
    bytes = base64Decode(match.group(2)!);
  } catch (_) {
    return null;
  }
  if (base64Encode(bytes) != match.group(2) ||
      bytes.isEmpty ||
      bytes.length > huiMaxStoredImageBytes) {
    return null;
  }
  final ({int width, int height})? dimensions = switch (mediaType) {
    'image/png' => _pngDimensions(bytes),
    'image/jpeg' => _jpegDimensions(bytes),
    'image/gif' => _gifDimensions(bytes),
    'image/webp' => _webpDimensions(bytes),
    'image/bmp' => _bmpDimensions(bytes),
    _ => null,
  };
  if (dimensions == null ||
      dimensions.width <= 0 ||
      dimensions.height <= 0 ||
      dimensions.width * dimensions.height > huiMaxDecodedImagePixels) {
    return null;
  }
  return StoredImageData(
    bytes: bytes,
    width: dimensions.width,
    height: dimensions.height,
    mediaType: mediaType,
  );
}

({int width, int height})? _pngDimensions(Uint8List bytes) {
  final String dataUri = '$huiNormalizedPngDataUriPrefix${base64Encode(bytes)}';
  final StoredPngData? png = decodeNormalizedPngData(dataUri);
  return png == null ? null : (width: png.width, height: png.height);
}

({int width, int height})? _gifDimensions(Uint8List bytes) {
  if (bytes.length < 10) return null;
  final String header = ascii.decode(bytes.sublist(0, 6), allowInvalid: true);
  if (header != 'GIF87a' && header != 'GIF89a') return null;
  return (
    width: bytes[6] | (bytes[7] << 8),
    height: bytes[8] | (bytes[9] << 8),
  );
}

({int width, int height})? _bmpDimensions(Uint8List bytes) {
  if (bytes.length < 26 || bytes[0] != 0x42 || bytes[1] != 0x4d) return null;
  final int headerSize = _littleUint32(bytes, 14);
  if (headerSize == 12) {
    return (
      width: bytes[18] | (bytes[19] << 8),
      height: bytes[20] | (bytes[21] << 8),
    );
  }
  if (headerSize < 40 || bytes.length < 26) return null;
  final int width = _signedLittleInt32(bytes, 18).abs();
  final int height = _signedLittleInt32(bytes, 22).abs();
  return (width: width, height: height);
}

({int width, int height})? _jpegDimensions(Uint8List bytes) {
  if (bytes.length < 4 || bytes[0] != 0xff || bytes[1] != 0xd8) return null;
  int offset = 2;
  while (offset + 4 <= bytes.length) {
    while (offset < bytes.length && bytes[offset] == 0xff) {
      offset++;
    }
    if (offset >= bytes.length) return null;
    final int marker = bytes[offset++];
    if (marker == 0xd9 || marker == 0xda) return null;
    if (marker == 0x01 || (marker >= 0xd0 && marker <= 0xd7)) continue;
    if (offset + 2 > bytes.length) return null;
    final int length = (bytes[offset] << 8) | bytes[offset + 1];
    if (length < 2 || offset + length > bytes.length) return null;
    if (_jpegSofMarkers.contains(marker)) {
      if (length < 7) return null;
      return (
        width: (bytes[offset + 5] << 8) | bytes[offset + 6],
        height: (bytes[offset + 3] << 8) | bytes[offset + 4],
      );
    }
    offset += length;
  }
  return null;
}

({int width, int height})? _webpDimensions(Uint8List bytes) {
  if (bytes.length < 30 ||
      ascii.decode(bytes.sublist(0, 4), allowInvalid: true) != 'RIFF' ||
      ascii.decode(bytes.sublist(8, 12), allowInvalid: true) != 'WEBP') {
    return null;
  }
  final String chunk = ascii.decode(bytes.sublist(12, 16), allowInvalid: true);
  if (chunk == 'VP8X') {
    return (
      width: 1 + bytes[24] + (bytes[25] << 8) + (bytes[26] << 16),
      height: 1 + bytes[27] + (bytes[28] << 8) + (bytes[29] << 16),
    );
  }
  if (chunk == 'VP8L' && bytes.length >= 25 && bytes[20] == 0x2f) {
    final int bits = _littleUint32(bytes, 21);
    return (width: (bits & 0x3fff) + 1, height: ((bits >> 14) & 0x3fff) + 1);
  }
  if (chunk == 'VP8 ' &&
      bytes.length >= 30 &&
      bytes[23] == 0x9d &&
      bytes[24] == 0x01 &&
      bytes[25] == 0x2a) {
    return (
      width: (bytes[26] | (bytes[27] << 8)) & 0x3fff,
      height: (bytes[28] | (bytes[29] << 8)) & 0x3fff,
    );
  }
  return null;
}

int _littleUint32(Uint8List bytes, int offset) =>
    bytes[offset] |
    (bytes[offset + 1] << 8) |
    (bytes[offset + 2] << 16) |
    (bytes[offset + 3] << 24);

int _signedLittleInt32(Uint8List bytes, int offset) {
  final int value = _littleUint32(bytes, offset);
  return value >= 0x80000000 ? value - 0x100000000 : value;
}

const Set<int> _jpegSofMarkers = <int>{
  0xc0,
  0xc1,
  0xc2,
  0xc3,
  0xc5,
  0xc6,
  0xc7,
  0xc9,
  0xca,
  0xcb,
  0xcd,
  0xce,
  0xcf,
};

int _pngUint32(Uint8List bytes, int offset) =>
    (bytes[offset] << 24) |
    (bytes[offset + 1] << 16) |
    (bytes[offset + 2] << 8) |
    bytes[offset + 3];

bool _hasValidPngChunks(Uint8List bytes) {
  int offset = 8;
  bool sawHeader = false;
  bool sawImageData = false;
  while (offset + 12 <= bytes.length) {
    final int length = _pngUint32(bytes, offset);
    final int typeOffset = offset + 4;
    final int dataEnd = typeOffset + 4 + length;
    final int chunkEnd = dataEnd + 4;
    if (dataEnd < typeOffset || chunkEnd > bytes.length) return false;
    final int expectedCrc = _pngUint32(bytes, dataEnd);
    final int actualCrc = getCrc32(bytes.sublist(typeOffset, dataEnd));
    if (actualCrc != expectedCrc) return false;
    final String type = String.fromCharCodes(
      bytes.sublist(typeOffset, typeOffset + 4),
    );
    if (!sawHeader) {
      if (type != 'IHDR' || length != 13) return false;
      sawHeader = true;
    } else if (type == 'IHDR') {
      return false;
    }
    if (type == 'IDAT') sawImageData = true;
    if (type == 'IEND') {
      return length == 0 && sawImageData && chunkEnd == bytes.length;
    }
    offset = chunkEnd;
  }
  return false;
}
