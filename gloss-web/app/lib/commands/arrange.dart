import '../config/editing.dart';
import '../l10n/hui_localizations.dart';
import '../logic/canvas_scene.dart';
import '../logic/gloss_text.dart' show GlossTextExpressionSamples;
import '../logic/multi_select.dart';
import '../model/hui_component.dart';
import '../model/vec3.dart';
import '../session/messages.dart';
import '../state/editor_store.dart';

/// What can be done with the selected components of a menu.
///
/// The canvas, its menu, Contents, the keys and Search share these, so each
/// has one undo name and one answer.
final class Arrange {
  Arrange(
    this.store,
    this.messages, {
    this.samples = GlossTextExpressionSamples.new,
  });

  final EditorStore store;
  final Messages messages;

  /// What the sample puts into the texts, which are as wide as that.
  final GlossTextExpressionSamples Function() samples;

  final McTextCache _texts = McTextCache();
  final ImageCharCache _characters = ImageCharCache();

  /// In the order of the document. The order somebody pressed them in is no
  /// property of the layout.
  List<String> get ids => <String>[
    for (final HuiComponent component in store.selectedComponents) component.id,
  ];

  void duplicate() {
    final List<String> selected = ids;
    if (selected.isEmpty) return;
    if (selected.length == 1) {
      store.duplicateComponent(selected.first);
      return;
    }
    // Several copies land on their originals, which looks as if nothing had
    // happened.
    final List<String> created = store.duplicateSelection();
    if (created.isEmpty) return;
    messages.done(
      huiPlural(
        'toast.duplicated_components',
        created.length,
        oneEnglish: 'Duplicated {count} component on top of the original.',
        otherEnglish: 'Duplicated {count} components on top of the originals.',
      ),
      slot: 'arrange',
    );
  }

  void delete() {
    final List<String> selected = ids;
    if (selected.isEmpty) return;
    store.deleteComponents(selected);
    messages.undoStep(
      selected.length == 1
          ? huiText('Deleted {id}.', <String, Object?>{'id': selected.first})
          : huiPlural(
              'toast.deleted_components',
              selected.length,
              oneEnglish: 'Deleted {count} component.',
              otherEnglish: 'Deleted {count} components.',
            ),
      store,
    );
  }

  /// Moves the selection by blocks. The first component snaps to the grid and
  /// the others keep their distance to it.
  void nudge(double dx, double dy) {
    final HuiComponent? lead = store.selected;
    if (lead == null) return;
    if (store.selectionIds.length == 1) {
      store.moveComponent(lead.id, Vec3(dx, dy, 0));
      return;
    }
    final double stepX = dx == 0
        ? 0
        : store.snapValue(lead.offset.x + dx) - lead.offset.x;
    final double stepY = dy == 0
        ? 0
        : store.snapValue(lead.offset.y + dy) - lead.offset.y;
    if (stepX == 0 && stepY == 0) return;
    final Map<String, Vec3> offsets = <String, Vec3>{
      for (final HuiComponent component in store.selectedComponents)
        component.id: Vec3(
          _round(component.offset.x + stepX),
          _round(component.offset.y + stepY),
          component.offset.z,
        ),
    };
    store.setOffsets('nudge ${offsets.length} components', offsets);
  }

  bool get canAlign => store.selectionIds.length >= 2;

  void align(HuiAlign align) {
    if (!canAlign) return;
    final Map<String, Vec3> offsets = alignOffsets(
      scene: _scene(),
      ids: ids,
      align: align,
    );
    if (offsets.isEmpty) return;
    store.setOffsets(switch (align) {
      HuiAlign.left => 'align left',
      HuiAlign.centerX => 'align centered',
      HuiAlign.right => 'align right',
      HuiAlign.top => 'align top',
      HuiAlign.middleY => 'align middle',
      HuiAlign.bottom => 'align bottom',
    }, offsets);
  }

  bool get canDistribute => store.selectionIds.length >= 3;

  /// The same gap between all of them. The outer two stay.
  void distribute(HuiAxis axis) {
    if (!canDistribute) return;
    final Map<String, Vec3> offsets = distributeOffsets(
      scene: _scene(),
      ids: ids,
      axis: axis,
    );
    if (offsets.isEmpty) return;
    store.setOffsets(
      axis == HuiAxis.horizontal
          ? 'distribute horizontally'
          : 'distribute vertically',
      offsets,
    );
  }

  void restack(HuiZOrder order) {
    final Set<String> selected = store.selectionIds;
    if (selected.isEmpty) return;
    final Map<String, Vec3> offsets = zOrderOffsets(
      items: _scene().items,
      ids: selected,
      op: order,
      step: huiDepthStep,
    );
    if (offsets.isEmpty) {
      messages.note(
        selected.length >= store.lookComponents.length
            ? huiText(
                'Every component is selected, so there is nothing to move past.',
              )
            : huiText('Nothing to restack'),
        slot: 'arrange',
      );
      return;
    }
    store.setOffsets(switch (order) {
      HuiZOrder.forward => 'bring forward',
      HuiZOrder.backward => 'send back',
      HuiZOrder.toFront => 'bring to front',
      HuiZOrder.toBack => 'send to back',
    }, offsets);
  }

  /// Nearer to the player with a negative step, deeper with another.
  void shiftDepth(double dz) {
    final Map<String, Vec3> offsets = <String, Vec3>{
      for (final HuiComponent component in store.selectedComponents)
        component.id: Vec3(
          component.offset.x,
          component.offset.y,
          _round(component.offset.z + dz),
        ),
    };
    if (offsets.isEmpty) return;
    store.setOffsets(
      offsets.length == 1
          ? 'depth ${offsets.keys.first}'
          : 'depth ${offsets.length} components',
      offsets,
    );
  }

  /// The scale the canvas shows, so that the edges meet which can be seen.
  CanvasScene _scene() => buildCanvasScene(
    menu: store.menu,
    components: store.lookComponents,
    uiScale: store.previewUiScale,
    trueRender: store.trueRender,
    togglePreview: store.togglePreviewFor,
    textCache: _texts,
    images: store.images,
    catalogs: store.catalogs,
    charCache: _characters,
    animations: store.workspaceAnimations,
    emoji: store.workspaceEmoji,
    expressionSamples: samples(),
  );

  static double _round(double value) =>
      !value.isFinite ? 0 : (value * 10000).roundToDouble() / 10000;
}

String alignLabel(HuiAlign align) => switch (align) {
  HuiAlign.left => huiText('Align left edges'),
  HuiAlign.centerX => huiText('Align horizontal centers'),
  HuiAlign.right => huiText('Align right edges'),
  HuiAlign.top => huiText('Align top edges'),
  HuiAlign.middleY => huiText('Align vertical centers'),
  HuiAlign.bottom => huiText('Align bottom edges'),
};

String restackLabel(HuiZOrder order) => switch (order) {
  HuiZOrder.forward => huiText('Bring forward'),
  HuiZOrder.backward => huiText('Send backward'),
  HuiZOrder.toFront => huiText('Bring to front'),
  HuiZOrder.toBack => huiText('Send to back'),
};

/// What Contents, "+" and Search call a component type.
String componentTypeLabel(String type) => switch (type) {
  'button' => huiText('Button'),
  'decoration' => huiText('Decoration'),
  'toggle' => huiText('Toggle'),
  'list' => huiText('List'),
  'slider' => huiText('Slider'),
  'field' => huiText('Text field'),
  'tabs' => huiText('Tabs'),
  _ => type,
};
