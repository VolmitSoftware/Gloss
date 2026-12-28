import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../logic/cards/card_targets.dart';
import '../../logic/preview_card_scene.dart';
import '../../model/preview_doc.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import '../../session/editor_session.dart';
import '../../session/watch.dart';
import '../../state/editor_store.dart' show EditorView;
import '../../state/notifier.dart';
import '../../value/particle_layer_rows.dart' show targetComponent;
import 'card_parts.dart';

/// Waits for a press on the card that says what a particle layer follows.
final class CardPick extends ChangeNotifier {
  CardPick._();

  /// There is one for every session.
  factory CardPick.of(EditorSession session) => _of[session] ??= CardPick._();
  static final Expando<CardPick> _of = Expando<CardPick>();

  PropertyContext? _layer;

  /// The view to go back to, where the card has none beside the settings.
  EditorView? _from;

  bool get waits => _layer != null;
  bool isFor(PropertyContext layer) => _layer?.root == layer.root;

  void start(PropertyContext layer) {
    final EditorSession session = layer.session;
    final EditorView? view = session.open?.store.view;
    final bool isBeside =
        view == EditorView.visual ||
        session.dockContent == DockContent.stage && session.ui.dockShown;
    _from = isBeside ? null : view;
    _layer = layer;
    if (!isBeside) session.showView(EditorView.visual);
    notifyListeners();
  }

  void stop() {
    if (!waits) return;
    _layer = null;
    notifyListeners();
  }

  /// Takes the drawn thing [index] of the card.
  void take(int index) {
    final PropertyContext? layer = _layer;
    stop();
    if (layer == null) return;
    final String? problem = layer.document.write(
      layer.root.join(targetComponent),
      'element-$index',
      step: 'change target',
    );
    if (problem != null) layer.session.messages.problem(problem);
    if (_from case final EditorView view) layer.session.showView(view);
  }
}

/// Which element of a card a particle layer follows. The file has the number
/// that the server counts, and nobody has to count it here.
final class CardTargetRow extends RowSpec {
  const CardTargetRow()
    : super(targetComponent, const Words('Element'), shownWhen: _isCounted);

  static bool _isCounted(PropertyContext layer) =>
      layer.text(const JsonPath('target.scope')) == 'component';

  /// The names and the numbers change with every element.
  @override
  Object? watch(PropertyContext context) => (
    context.value(targetComponent),
    context.workspace.store.previewRevision,
    context.workspace.store.previewSim.category,
  );

  @override
  Widget build(PropertyContext context) =>
      PropertyRow(context, this, (RowEdit edit) => _Choice(edit));
}

class _Choice extends StatelessWidget {
  const _Choice(this.edit);

  final RowEdit edit;

  @override
  Widget build(BuildContext context) {
    final PropertyContext layer = edit.context;
    final HuiPreviewDoc? card = layer.workspace.store.previewDoc;
    if (card == null) return const SizedBox.shrink();
    final List<CardTargetSpot> spots = cardTargetSpots(
      buildCardScene(card, layer.workspace.store.previewSim.sim),
    );
    final String value = layer.text(targetComponent);
    final CardTargetSpot? chosen = cardTargetOf(spots, value);
    final CardPick pick = CardPick.of(layer.session);
    return StyledBox(
      styles: const <BoxStyle>[
        BoxStyle(
          display: BoxDisplay.flex,
          wrap: true,
          columnGap: Length.px(4),
          rowGap: Length.px(4),
          align: BoxAlign.center,
        ),
      ],
      children: <Widget>[
        ArcaneSelect(
          id: edit.id,
          ariaLabel: edit.label,
          disabled: edit.locked,
          value: chosen == null
              ? value
              : spots
                    .firstWhere((CardTargetSpot spot) => _isOne(spot, chosen))
                    .target,
          options: <ArcaneSelectOption>[
            if (chosen == null) ArcaneSelectOption(label: value, value: value),
            for (final bool ofFrame in const <bool>[false, true])
              for (final CardTargetSpot spot in spots)
                if (spot.copy == 0 && (spot.element == null) == ofFrame)
                  ArcaneSelectOption(
                    label: spot.frameName ?? _nameOf(layer, spot.element!),
                    value: spot.target,
                  ),
          ],
          onChanged: _write,
        ),
        if (chosen != null && chosen.copies > 1)
          ArcaneSelect(
            ariaLabel: huiText('Copy {number}', <String, Object?>{
              'number': chosen.copy + 1,
            }),
            disabled: edit.locked,
            value: value,
            options: <ArcaneSelectOption>[
              for (final CardTargetSpot spot in spots)
                if (spot.element == chosen.element)
                  ArcaneSelectOption(
                    label: huiText('Copy {number}', <String, Object?>{
                      'number': spot.copy + 1,
                    }),
                    value: spot.target,
                  ),
            ],
            onChanged: _write,
          ),
        if (!edit.locked)
          Watch<bool>(
            on: <Listenable>[pick],
            pick: () => pick.isFor(layer),
            builder: (BuildContext _, bool waits) => IconButton(
              icon: ArcaneIcon.crosshair(size: IconSize.sm),
              size: ButtonSize.iconSm,
              tooltip: huiText('Choose on the card'),
              pressed: waits,
              onPressed: () => waits ? pick.stop() : pick.start(layer),
            ),
          ),
      ],
    );
  }

  void _write(String target) => edit.refuse(edit.write(target));

  static bool _isOne(CardTargetSpot one, CardTargetSpot other) =>
      one.element == null
      ? one.index == other.index
      : one.element == other.element;

  static String _nameOf(PropertyContext layer, int element) {
    final PropertyContext of = PartContext.document(
      layer.session,
      layer.workspace,
    ).at(const JsonPath('elements').at(element));
    final String name = cardElements.line(of).name;
    final String text = of.text(const JsonPath('text'));
    return text.isEmpty ? name : '$name · $text';
  }
}
