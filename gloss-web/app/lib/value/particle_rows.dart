import 'package:arcane_ui/arcane_ui.dart';

import '../l10n/hui_localizations.dart';
import '../model/particle_layer.dart' show glossParticleMaxLayers;
import '../property/add_button.dart';
import '../property/json_path.dart';
import '../property/looks.dart' show freeName;
import '../property/property_context.dart';
import '../property/rows/property_row.dart';
import '../property/specs.dart';
import '../stage/written_color.dart';
import 'entry_list.dart';
import 'inner_rows.dart';
import 'particle_layer_rows.dart';

/// Particles around something, one layer over the other.
final class ParticleRows extends RowSpec {
  const ParticleRows(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    this.component,
    this.never = const <String>{},
  });

  /// Chooses what a layer around a component follows. A name for null.
  final RowSpec? component;

  /// The targets around which the server draws nothing for this kind.
  final Set<String> never;

  static const JsonPath _id = JsonPath('id');

  @override
  Widget build(PropertyContext context) => WholeRow(
    context,
    this,
    EntryList(
      part: context,
      path: path,
      label: labelOf(context, this),
      entry: 'particle layer',
      empty: huiText('Nothing here yet'),
      limit: glossParticleMaxLayers,
      look: _look,
      body: (PropertyContext layer, int index, EntryTools tools) => InnerRows(
        layer,
        <RowSpec>[
          for (final RowSpec row in particleLayerRows)
            row.path == targetComponent
                ? component ?? row
                : row.path == targetScope
                ? particleTargetRow(never)
                : row,
          ...otherParticleKeys(layer),
        ],
        owner: this,
        depth: 1,
      ),
      unique: (Object? copy, List<Object?> all) => <String, Object?>{
        ...copy! as Map<String, Object?>,
        'id': freeName('${(copy as Map<String, Object?>)['id']}', _idsOf(all)),
      },
      add: (void Function(Object? value) add) => AddButton(
        huiText('Add particle layer'),
        () => add(newParticleLayer(_freeId(context.value(path)))),
      ),
    ),
  );

  static Set<String> _idsOf(Object? layers) => <String>{
    if (layers is List<Object?>)
      for (final Object? layer in layers)
        if (layer case {'id': final String id}) id,
  };

  static String _freeId(Object? layers) {
    final Set<String> taken = _idsOf(layers);
    int number = layers is List<Object?> ? layers.length + 1 : 1;
    while (taken.contains('particle-$number')) {
      number++;
    }
    return 'particle-$number';
  }

  static EntryLook _look(PropertyContext layer, int index) {
    final String id = layer.text(_id);
    final Color? color = colorOf(layer.text(const JsonPath('particle.color')));
    return EntryLook(
      id.isEmpty
          ? huiText('Layer {number}', <String, Object?>{'number': index + 1})
          : id,
      summary: <String>[
        layer.text(particleKey).replaceFirst('minecraft:', ''),
        shapeName(layer.text(shapeType)),
      ].where((String text) => text.isNotEmpty).join(', '),
      leading: color == null ? null : _Swatch(color),
      muted: layer.value(const JsonPath('show')) == false,
    );
  }
}

/// The colour that a layer has.
class _Swatch extends StatelessWidget {
  const _Swatch(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: <BoxStyle>[
      const BoxStyle(
        width: Length.px(12),
        height: Length.px(12),
        shrink: 0,
        corners: BoxCorners.all(Length.px(3)),
      ),
      BoxStyle(background: color),
    ],
  );
}
