part of '../editor_store.dart';

/// The components of a menu.
extension StoreComponents on EditorStore {
  // --- component operations -------------------------------------------------

  /// Adds a component of [type] with sensible defaults at the first free slot
  /// and selects it. Returns the new id.
  String? addComponent(String type, {Vec3? offset, String? id}) {
    final String normalized = huiEditorComponentTypes.contains(type)
        ? type
        : 'decoration';
    return addComponentData(
      createDefaultComponentData(normalized),
      offset: offset,
      id: id ?? normalized,
    );
  }

  String? addComponentData(HuiComponentData data, {Vec3? offset, String? id}) {
    final String normalized = huiEditorComponentTypes.contains(data.type)
        ? data.type
        : 'decoration';
    final String newId = uniqueComponentId(id ?? normalized, _takenIds());
    final Vec3 place = offset ?? nextFreeOffset(lookComponents);
    _selection
      ..clear()
      ..add(newId);
    mutate('add $normalized', (HuiMenu menu) {
      lookComponents.add(HuiComponent(newId, place, data.copy()));
    });
    return newId;
  }

  /// Deep-copies [id] one slot below the original and selects the copy.
  String? duplicateComponent(String id) {
    final HuiComponent? source = _component(id);
    if (source == null) return null;
    final int index = _indexOf(id);
    final String newId = _duplicateId(source.id, _takenIds());
    final HuiComponent copy = source.copy()
      ..id = newId
      ..offset = Vec3(
        source.offset.x,
        _round(source.offset.y - huiPlacementStep),
        source.offset.z,
      );
    _selection
      ..clear()
      ..add(newId);
    mutate('duplicate $id', (HuiMenu menu) {
      lookComponents.insert(index + 1, copy);
    });
    return newId;
  }

  /// Deep-copies every selected component, inserting each copy directly after
  /// its source, and selects the copies. One undo step.
  ///
  /// Copies land exactly on their sources. The caller is usually an alt-drag
  /// that is about to move them, and a placement nudge would fight the gesture.
  List<String> duplicateSelection() {
    if (_selection.isEmpty) return const <String>[];
    final Set<String> taken = _takenIds();
    final List<String> created = <String>[];
    final List<HuiComponent> next = <HuiComponent>[];
    for (final HuiComponent component in lookComponents) {
      next.add(component);
      if (!_selection.contains(component.id)) continue;
      final String copyId = _duplicateId(component.id, taken);
      taken.add(copyId);
      created.add(copyId);
      next.add(component.copy()..id = copyId);
    }
    if (created.isEmpty) return const <String>[];
    _selection
      ..clear()
      ..addAll(created);
    mutate('duplicate selection', (HuiMenu menu) {
      lookComponents
        ..clear()
        ..addAll(next);
    });
    return created;
  }

  void deleteComponent(String id) {
    final int index = _indexOf(id);
    if (index < 0) return;
    mutate('delete $id', (HuiMenu menu) {
      // removeAt, never removeWhere: duplicate ids are legal and deleting one
      // row must never take its namesakes with it.
      lookComponents.removeAt(index);
    });
    // Namesakes keep the id addressable, so only a truly gone id is dropped.
    if (_component(id) != null) return;
    _togglePreviewState.remove(id);
    if (_selection.remove(id)) _notify();
  }

  /// Deletes one row per id in [ids], in a single undo step.
  ///
  /// Index-based for the same reason [deleteComponent] is: duplicate ids are
  /// legal in the document even though the runtime ignores later namesakes,
  /// and a selection is a set, so it can name a duplicated id exactly once. An
  /// id-keyed bulk delete therefore removed rows the user never selected —
  /// which is what the canvas used to do while the rail and the shell did not.
  ///
  /// Indices are resolved against the list as it stands and removed descending,
  /// because re-resolving each id after a removal reads a list that has already
  /// shifted.
  void deleteComponents(Iterable<String> ids) {
    final List<String> wanted = ids.toList(growable: false);
    if (wanted.isEmpty) return;
    if (wanted.length == 1) {
      deleteComponent(wanted.single);
      return;
    }

    final Set<int> doomed = <int>{};
    for (final String id in wanted) {
      for (int i = 0; i < lookComponents.length; i++) {
        // First index not already claimed, so a request naming one id twice
        // takes two rows rather than the same row twice.
        if (lookComponents[i].id == id && doomed.add(i)) break;
      }
    }
    if (doomed.isEmpty) return;

    final List<int> descending = doomed.toList()
      ..sort((int a, int b) => b.compareTo(a));
    mutate('delete ${descending.length} components', (HuiMenu menu) {
      for (final int index in descending) {
        lookComponents.removeAt(index);
      }
    });

    // Namesakes keep an id addressable, so only truly gone ids are dropped —
    // the rule [deleteComponent] applies one at a time.
    for (final String id in wanted) {
      if (_component(id) == null) _togglePreviewState.remove(id);
    }
    final int before = _selection.length;
    _pruneSelection();
    if (_selection.length != before) _notify();
  }

  /// Relative move (arrow-key nudge). Only the axes [delta] actually touches
  /// are snapped: an authored `z` of 0.13 must survive a vertical nudge, the
  /// same way it survives an xy drag on the canvas.
  void moveComponent(String id, Vec3 delta) {
    final HuiComponent? component = _component(id);
    if (component == null) return;
    _applyOffset(
      id,
      Vec3(
        delta.x == 0
            ? component.offset.x
            : snapValue(component.offset.x + delta.x),
        delta.y == 0
            ? component.offset.y
            : snapValue(component.offset.y + delta.y),
        delta.z == 0
            ? component.offset.z
            : snapValue(component.offset.z + delta.z),
      ),
    );
  }

  void setHitboxOffset(String id, Vec3 offset) {
    final HuiComponent? component = _component(id);
    if (component == null || component.data is HuiDecorationData) return;
    mutate('move $id hitbox', (HuiMenu menu) {
      final HuiComponent? edited = _component(id);
      final HuiComponentData? rawData = edited?.data;
      final HuiHitbox? existing = switch (rawData) {
        HuiButtonData(:final HuiHitbox? hitbox) => hitbox,
        HuiToggleData(:final HuiHitbox? hitbox) => hitbox,
        _ => null,
      };
      if (rawData == null || rawData is HuiDecorationData) return;
      final HuiHitbox hitbox = existing ?? HuiHitbox();
      hitbox.offset = offset.copy();
      final HuiHitbox? next = hitbox.isDefault ? null : hitbox;
      switch (rawData) {
        case HuiRuntimeComponentData():
          break;

        case HuiButtonData():
          rawData.hitbox = next;
        case HuiToggleData():
          rawData.hitbox = next;
        case HuiDecorationData():
          break;
      }
    });
  }

  void setHitboxAnchor(String id, HuiHitboxAnchor anchor) {
    final HuiComponent? component = _component(id);
    final HuiComponentData? rawData = component?.data;
    final HuiHitbox? currentHitbox = switch (rawData) {
      HuiButtonData(:final HuiHitbox? hitbox) => hitbox,
      HuiToggleData(:final HuiHitbox? hitbox) => hitbox,
      _ => null,
    };
    if (rawData == null || rawData is HuiDecorationData) return;
    final HuiHitboxAnchor currentAnchor =
        currentHitbox?.anchor ?? HuiHitboxAnchor.button;
    if (currentAnchor == anchor) return;
    final CanvasItem? current = _runtimeCanvasItem(_menu, id);
    mutate(
      anchor == HuiHitboxAnchor.button
          ? 'link $id hitbox'
          : 'detach $id hitbox',
      (HuiMenu menu) {
        final HuiComponent? edited = _component(id);
        final HuiComponentData? editedData = edited?.data;
        final HuiHitbox? existing = switch (editedData) {
          HuiButtonData(:final HuiHitbox? hitbox) => hitbox,
          HuiToggleData(:final HuiHitbox? hitbox) => hitbox,
          _ => null,
        };
        if (editedData == null || editedData is HuiDecorationData) return;
        final HuiHitbox hitbox = existing ?? HuiHitbox();
        hitbox
          ..anchor = anchor
          ..offset = Vec3.zero();
        switch (editedData) {
          case HuiRuntimeComponentData():
            break;

          case HuiButtonData():
            editedData.hitbox = hitbox;
          case HuiToggleData():
            editedData.hitbox = hitbox;
          case HuiDecorationData():
            break;
        }
        final CanvasItem? base = _runtimeCanvasItem(menu, id);
        if (current != null && base != null) {
          hitbox.offset = Vec3(
            _round(current.hitbox.x - base.hitbox.x),
            _round(current.hitbox.y - base.hitbox.y),
            _round(current.hitboxDepth - base.hitboxDepth),
          );
        }
        if (hitbox.isDefault) {
          switch (editedData) {
            case HuiRuntimeComponentData():
              break;

            case HuiButtonData():
              editedData.hitbox = null;
            case HuiToggleData():
              editedData.hitbox = null;
            case HuiDecorationData():
              break;
          }
        }
      },
    );
  }

  /// Moves several components in ONE undo step.
  ///
  /// Offsets are taken verbatim: a group drag snaps the component under the
  /// pointer and applies that snapped delta to the rest, so snapping here a
  /// second time would tear the group apart.
  void setOffsets(String label, Map<String, Vec3> offsets) {
    if (offsets.isEmpty) return;
    mutate(label, (HuiMenu menu) {
      for (final MapEntry<String, Vec3> entry in offsets.entries) {
        _component(entry.key)?.offset = entry.value.copy();
      }
    });
  }

  void _applyOffset(String id, Vec3 target) {
    final HuiComponent? component = _component(id);
    if (component == null || component.offset == target) return;
    mutate('move $id', (HuiMenu menu) {
      _component(id)?.offset = target;
    });
  }

  /// Inspector edits: mutate one component by id.
  void editComponent(
    String id,
    String label,
    void Function(HuiComponent component) fn,
  ) {
    if (_component(id) == null) return;
    mutate(label, (HuiMenu menu) {
      final HuiComponent? component = _component(id);
      if (component != null) fn(component);
    });
  }

  /// Renames a component and carries the selection and preview state across.
  bool renameComponent(String id, String nextId) {
    final HuiComponent? component = _component(id);
    if (component == null) return false;
    final String sanitized = sanitizeComponentId(nextId);
    if (sanitized == id) return true;
    final bool? preview = _togglePreviewState.remove(id);
    if (preview != null) _togglePreviewState[sanitized] = preview;
    // Remapped in place: the renamed component keeps its position in the
    // selection order, so the primary does not jump to it.
    if (_selection.contains(id)) {
      final List<String> remapped = <String>[
        for (final String selected in _selection)
          selected == id ? sanitized : selected,
      ];
      _selection
        ..clear()
        ..addAll(remapped);
    }
    mutate('rename $id', (HuiMenu menu) {
      _component(id)?.id = sanitized;
    });
    return true;
  }

  double snapValue(double value) {
    if (!value.isFinite) return 0;
    if (!_snapToGrid || _gridSize <= 0) return _round(value);
    return _round((value / _gridSize).roundToDouble() * _gridSize);
  }

  Vec3 snapVec(Vec3 value) =>
      Vec3(snapValue(value.x), snapValue(value.y), snapValue(value.z));
}
