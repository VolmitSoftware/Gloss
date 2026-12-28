part of '../editor_store.dart';

/// What is selected on the stage and in Contents.
extension StoreSelection on EditorStore {
  // --- looks of a menu ------------------------------------------------------

  /// The look whose components are edited, null for the menu's own.
  String? get openLookId => _look?.id;

  HuiMenuVariant? get _look {
    final String? id = _lookId;
    if (id == null) return null;
    for (final HuiMenuVariant look in _menu.variants) {
      if (look.id == id) return look;
    }
    return null;
  }

  /// The components that the canvas, Contents and every function on
  /// components work with.
  List<HuiComponent> get lookComponents =>
      _look?.components ?? _menu.components;

  /// Opens the components of look [id], or the menu's own with null. Another
  /// look empties the selection, because an id means something else there.
  void openLook(String? id) {
    final String? before = openLookId;
    _lookId = id;
    if (openLookId == before) return;
    _selection.clear();
    _notify();
  }

  HuiComponent? _component(String id) {
    for (final HuiComponent component in lookComponents) {
      if (component.id == id) return component;
    }
    return null;
  }

  int _indexOf(String id) =>
      lookComponents.indexWhere((HuiComponent component) => component.id == id);

  // --- selection ------------------------------------------------------------

  /// Every selected id, oldest first.
  Set<String> get selectionIds => _selectionView;

  /// The primary: the most recently added member, or null when nothing is
  /// selected. Single-select call sites read this and keep their old meaning.
  String? get selectedId => _selection.isEmpty ? null : _selection.last;

  set selectedId(String? value) => select(value);

  HuiComponent? get selected {
    final String? id = selectedId;
    return id == null ? null : _component(id);
  }

  /// Document order, not selection order: align, distribute and duplicate all
  /// need the components laid out the way the file declares them.
  List<HuiComponent> get selectedComponents => <HuiComponent>[
    for (final HuiComponent component in lookComponents)
      if (_selection.contains(component.id)) component,
  ];

  bool isSelected(String id) => _selection.contains(id);

  /// Replaces the selection with [id]; null clears it. An unknown id is
  /// ignored, so a stale click can never wipe a good selection.
  void select(String? id) {
    if (id == null) {
      if (_selection.isEmpty) return;
      _selection.clear();
      _notify();
      return;
    }
    if (_component(id) == null) return;
    if (_selection.length == 1 && _selection.first == id) return;
    _selection
      ..clear()
      ..add(id);
    _notify();
  }

  /// Adds [id] and makes it the primary. Re-adding an existing member only
  /// re-primaries it, which is what clicking an already-selected component in
  /// a group has to do.
  void addToSelection(String id) {
    if (_component(id) == null) return;
    if (_selection.isNotEmpty && _selection.last == id) return;
    _selection
      ..remove(id)
      ..add(id);
    _notify();
  }

  void toggleInSelection(String id) {
    if (_selection.remove(id)) {
      _notify();
      return;
    }
    addToSelection(id);
  }

  /// Replaces the selection with [ids], dropping any the document does not
  /// have. [primary] moves that id to the end of the order when it survived.
  void selectMany(Iterable<String> ids, {String? primary}) {
    final Set<String> next = <String>{
      for (final String id in ids)
        if (_component(id) != null) id,
    };
    if (primary != null && next.remove(primary)) next.add(primary);
    if (_sameSelection(next)) return;
    _selection
      ..clear()
      ..addAll(next);
    _notify();
  }

  void selectAll() => selectMany(lookComponents.map((HuiComponent c) => c.id));

  /// Order matters as much as membership: the primary is positional.
  bool _sameSelection(Set<String> next) {
    if (next.length != _selection.length) return false;
    final Iterator<String> mine = _selection.iterator;
    final Iterator<String> theirs = next.iterator;
    while (mine.moveNext() && theirs.moveNext()) {
      if (mine.current != theirs.current) return false;
    }
    return true;
  }

  HuiPreviewElement? get previewSelectedElement {
    final int? index = _previewSelection;
    final HuiPreviewDoc? doc = _previewDoc;
    if (index == null || doc == null || index >= doc.elements.length) {
      return null;
    }
    return doc.elements[index];
  }

  /// Selects one element by index; null clears. An index the document does not
  /// have is ignored, the rule [select] applies to an unknown component id.
  void selectPreviewElement(int? index) {
    if (index != null) {
      final HuiPreviewDoc? doc = _previewDoc;
      if (doc == null || index < 0 || index >= doc.elements.length) return;
    }
    if (_previewSelection == index) return;
    _previewSelection = index;
    _notify();
  }

  /// Elements are addressed by position, so a step that shortened the list can
  /// leave the selection pointing past the end. Dropped rather than clamped:
  /// silently re-selecting a different element is worse than selecting none.
  ///
  /// This only catches the "now out of range" case. It cannot fix DRIFT — a
  /// selection that stays numerically in range but now names a different
  /// element because something was removed or moved earlier in the list —
  /// because [mutatePreview] runs this generically after every mutation and
  /// has no idea which index (if any) was removed or moved. [deletePreviewElement]
  /// and [reorderPreviewElement] compute the correct remapped index BEFORE
  /// calling [mutatePreview] and re-apply it with [selectPreviewElement]
  /// afterward, which is what actually keeps the selection glued to the
  /// element it named rather than to a numeric slot.
  void _prunePreviewSelection() {
    final int? index = _previewSelection;
    if (index == null) return;
    final HuiPreviewDoc? doc = _previewDoc;
    if (doc != null && index < doc.elements.length) return;
    _previewSelection = null;
  }
}
