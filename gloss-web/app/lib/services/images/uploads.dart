part of '../image_library.dart';

/// Pictures that somebody picked, fitted to what the game shows.
extension ImageUploads on ImageLibrary {
  /// Decodes each file, normalizes it to PNG, and persists the batch in one
  /// write.
  Future<ImageAddOutcome> addFromFiles(
    List<PageFile> files, {
    bool replaceExisting = true,
  }) async {
    if (files.isEmpty) {
      return ImageAddOutcome.empty;
    }
    final List<StoredImage> candidates = <StoredImage>[];
    final List<ImageLocalizedMessage> errors = <ImageLocalizedMessage>[];
    final List<ImageLocalizedMessage> warnings = <ImageLocalizedMessage>[];
    for (final PageFile file in files) {
      final DecodedImageBatch? decoded = await codec.decode(file);
      if (decoded == null || decoded.frames.isEmpty) {
        errors.add(
          () => huiText('"{name}" is not an image.', <String, Object?>{
            'name': file.name,
          }),
        );
        continue;
      }
      final String decodedName = decoded.name;
      final bool animated = decoded.totalFrames > 1;
      final List<StoredImage> fileCandidates = <StoredImage>[];
      ImageLocalizedMessage? fileError;
      bool resized = false;
      int originalWidth = 0;
      int originalHeight = 0;
      int resizedWidth = 0;
      int resizedHeight = 0;
      for (int index = 0; index < decoded.frames.length; index++) {
        final DecodedImageFile frame = decoded.frames[index];
        final NormalizedImageData? normalized = normalizeUploadedPng(
          frame.dataUri,
        );
        if (normalized == null) {
          fileError = () => huiText(
            '"{name}" could not be normalized as a PNG.',
            <String, Object?>{'name': decodedName},
          );
          break;
        }
        if (frame.width != normalized.width ||
            frame.height != normalized.height) {
          resized = true;
          originalWidth = frame.width;
          originalHeight = frame.height;
          resizedWidth = normalized.width;
          resizedHeight = normalized.height;
        }
        final int bytes = decodeDataUriBytes(normalized.dataUri)?.length ?? 0;
        String path = animated
            ? animationFrameImagePath(decodedName, index)
            : _withPngExtension(sanitizeImagePath(decodedName));
        if (bytes > huiMaxStoredImageBytes) {
          final String oversizedPath = path;
          final int size = (bytes / 1024).round();
          fileError = () => huiText(
            '"{path}" is {size} KB after conversion; the limit is {limit} KB. Scale it down before uploading.',
            <String, Object?>{
              'path': oversizedPath,
              'size': size,
              'limit': huiMaxStoredImageBytes ~/ 1024,
            },
          );
          break;
        }
        if (!replaceExisting &&
            (_paths.contains(path) ||
                candidates.any((StoredImage image) => image.path == path) ||
                fileCandidates.any(
                  (StoredImage image) => image.path == path,
                ))) {
          path = _uniquePath(path, <StoredImage>[
            ...candidates,
            ...fileCandidates,
          ]);
        }
        fileCandidates.add(
          StoredImage(
            path: path,
            dataUri: normalized.dataUri,
            width: normalized.width,
            height: normalized.height,
          ),
        );
      }
      if (fileError != null) {
        errors.add(fileError);
        continue;
      }
      if (fileCandidates.any((StoredImage image) => image.isOversized)) {
        final StoredImage image = fileCandidates.firstWhere(
          (StoredImage candidate) => candidate.isOversized,
        );
        warnings.add(
          () => huiText(
            '"{name}" is {width}x{height}. Gloss renders one text display per row and one character per pixel; keep images at or under {maximum}x{maximum}.',
            <String, Object?>{
              'name': decodedName,
              'width': image.width,
              'height': image.height,
              'maximum': menuImageMost,
            },
          ),
        );
      }
      if (resized) {
        warnings.add(
          () => huiText(
            'Resized "{name}" from {originalWidth}x{originalHeight} to {width}x{height} for Gloss.',
            <String, Object?>{
              'name': decodedName,
              'originalWidth': originalWidth,
              'originalHeight': originalHeight,
              'width': resizedWidth,
              'height': resizedHeight,
            },
          ),
        );
      }
      if (animated) {
        final int expandedFrameCount = decoded.frames.length;
        final int omittedFrameCount = decoded.totalFrames - expandedFrameCount;
        warnings.add(
          () => omittedFrameCount > 0
              ? huiPlural(
                  'image.animation_expanded_omitted.count',
                  expandedFrameCount,
                  oneEnglish: 'Expanded "{name}" into {count} PNG frame. Omitted frame count: {omitted}. The import limit is {limit} frames.',
                  otherEnglish: 'Expanded "{name}" into {count} PNG frames. Omitted frame count: {omitted}. The import limit is {limit} frames.',
                  arguments: <String, Object?>{
                    'name': decodedName,
                    'omitted': omittedFrameCount,
                    'limit': huiMaxImportedAnimationFrames,
                  },
                )
              : huiPlural(
                  'image.animation_expanded.count',
                  expandedFrameCount,
                  oneEnglish: 'Expanded "{name}" into {count} PNG frame for an animatedTextImage icon.',
                  otherEnglish: 'Expanded "{name}" into {count} PNG frames for an animatedTextImage icon.',
                  arguments: <String, Object?>{'name': decodedName},
                ),
        );
      }
      for (final StoredImage image in fileCandidates) {
        candidates.removeWhere(
          (StoredImage candidate) => candidate.path == image.path,
        );
        candidates.add(image);
      }
    }
    if (candidates.isEmpty) {
      return ImageAddOutcome._localized(
        added: const <StoredImage>[],
        errors: errors,
        warnings: warnings,
        quotaExceeded: false,
      );
    }
    final bool stored = _commit(() {
      for (final StoredImage image in candidates) {
        final int index = _images.indexWhere(
          (StoredImage e) => e.path == image.path,
        );
        if (index >= 0) {
          _images[index] = image;
        } else {
          _images.add(image);
        }
      }
    });
    if (!stored) {
      return ImageAddOutcome._localized(
        added: const <StoredImage>[],
        errors: <ImageLocalizedMessage>[...errors, _quotaMessage],
        warnings: warnings,
        quotaExceeded: true,
      );
    }
    return ImageAddOutcome._localized(
      added: candidates,
      errors: errors,
      warnings: warnings,
      quotaExceeded: false,
    );
  }

  /// Adds MOTD server icons. Unlike [addFromFiles], which fits a text image
  /// into the 16x16 glyph budget, this keeps the file's own pixels: the
  /// server list sends the icon as a picture, and `FaviconCache` refuses
  /// anything that is not exactly [huiFaviconImageDimension] square
  /// (`FaviconCache.java:67-71`). A file of any other size is refused here,
  /// named and measured, rather than silently resized into bytes a ping would
  /// throw away.
  Future<ImageAddOutcome> addFaviconsFromFiles(
    List<PageFile> files, {
    bool replaceExisting = true,
  }) async {
    if (files.isEmpty) return ImageAddOutcome.empty;
    final List<StoredImage> candidates = <StoredImage>[];
    final List<ImageLocalizedMessage> errors = <ImageLocalizedMessage>[];
    for (final PageFile file in files) {
      final DecodedImageBatch? decoded = await codec.decode(file);
      if (decoded == null || decoded.frames.isEmpty) {
        errors.add(
          () => huiText('"{name}" is not an image.', <String, Object?>{
            'name': file.name,
          }),
        );
        continue;
      }
      final String decodedName = decoded.name;
      if (decoded.totalFrames != 1) {
        errors.add(
          () => huiText(
            '"{name}" is animated; a server icon must be a still image.',
            <String, Object?>{'name': decodedName},
          ),
        );
        continue;
      }
      final DecodedImageFile frame = decoded.frames.first;
      final ImageLocalizedMessage? refusal = faviconSizeRefusal(
        decodedName,
        frame.width,
        frame.height,
      );
      if (refusal != null) {
        errors.add(refusal);
        continue;
      }
      final NormalizedImageData? icon = normalizeUploadedFavicon(frame.dataUri);
      if (icon == null) {
        errors.add(
          () => huiText(
            '"{name}" could not be normalized as a PNG.',
            <String, Object?>{'name': decodedName},
          ),
        );
        continue;
      }
      String path = _withPngExtension(sanitizeImagePath(decodedName));
      if (!replaceExisting &&
          (_paths.contains(path) ||
              candidates.any((StoredImage image) => image.path == path))) {
        path = _uniquePath(path, candidates);
      }
      candidates.removeWhere((StoredImage candidate) => candidate.path == path);
      candidates.add(
        StoredImage(
          path: path,
          dataUri: icon.dataUri,
          width: icon.width,
          height: icon.height,
        ),
      );
    }
    if (candidates.isEmpty) {
      return ImageAddOutcome._localized(
        added: const <StoredImage>[],
        errors: errors,
        warnings: const <ImageLocalizedMessage>[],
        quotaExceeded: false,
      );
    }
    final bool stored = _commit(() {
      for (final StoredImage image in candidates) {
        final int index = _images.indexWhere(
          (StoredImage current) => current.path == image.path,
        );
        if (index >= 0) {
          _images[index] = image;
        } else {
          _images.add(image);
        }
      }
    });
    if (!stored) {
      return ImageAddOutcome._localized(
        added: const <StoredImage>[],
        errors: <ImageLocalizedMessage>[...errors, _quotaMessage],
        warnings: const <ImageLocalizedMessage>[],
        quotaExceeded: true,
      );
    }
    return ImageAddOutcome._localized(
      added: candidates,
      errors: errors,
      warnings: const <ImageLocalizedMessage>[],
      quotaExceeded: false,
    );
  }

  Future<ImageAddOutcome> addPlayerHeadsFromFiles(
    List<PageFile> files, {
    bool replaceExisting = true,
  }) async {
    if (files.isEmpty) return ImageAddOutcome.empty;
    final List<StoredImage> candidates = <StoredImage>[];
    final List<ImageLocalizedMessage> errors = <ImageLocalizedMessage>[];
    for (final PageFile file in files) {
      final DecodedImageBatch? decoded = await codec.decode(file);
      if (decoded == null || decoded.frames.isEmpty) {
        errors.add(
          () => huiText('"{name}" is not an image.', <String, Object?>{
            'name': file.name,
          }),
        );
        continue;
      }
      final String decodedName = decoded.name;
      if (decoded.totalFrames != 1) {
        errors.add(
          () => huiText(
            '"{name}" is animated; player skins must be still images.',
            <String, Object?>{'name': decodedName},
          ),
        );
        continue;
      }
      final NormalizedImageData? head = minecraftHeadFromSkinPng(
        decoded.frames.first.dataUri,
      );
      if (head == null) {
        errors.add(
          () => huiText(
            '"{name}" is not a valid 64x32, 64x64, or high-resolution Minecraft skin.',
            <String, Object?>{'name': decodedName},
          ),
        );
        continue;
      }
      String path = _playerHeadPath(decodedName);
      if (!replaceExisting &&
          (_paths.contains(path) ||
              candidates.any((StoredImage image) => image.path == path))) {
        path = _uniquePath(path, candidates);
      }
      candidates.removeWhere((StoredImage candidate) => candidate.path == path);
      candidates.add(
        StoredImage(
          path: path,
          dataUri: head.dataUri,
          width: head.width,
          height: head.height,
        ),
      );
    }
    if (candidates.isEmpty) {
      return ImageAddOutcome._localized(
        added: const <StoredImage>[],
        errors: errors,
        warnings: const <ImageLocalizedMessage>[],
        quotaExceeded: false,
      );
    }
    final bool stored = _commit(() {
      for (final StoredImage image in candidates) {
        final int index = _images.indexWhere(
          (StoredImage current) => current.path == image.path,
        );
        if (index >= 0) {
          _images[index] = image;
        } else {
          _images.add(image);
        }
      }
    });
    if (!stored) {
      return ImageAddOutcome._localized(
        added: const <StoredImage>[],
        errors: <ImageLocalizedMessage>[...errors, _quotaMessage],
        warnings: const <ImageLocalizedMessage>[],
        quotaExceeded: true,
      );
    }
    return ImageAddOutcome._localized(
      added: candidates,
      errors: errors,
      warnings: <ImageLocalizedMessage>[
        () => huiText(
          'Extracted each face and translucent hat layer as an 8x8 pixel image.',
        ),
      ],
      quotaExceeded: false,
    );
  }

  /// Stores the head composed from an already-fetched skin PNG.
  ///
  /// The skin bytes come from [PlayerSkinSource]; the head comes from the same
  /// [minecraftHeadFromSkinPng] the file importer uses, so a head fetched by
  /// name and a head imported from a downloaded skin are byte-identical. The
  /// result is an ordinary image asset at `heads/<name>-head.png` with no
  /// memory of where it came from.
  ///
  /// Nothing is written unless the skin composes and the browser accepts the
  /// write, so a rejected fetch leaves the workspace exactly as it was.
  ImageAddOutcome addPlayerHeadFromSkin({
    required String username,
    required String skinPngDataUri,
    bool replaceExisting = true,
  }) {
    final NormalizedImageData? head = minecraftHeadFromSkinPng(skinPngDataUri);
    if (head == null) {
      return ImageAddOutcome._localized(
        added: const <StoredImage>[],
        errors: <ImageLocalizedMessage>[
          () => huiText(
            'The skin returned for "{username}" is not a valid 64x32, 64x64, or high-resolution Minecraft skin.',
            <String, Object?>{'username': username},
          ),
        ],
        warnings: const <ImageLocalizedMessage>[],
        quotaExceeded: false,
      );
    }

    // Lowercased: Mojang treats usernames case-insensitively and so does the
    // plugin's cache key (PlayerHeadService.java:110), so "Notch" and "notch"
    // must land on one asset rather than two heads of the same person.
    String path = _playerHeadPath(username.toLowerCase());
    if (_validateImagePathMessage(path) != null) {
      return ImageAddOutcome._localized(
        added: const <StoredImage>[],
        errors: <ImageLocalizedMessage>[
          () => huiText(
            '"{username}" does not make a usable image path.',
            <String, Object?>{'username': username},
          ),
        ],
        warnings: const <ImageLocalizedMessage>[],
        quotaExceeded: false,
      );
    }
    if (!replaceExisting && _paths.contains(path)) {
      path = _uniquePath(path, const <StoredImage>[]);
    }

    final StoredImage stored = StoredImage(
      path: path,
      dataUri: head.dataUri,
      width: head.width,
      height: head.height,
    );
    final bool committed = _commit(() {
      final int index = _images.indexWhere(
        (StoredImage current) => current.path == path,
      );
      if (index >= 0) {
        _images[index] = stored;
      } else {
        _images.add(stored);
      }
    });
    if (!committed) {
      return ImageAddOutcome._localized(
        added: const <StoredImage>[],
        errors: <ImageLocalizedMessage>[_quotaMessage],
        warnings: const <ImageLocalizedMessage>[],
        quotaExceeded: true,
      );
    }
    return ImageAddOutcome._localized(
      added: <StoredImage>[stored],
      errors: const <ImageLocalizedMessage>[],
      warnings: const <ImageLocalizedMessage>[],
      quotaExceeded: false,
    );
  }
}
