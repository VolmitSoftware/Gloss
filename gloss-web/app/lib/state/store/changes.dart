part of '../editor_store.dart';

/// Changes of the open document that Undo takes back.
extension StoreChanges on EditorStore {
  /// The only write path into a menu document. A no-op while [isPreviewDoc] is
  /// true; that document is written through [mutatePreview].
  void mutate(String label, void Function(HuiMenu menu) fn) {
    if (!_menuWritable) return;
    final String before = _snapshot();
    final String beforeSemantic = encodeHuiMenu(_menu);
    final int countBefore = lookComponents.length;
    fn(_menu);
    final String afterSemantic = encodeHuiMenu(_menu);
    if (afterSemantic == beforeSemantic) {
      _notify();
      return;
    }
    // Adding or removing a component is a step in its own right, however fast
    // it follows the last one; field edits are not.
    _pushUndo(label, before, coalesce: countBefore == lookComponents.length);
    _afterChange();
  }

  /// Replaces the whole document in one undoable step. A no-op while
  /// [isPreviewDoc] is true; see [mutate].
  void replaceMenu(String label, HuiMenu next) {
    if (!_menuWritable) return;
    final String before = _snapshot();
    _menu = next;
    _pruneSelection();
    _pushUndo(label, before, coalesce: false);
    _afterChange();
  }

  // --- container-preview document -------------------------------------------

  /// The only write path into a container-preview document, and the exact twin
  /// of [mutate]: snapshot, run, compare, push one undo entry, revalidate,
  /// autosave, notify. A no-op while [isPreviewDoc] is false.
  ///
  /// The two paths are deliberately separate rather than one generic method
  /// over `Object`: the callbacks take different models, and a single entry
  /// point would have to be typed loosely enough that a menu edit could be
  /// handed a preview document at runtime.
  void mutatePreview(String label, void Function(HuiPreviewDoc doc) fn) {
    final HuiPreviewDoc? doc = _previewDoc;
    if (doc == null || _unreadText != null) return;
    final String before = _snapshot();
    final int countBefore = doc.elements.length;
    fn(doc);
    final String after = _snapshot();
    if (after == before) {
      _notify();
      return;
    }
    // Edited in place, so nothing assigned [_previewDoc] and the revision has
    // to be moved by hand — the counter is what every consumer memoizes on.
    _previewRevision++;
    // Same rule as [mutate]: adding or removing an element is its own step
    // however fast it follows the last one, a field edit is not.
    _pushUndo(label, before, coalesce: countBefore == doc.elements.length);
    _prunePreviewSelection();
    _afterChange();
  }

  /// Edits one element by index — the preview counterpart of [editComponent].
  /// An index the document does not have is ignored, so a stale pointer gesture
  /// can never write to the wrong element.
  void editPreviewElement(
    int index,
    String label,
    void Function(HuiPreviewElement element) fn,
  ) {
    final HuiPreviewDoc? doc = _previewDoc;
    if (doc == null || index < 0 || index >= doc.elements.length) return;
    mutatePreview(label, (HuiPreviewDoc edited) {
      if (index < edited.elements.length) fn(edited.elements[index]);
    });
  }

  /// Replaces the whole container-preview document in one undoable step.
  void replacePreviewDoc(String label, HuiPreviewDoc next) {
    if (!isPreviewDoc) return;
    final String before = _snapshot();
    _setPreviewDoc(next);
    _pushUndo(label, before, coalesce: false);
    _prunePreviewSelection();
    _afterChange();
  }

  // --- gloss documents ------------------------------------------------------

  /// Replaces the whole Gloss document in one undoable step.
  void replaceGlossDoc(String label, GlossDoc next) {
    if (!isGlossDoc) return;
    final String before = _snapshot();
    _setGlossDoc(next);
    _animationCache = null;
    _emojiCache = null;
    _namesCache = null;
    _glyphCache = null;
    _pushUndo(label, before, coalesce: false);
    _afterChange();
  }
}
