import '../../model/model.dart';
import '../../state/editor_store.dart';

/// Puts copies of the components of Default into the look at [index], in the
/// place of what it has.
void copyDefaultComponents(EditorStore store, int index) => store.mutate(
  'change components',
  (HuiMenu menu) => menu.variants[index].components = <HuiComponent>[
    for (final HuiComponent component in menu.components) component.copy(),
  ],
);
