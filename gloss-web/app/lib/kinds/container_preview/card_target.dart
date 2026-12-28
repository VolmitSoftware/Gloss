import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../logic/preview_sim.dart' show previewSimCategories;
import '../../logic/preview_sim_controls.dart';
import '../../session/watch.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';

/// The block or entity that the card is drawn over now.
String cardTargetName(EditorStore store) =>
    previewSimCategoryLabel(store.previewSim.category);

/// Which block or entity the card is drawn over: the one that Match names, or
/// another one.
class CardTarget extends StatelessWidget {
  const CardTarget(this.store, {super.key});

  final EditorStore store;

  @override
  Widget build(BuildContext context) => Watch<(String, String?)>(
    on: <Listenable>[store.previewSim, store],
    pick: () => (store.previewSim.category, store.previewSim.categoryOverride),
    builder: (BuildContext context, (String, String?) seen) {
      final (_, String? chosen) = seen;
      final String name = cardTargetName(store);
      return ArcaneDropdownMenu(
        trigger: Button.ghost(
          label: name,
          semanticLabel: huiText('Target: {name}', <String, Object?>{
            'name': name,
          }),
          size: ButtonSize.sm,
          icon: ArcaneIcon.chevronDown(size: IconSize.sm),
          iconPosition: ButtonIconPosition.trailing,
          truncate: true,
        ),
        items: <ArcaneMenuItem>[
          MenuItemRadio(
            group: 'target',
            value: '',
            label: huiText('Follow Match'),
            selected: chosen == null,
            onChanged: (String _) => store.previewSim.setCategory(null),
          ),
          const MenuItemSeparator(),
          for (final String each in previewSimCategories)
            MenuItemRadio(
              group: 'target',
              value: each,
              label: previewSimCategoryLabel(each),
              selected: each == chosen,
              onChanged: store.previewSim.setCategory,
            ),
        ],
      );
    },
  );
}
