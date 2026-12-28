import 'dart:async';
import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart';

import '../../commands/arrange.dart';
import '../../commands/commands.dart' show alignIcon;
import '../../config/defaults.dart';
import '../../frame/dialog_box.dart';
import '../../l10n/hui_localizations.dart';
import '../../logic/multi_select.dart';
import '../../logic/ui_scale_choices.dart';
import '../../model/model.dart';
import '../../property/part_menu.dart';
import '../../property/part_tree.dart';
import '../../property/rows/number_rows.dart';
import '../../services/image_library.dart' show StoredImage;
import '../../session/editor_session.dart';
import '../../session/editor_ui.dart';
import '../../state/editor_store.dart';
import 'depth_step.dart';

/// What a right press on a component offers, for all that are chosen.
List<ArcaneMenuItem> componentMenu(EditorSession session, EditorStore store) {
  final Arrange arrange = session.commands.arrange!;
  final PartTree? parts = session.parts;
  final OpenPart? open = parts?.find(session.ui.part);
  final bool locked = session.open!.locked;
  return <ArcaneMenuItem>[
    MenuItemAction(
      label: huiText('Properties'),
      icon: ArcaneIcon.slidersHorizontal(size: IconSize.sm),
      onSelect: () => session.editPart(session.ui.part),
    ),
    const MenuItemSeparator(),
    if (store.selectionIds.length < 2 && open != null)
      ...partMenu(parts!, open)
    else ...<ArcaneMenuItem>[
      if (!locked)
        MenuItemAction(
          label: huiText('Duplicate'),
          icon: ArcaneIcon.copy(size: IconSize.sm),
          onSelect: arrange.duplicate,
        ),
      MenuItemAction(
        label: huiText('Copy JSON'),
        icon: ArcaneIcon.clipboardCopy(size: IconSize.sm),
        onSelect: () => unawaited(
          session.copy(
            const JsonEncoder.withIndent('  ').convert(<Object?>[
              for (final HuiComponent component in store.selectedComponents)
                component.toJson(),
            ]),
            done: huiText('Copied the JSON'),
          ),
        ),
      ),
      if (!locked) ...<ArcaneMenuItem>[
        const MenuItemSeparator(),
        alignMenu(arrange),
        distributeMenu(arrange),
        const MenuItemSeparator(),
        ...depthItems(arrange),
        const MenuItemSeparator(),
        MenuItemAction(
          label: huiText('Delete'),
          icon: ArcaneIcon.trash2(size: IconSize.sm),
          destructive: true,
          onSelect: arrange.delete,
        ),
      ],
    ],
  ];
}

MenuItemSubmenu alignMenu(Arrange arrange) => MenuItemSubmenu(
  label: huiText('Align'),
  backLabel: huiText('Back'),
  icon: ArcaneIcon.alignStartVertical(size: IconSize.sm),
  children: <ArcaneMenuItem>[
    for (final HuiAlign align in HuiAlign.values)
      MenuItemAction(
        label: alignLabel(align),
        icon: alignIcon(align).call(size: IconSize.sm),
        disabled: !arrange.canAlign,
        onSelect: () => arrange.align(align),
      ),
  ],
);

MenuItemSubmenu distributeMenu(Arrange arrange) => MenuItemSubmenu(
  label: huiText('Distribute'),
  backLabel: huiText('Back'),
  icon: ArcaneIcon.alignHorizontalDistributeCenter(size: IconSize.sm),
  disabled: !arrange.canDistribute,
  children: <ArcaneMenuItem>[
    MenuItemAction(
      label: huiText('Distribute horizontally'),
      icon: ArcaneIcon.alignHorizontalDistributeCenter(size: IconSize.sm),
      onSelect: () => arrange.distribute(HuiAxis.horizontal),
    ),
    MenuItemAction(
      label: huiText('Distribute vertically'),
      icon: ArcaneIcon.alignVerticalDistributeCenter(size: IconSize.sm),
      onSelect: () => arrange.distribute(HuiAxis.vertical),
    ),
  ],
);

List<ArcaneMenuItem> depthItems(Arrange arrange) => <ArcaneMenuItem>[
  for (final DepthStep step in DepthStep.values)
    MenuItemAction(
      label: step.label.text,
      icon: step.icon(size: IconSize.sm),
      onSelect: () => step.run(arrange),
    ),
];

/// What a right press on free space adds there, and Select all.
List<ArcaneMenuItem> addHereMenu(
  EditorSession session,
  EditorStore store,
  Vec3 at,
) {
  final String? document = store.workspace.activeId;
  // A picture is picked in a dialog, and by then another document can be open.
  bool same() => store.workspace.activeId == document;
  void icon(HuiIcon icon) => store.addComponentData(
    HuiDecorationData(icon),
    offset: at,
    id: icon.type,
  );
  void picture() => session.dialogs.images(
    several: true,
    onUse: (List<StoredImage> images) {
      if (!same() || images.isEmpty) return;
      final List<String> paths = <String>[
        for (final StoredImage image in images) image.path,
      ];
      icon(
        paths.length == 1
            ? HuiTextImageIcon(paths.first)
            : HuiAnimatedImageIcon(paths, huiDefaultAnimationSpeed),
      );
    },
  );
  MenuItemAction entry(String label, IconData glyph, VoidCallback run) =>
      MenuItemAction(
        label: label,
        icon: glyph(size: IconSize.sm),
        onSelect: () {
          if (same()) run();
        },
      );
  final bool locked = session.open!.locked;
  return <ArcaneMenuItem>[
    if (!locked) ...<ArcaneMenuItem>[
      MenuItemLabel(label: huiText('Add here')),
      entry(
        huiText('Text decoration'),
        ArcaneIcon.typeIcon,
        () => icon(createDefaultIcon('text')),
      ),
      entry(huiText('Image or GIF'), ArcaneIcon.image, picture),
      entry(huiText('Pixelated player head'), ArcaneIcon.user, picture),
      entry(
        huiText('Living entity'),
        ArcaneIcon.pawPrint,
        () => icon(createDefaultIcon('entity')),
      ),
      entry(
        huiText('Item'),
        ArcaneIcon.gem,
        () => icon(createDefaultIcon('item')),
      ),
      entry(
        huiText('Block'),
        ArcaneIcon.box,
        () => icon(createDefaultIcon('block')),
      ),
      const MenuItemSeparator(),
      entry(
        huiText('Interactive button'),
        ArcaneIcon.mousePointerClick,
        () => store.addComponent('button', offset: at),
      ),
      entry(
        huiText('Conditional toggle'),
        ArcaneIcon.toggleLeft,
        () => store.addComponent('toggle', offset: at),
      ),
    ],
    if (!locked && store.lookComponents.isNotEmpty) const MenuItemSeparator(),
    if (store.lookComponents.isNotEmpty)
      entry(huiText('Select all'), ArcaneIcon.listChecks, store.selectAll),
  ];
}

// --- the View menu ----------------------------------------------------------------------

const List<double> _gridSizes = <double>[0.01, 0.05, 0.1, 0.25, 0.5, 1];

/// The entries of the View menu that are no switches.
List<ArcaneMenuItem> canvasViewItems(
  EditorSession session,
  EditorStore store,
) => <ArcaneMenuItem>[
  MenuItemSubmenu(
    label: huiText('Backdrop'),
    backLabel: huiText('Back'),
    icon: ArcaneIcon.image(size: IconSize.sm),
    children: <ArcaneMenuItem>[
      for (final (HuiBackdropMode mode, String label)
          in <(HuiBackdropMode, String)>[
            (HuiBackdropMode.sky, huiText('Sky')),
            (HuiBackdropMode.dark, huiText('Dark')),
            (HuiBackdropMode.checker, huiText('Checker')),
          ])
        MenuItemRadio(
          group: 'backdrop',
          value: mode.name,
          label: label,
          selected: store.backdrop == mode,
          onChanged: (String _) => store.backdrop = mode,
        ),
    ],
  ),
  _numbers(
    session,
    huiText('Grid size'),
    ArcaneIcon.grid3x3,
    <double>{..._gridSizes, store.gridSize}.toList()..sort(),
    () => store.gridSize,
    (double size) => store.gridSize = size,
    rule: const NumberRule(min: 0.01, max: 1, decimals: 2, step: 0.01),
  ),
  if (session.advanced) uiScaleMenu(session, store),
];

/// The scale of the preview, for the canvas and for Play.
MenuItemSubmenu uiScaleMenu(EditorSession session, EditorStore store) =>
    _numbers(
      session,
      huiText('Preview uiScale'),
      ArcaneIcon.scaling,
      uiScaleChoices(store.previewUiScale),
      () => store.previewUiScale,
      (double scale) => store.previewUiScale = scale,
      rule: const NumberRule(min: 0.25, max: 4, decimals: 2, step: 0.05),
    );

MenuItemSubmenu _numbers(
  EditorSession session,
  String title,
  IconData icon,
  List<double> choices,
  double Function() read,
  ValueChanged<double> write, {
  required NumberRule rule,
}) => MenuItemSubmenu(
  label: title,
  backLabel: huiText('Back'),
  icon: icon(size: IconSize.sm),
  children: <ArcaneMenuItem>[
    for (final double choice in choices)
      MenuItemRadio(
        group: title,
        value: '$choice',
        label: uiScaleLabel(choice),
        selected: choice == read(),
        onChanged: (String _) => write(choice),
      ),
    const MenuItemSeparator(),
    MenuItemAction(
      label: huiText('Other size'),
      onSelect: () => session.ui.open(
        EditorDialog(
          'stage-number',
          (void Function() close) => _NumberDialog(
            title: title,
            value: read(),
            rule: rule,
            onWrite: write,
            onDone: close,
          ),
        ),
      ),
    ),
  ],
);

/// One number, which counts while it is typed.
class _NumberDialog extends StatefulWidget {
  const _NumberDialog({
    required this.title,
    required this.value,
    required this.rule,
    required this.onWrite,
    required this.onDone,
  });

  final String title;
  final double value;
  final NumberRule rule;
  final ValueChanged<double> onWrite;
  final VoidCallback onDone;

  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  late double _value = widget.value;

  String? _write(double? next) {
    if (next == null) return null;
    setState(() => _value = next);
    widget.onWrite(next);
    return null;
  }

  @override
  Widget build(BuildContext context) => DialogBox(
    title: widget.title,
    width: 320,
    actions: <Widget>[Button(label: huiText('Done'), onPressed: widget.onDone)],
    child: NumberField(
      value: _value,
      rule: widget.rule,
      label: widget.title,
      onWrite: _write,
      // As wide as the dialog, which fills a phone.
      width: 640,
    ),
  );
}
