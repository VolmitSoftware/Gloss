part of '../editor_store.dart';

/// What a text of Code is: the [model] of a document, or [why] it is none.
final class _Typed {
  const _Typed(this.model) : why = null;
  const _Typed.refused(this.why) : model = null;
  _Typed.words(String english)
    : this.refused(UnreadReason(() => huiText(english)));

  final Object? model;
  final UnreadReason? why;
}

/// The file as it was typed in Code.
extension StoreCode on EditorStore {
  String? get codeError => _codeError?.call();

  /// The text that could not be read is gone.
  void clearCodeError() {
    if (_codeError == null) return;
    _codeError = null;
    _notify();
  }

  /// Why [applyCode] would refuse [text], or null.
  UnreadReason? refusalOf(String text) => _typed(text).why;

  /// Makes [text] the document. Returns false and says why in [codeError]
  /// when it cannot be, so that nobody loses what they typed.
  bool applyCode(String text) {
    final _Typed typed = _typed(text);
    _codeError = switch (typed.why) {
      final UnreadReason why => () => why.message,
      null => null,
    };
    final Object? model = typed.model;
    if (model == null) {
      _notify();
      return false;
    }
    if (model is RuntimePanelDefinition) {
      return updatePanel(
        panelDoc!.copyWith(
          runtimeBoardId: model.id,
          runtimeBoard: model.toJson(),
        ),
        coalesce: false,
      );
    }
    final String before = _snapshot();
    if (text == before) {
      _notify();
      return true;
    }
    _installModel(model);
    _resetAuthoredSource(text);
    _pruneSelection();
    _prunePreviewSelection();
    _pushUndo('change code', before);
    _afterChange();
    return true;
  }

  /// The decoders are lenient: a menu read as a container preview is an empty
  /// preview. So a text that has not the shape of its kind is refused before
  /// one of them sees it.
  _Typed _typed(String text) {
    if (_presetFailure != null) {
      return _Typed.words(
        'Fix the preset catalog and reopen this document before editing.',
      );
    }
    return isPanelDoc
        ? _typedPanel(panelDoc?.runtimeBoard, text)
        : _typedAs(_docType, _activePresets, text);
  }

  static _Typed _typedAs(
    DocumentTypeAdapter type,
    DocumentPresets presets,
    String text,
  ) {
    final bool isPreview = type == DocumentTypes.containerPreview;
    String whole = text;
    Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException catch (error) {
      return _Typed.refused(UnreadReason.of(error, text));
    }
    if (decoded is Map) {
      try {
        whole = presets.resolve(type.syncWireKind, text);
        decoded = jsonDecode(whole);
      } on FormatException catch (error) {
        return _Typed.refused(_presetsUnread(error));
      }
    }
    if (isPreview && !looksLikePreviewDoc(decoded)) {
      return _Typed.words(
        'That is not a container-preview document: it needs an "elements" '
        'list and no "components".',
      );
    }
    if (type is GlossDocumentTypeAdapter && !type.looksLike(decoded)) {
      return _Typed.words(type.codeShapeError);
    }
    try {
      return _Typed(switch (type) {
        final GlossDocumentTypeAdapter gloss => gloss.decodeDoc(whole),
        _ when isPreview => HuiPreviewDoc.fromJson(decoded),
        _ => decodeHuiMenu(whole),
      });
    } on HuiFormatException catch (error) {
      return _Typed.refused(UnreadReason.of(error, text));
    } catch (_) {
      return _Typed.refused(
        UnreadReason(
          () => huiText(
            'That is not a valid {document} document.',
            <String, Object?>{'document': type.noun},
          ),
        ),
      );
    }
  }

  static UnreadReason _presetsUnread(FormatException error) => UnreadReason(
    () => huiText(
      'Could not resolve document presets: {message}',
      <String, Object?>{'message': error.message},
    ),
  );

  _Typed _typedPanel(Map<String, dynamic>? board, String text) {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException catch (error) {
      return _Typed.refused(UnreadReason.of(error, text));
    }
    final RuntimePanelDefinition definition;
    try {
      if (board == null || decoded is! Map<String, Object?>) {
        throw const FormatException('board definition must be an object.');
      }
      definition = RuntimePanelDefinition.fromJson(decoded);
    } on FormatException catch (error) {
      return _Typed.refused(UnreadReason(() => error.message));
    }
    final String? problem = _panelProblem(board, decoded);
    return problem == null
        ? _Typed(definition)
        : _Typed.refused(UnreadReason(() => problem));
  }
}
