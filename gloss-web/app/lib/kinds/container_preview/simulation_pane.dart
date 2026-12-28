import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../frame/kit_words.dart';
import '../../l10n/hui_localizations.dart';
import '../../logic/preview_sim.dart';
import '../../logic/preview_sim_controls.dart';
import '../../property/property_context.dart';
import '../../property/rows/edit_field.dart';
import '../../property/rows/number_rows.dart';
import '../../session/editor_ui.dart';
import '../../session/watch.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';
import '../../value/catalog.dart';
import '../../value/name_field.dart';
import '../../value/name_source.dart';
import 'open_card.dart';

/// The block or entity under the card, which no editor has: its clock, its
/// values and what lies in it. Nothing in here goes into the document.
class SimulationPane extends StatelessWidget {
  const SimulationPane(this.context, {super.key});

  final PropertyContext context;

  @override
  Widget build(BuildContext context) {
    final EditorStore store = this.context.workspace.store;
    final EditorUi ui = this.context.session.ui;
    // The card itself may be out of sight, behind the tab Code.
    syncCard(store);
    final PreviewSimController controller = store.previewSim;
    return Watch<(String, int, bool, bool, bool, bool)>(
      on: <Listenable>[controller, ui, store],
      pick: () => (
        controller.category,
        controller.sim.inventorySize,
        _open(ui, 'clock', true),
        _open(ui, 'values', true),
        _open(ui, 'items', false),
        !controller.autoAnimated ||
            previewSimCategorySupportsSurge(controller.category),
      ),
      builder:
          (BuildContext context, (String, int, bool, bool, bool, bool) seen) {
            final (
              String category,
              int slots,
              bool clock,
              bool values,
              _,
              bool hasClock,
            ) = seen;
            return WorkScroll(
              child: Collection(
                children: <Widget>[
                  if (hasClock)
                    WorkGroup(
                      id: 'simulation-clock',
                      label: huiText('Clock'),
                      open: clock,
                      onToggle: (bool open) => ui.setGroup(_key('clock'), open),
                      builder: () => _Clock(controller, category),
                    ),
                  WorkGroup(
                    id: 'simulation-values',
                    label: huiText('Values'),
                    open: values,
                    onToggle: (bool open) => ui.setGroup(_key('values'), open),
                    tools: <Widget>[
                      _UnpinAll(controller),
                      IconButton(
                        icon: ArcaneIcon.rotateCcw(size: IconSize.sm),
                        size: ButtonSize.iconSm,
                        tooltip: huiText('Reset the simulated state'),
                        onPressed: controller.reset,
                      ),
                    ],
                    builder: () => WorkProperties(
                      children: <Widget>[
                        for (final PreviewSimVarControl each
                            in previewSimControlsFor(category))
                          _Value(
                            controller,
                            each,
                            key: ValueKey<String>('$category ${each.name}'),
                          ),
                      ],
                    ),
                  ),
                  if (previewSimCategorySupportsSlots(category) && slots > 0)
                    WorkGroup(
                      id: 'simulation-items',
                      label: huiText('Items'),
                      summary: huiPlural(
                        'preview.sample_slot_count',
                        slots,
                        oneEnglish: '{count} slot',
                        otherEnglish: '{count} slots',
                      ),
                      open: seen.$5,
                      onToggle: (bool open) => ui.setGroup(_key('items'), open),
                      builder: () => WorkProperties(
                        children: <Widget>[
                          for (int slot = 0; slot < slots; slot++)
                            _Item(
                              this.context,
                              slot,
                              key: ValueKey<String>('$category $slot'),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
    );
  }

  static String _key(String group) => 'simulation/$group';

  static bool _open(EditorUi ui, String group, bool open) =>
      ui.groupOpen(_key(group)) ?? open;
}

class _Clock extends StatelessWidget {
  const _Clock(this.controller, this.category);

  final PreviewSimController controller;
  final String category;

  @override
  Widget build(BuildContext context) => Watch<(bool, bool, bool, double)>(
    on: <Listenable>[controller],
    pick: () => (
      controller.forcePlay,
      controller.autoAnimated,
      controller.sim.surgeActive,
      controller.sim.surgeGain,
    ),
    builder: (BuildContext context, (bool, bool, bool, double) seen) {
      final (bool forced, bool moves, bool surge, double gain) = seen;
      return WorkProperties(
        children: <Widget>[
          if (!moves)
            WorkProperty(
              label: huiText('Tick a still card'),
              control: ToggleSwitch(
                label: '',
                ariaLabel: huiText('Tick a still card'),
                states: KitWords.onOff,
                value: forced,
                onChanged: controller.setForcePlay,
              ),
            ),
          if (previewSimCategorySupportsSurge(category)) ...<Widget>[
            WorkProperty(
              label: huiText('Speed-up active'),
              control: ToggleSwitch(
                label: '',
                ariaLabel: huiText('Speed-up active'),
                states: KitWords.onOff,
                value: surge,
                onChanged: controller.setSurge,
              ),
            ),
            if (surge)
              _Number(
                label: huiText('Speed-up gain'),
                id: 'simulation-gain',
                value: gain,
                rule: const NumberRule(min: 0, max: 30, step: .1, decimals: 1),
                onWrite: (double value) =>
                    controller.setSurge(true, gain: value),
              ),
          ],
        ],
      );
    },
  );
}

class _UnpinAll extends StatelessWidget {
  const _UnpinAll(this.controller);

  final PreviewSimController controller;

  @override
  Widget build(BuildContext context) => Watch<bool>(
    on: <Listenable>[controller],
    pick: () => controller.sim.overrides.isNotEmpty,
    builder: (BuildContext context, bool some) => some
        ? Button.ghost(
            label: huiText('Unpin all'),
            size: ButtonSize.sm,
            onPressed: () {
              for (final String name in controller.sim.overrides.keys.toList(
                growable: false,
              )) {
                controller.clearOverride(name);
              }
            },
          )
        : const SizedBox.shrink(),
  );
}

/// A value of the target. It follows the simulation until it is changed or
/// pinned.
class _Value extends StatelessWidget {
  const _Value(this.controller, this.control, {super.key});

  final PreviewSimController controller;
  final PreviewSimVarControl control;

  String get _id => 'simulation-${control.name.replaceAll('.', '-')}';

  Object get _now {
    final PreviewSim sim = controller.sim;
    return sim.overrides[control.name] ??
        sim.variable(control.name) ??
        switch (control.kind) {
          PreviewSimControlKind.number => 0.0,
          PreviewSimControlKind.boolean => false,
          PreviewSimControlKind.string => '',
        };
  }

  @override
  Widget build(BuildContext context) => Watch<(Object, bool)>(
    on: <Listenable>[controller],
    pick: () => (_now, controller.sim.overrides.containsKey(control.name)),
    builder: (BuildContext context, (Object, bool) seen) {
      final (Object value, bool pinned) = seen;
      final String label = previewSimVarLabel(control.name);
      final List<Widget> tools = <Widget>[
        IconButton(
          icon: (pinned ? ArcaneIcon.pinOff : ArcaneIcon.pin)(
            size: IconSize.sm,
          ),
          size: ButtonSize.iconSm,
          tooltip: pinned
              ? huiText('Unpin {previewSimVarLabel}', <String, Object?>{
                  'previewSimVarLabel': label,
                })
              : huiText('Pin {name}', <String, Object?>{'name': label}),
          onPressed: () => pinned
              ? controller.clearOverride(control.name)
              : controller.setOverride(control, value),
        ),
      ];
      void set(Object next) => controller.setOverride(control, next);
      return switch (control.kind) {
        PreviewSimControlKind.number => _Number(
          label: label,
          id: _id,
          value: (value as num).toDouble(),
          rule: NumberRule(
            min: control.min,
            max: control.max,
            step: control.step,
            decimals: control.decimals,
            whole: control.decimals <= 0,
          ),
          tools: tools,
          changed: pinned,
          onWrite: set,
        ),
        PreviewSimControlKind.boolean => WorkProperty(
          label: label,
          controlId: _id,
          tools: tools,
          changed: pinned,
          changedLabel: huiText('Pinned'),
          control: ToggleSwitch(
            id: _id,
            label: '',
            ariaLabel: label,
            states: KitWords.onOff,
            value: value == true,
            onChanged: set,
          ),
        ),
        PreviewSimControlKind.string => WorkProperty(
          label: label,
          controlId: _id,
          tools: tools,
          changed: pinned,
          changedLabel: huiText('Pinned'),
          control: EditField(
            id: _id,
            label: label,
            value: '$value',
            onText: (String text) {
              set(text);
              return null;
            },
          ),
        ),
      };
    },
  );
}

/// A number with its problem under it.
class _Number extends StatefulWidget {
  const _Number({
    required this.label,
    required this.id,
    required this.value,
    required this.rule,
    required this.onWrite,
    this.tools = const <Widget>[],
    this.changed = false,
  });

  final String label, id;
  final double value;
  final NumberRule rule;
  final ValueChanged<double> onWrite;
  final List<Widget> tools;
  final bool changed;

  @override
  State<_Number> createState() => _NumberState();
}

class _NumberState extends State<_Number> {
  String? _problem;

  /// What the field shows while it has the focus. A value that runs on would
  /// take the place of what somebody types.
  double? _held;

  static const BoxStyle _room = BoxStyle(grow: 1, minWidth: Length.zero);

  @override
  Widget build(BuildContext context) => WorkProperty(
    label: widget.label,
    controlId: widget.id,
    problem: _problem,
    tools: widget.tools,
    changed: widget.changed,
    changedLabel: huiText('Pinned'),
    control: StyledBox(
      styles: const <BoxStyle>[_room],
      onFocus: (bool focused) =>
          setState(() => _held = focused ? widget.value : null),
      children: <Widget>[
        NumberField(
          id: widget.id,
          label: widget.label,
          value: _held ?? widget.value,
          rule: widget.rule,
          onRefused: (String? problem) => setState(() => _problem = problem),
          onWrite: (double? value) {
            if (value == null) return null;
            if (_held != null) _held = value;
            widget.onWrite(value);
            return null;
          },
        ),
      ],
    ),
  );
}

/// What lies in one slot of the target.
class _Item extends StatelessWidget {
  const _Item(this.context, this.slot, {super.key});

  final PropertyContext context;
  final int slot;

  static const BoxStyle _line = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(6),
    width: Length.full,
    minWidth: Length.zero,
  );

  @override
  Widget build(BuildContext context) {
    final PropertyContext part = this.context;
    final PreviewSimController controller = part.workspace.store.previewSim;
    return Watch<(String, int)>(
      on: <Listenable>[controller],
      pick: () {
        final SimSlotItem? item = previewSimSlotAt(
          controller.sim.slotItems,
          slot,
        );
        return (item?.material ?? '', item?.count ?? 0);
      },
      builder: (BuildContext context, (String, int) seen) {
        final (String material, int count) = seen;
        final String label = huiText('Slot {slot}', <String, Object?>{
          'slot': slot,
        });
        return WorkProperty(
          label: label,
          controlId: 'simulation-slot-$slot',
          control: StyledBox(
            styles: const <BoxStyle>[_line],
            children: <Widget>[
              Expanded(
                child: NameField(
                  id: 'simulation-slot-$slot',
                  label: label,
                  source: NameSource(
                    part.session,
                    part.workspace,
                    Catalog.materials,
                  ),
                  value: material,
                  placeholder: huiText('Empty'),
                  onName: (String name) {
                    controller.setSlot(
                      slot,
                      material: name,
                      count: name.isEmpty
                          ? 0
                          : count > 0
                          ? count
                          : 1,
                    );
                    return null;
                  },
                ),
              ),
              NumberField(
                label: huiText('Count of slot {slot}', <String, Object?>{
                  'slot': slot,
                }),
                value: count.toDouble(),
                rule: const NumberRule(min: 0, max: 6400, whole: true),
                locked: material.isEmpty,
                width: 64,
                onWrite: (double? value) {
                  if (value != null) {
                    controller.setSlot(
                      slot,
                      material: material,
                      count: value.round(),
                    );
                  }
                  return null;
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
