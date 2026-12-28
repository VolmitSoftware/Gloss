import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';
import 'package:block_stage/block_stage.dart' show StageSky, Vector3;

import '../doctype/doctype.dart';
import '../l10n/hui_localizations.dart';
import '../logic/number_value.dart';
import '../logic/world/distance_tier.dart';
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/rows/number_rows.dart';
import '../property/specs.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../session/watch.dart';
import '../state/workspace.dart' show WorkspaceDocKind;
import 'sample.dart';
import 'sample_strip.dart';
import 'store_drag.dart';

/// The kinds whose stage changes with the distance of the player, and the
/// numbers of their documents that are a distance.
final Map<WorkspaceDocKind, List<JsonPath>> _limits =
    <WorkspaceDocKind, List<JsonPath>>{
      DocumentTypes.hologram.kind: const <JsonPath>[JsonPath('viewDistance')],
      DocumentTypes.marker.kind: const <JsonPath>[
        JsonPath('hideWithin'),
        JsonPath('maxDistance'),
      ],
      DocumentTypes.damageIndicators.kind: const <JsonPath>[
        JsonPath('limits.viewRange'),
      ],
      DocumentTypes.entityOverlays.kind: const <JsonPath>[JsonPath('range')],
      DocumentTypes.realDrops.kind: const <JsonPath>[],
      DocumentTypes.nameplate.kind: const <JsonPath>[],
      DocumentTypes.nametag.kind: const <JsonPath>[],
      DocumentTypes.bubbleStyle.kind: const <JsonPath>[],
      DocumentTypes.containerPreview.kind: const <JsonPath>[],
    };

/// The kinds that stand over somebody who can sneak, or that he clicks.
final Set<WorkspaceDocKind> _sneakers = <WorkspaceDocKind>{
  DocumentTypes.hologram.kind,
  DocumentTypes.nameplate.kind,
  DocumentTypes.nametag.kind,
  DocumentTypes.bubbleStyle.kind,
};

bool sampleHasDistance(WorkspaceDocKind? kind) => _limits.containsKey(kind);
bool sampleSneaks(WorkspaceDocKind? kind) => _sneakers.contains(kind);

/// The time of day under the colours of the sky.
class TimeOfDayRow extends StatelessWidget {
  const TimeOfDayRow(this.sample, {super.key});

  final Sample sample;

  static const int _day = 24000;

  /// The sky over the horizon where the sun is.
  static final List<Color> _sky = <Color>[
    for (int time = 0; time <= _day; time += 1000)
      Color(
        StageSky(dayTime: time % _day * 1.0)
            .seenAlong(Vector3(time < _day / 2 ? 1 : -1, 0, 0))
            .fog,
      ),
  ];

  @override
  Widget build(BuildContext context) => _StripRow(
    id: 'time',
    label: huiText('Time of day'),
    value: sample.time.toDouble(),
    rule: const NumberRule(min: 0, max: 23999, whole: true, step: 100),
    unit: huiText('ticks'),
    onValue: (double value) => sample.time = value.round(),
    strip: (String id, String label, ValueChanged<double> onValue) =>
        SampleStrip(
          id: id,
          label: label,
          value: sample.time.toDouble(),
          text: huiText('{ticks} ticks', <String, Object?>{
            'ticks': sample.time,
          }),
          scale: const StripScale(0, 23999),
          step: 100,
          stride: 1000,
          colours: _sky,
          onValue: onValue,
        ),
  );
}

/// How far the player is away. The numbers of the open document that are a
/// distance lie on the strip and are dragged there.
class DistanceRow extends StatelessWidget {
  const DistanceRow(this.sample, {super.key});

  final Sample sample;

  static const double _most = 160;
  static final List<StripMark> _tiers = <StripMark>[
    for (final double end in const <double>[
      DistanceTier.fullWithin,
      DistanceTier.reducedWithin,
      DistanceTier.culledBeyond,
    ])
      StripMark(end, written: formatNumber(end)),
  ];

  @override
  Widget build(BuildContext context) => _StripRow(
    id: 'distance',
    label: huiText('Distance'),
    value: sample.distance,
    rule: const NumberRule(min: 1, max: _most, decimals: 1),
    unit: huiText('blocks'),
    onValue: (double value) => sample.distance = value,
    strip: (String id, String label, ValueChanged<double> onValue) =>
        WatchOpen<Object>(
          pick: (EditorSession session, OpenWorkspace open) => (
            open.store.documentRevision,
            open.workspace.activeId,
            open.locked,
          ),
          builder: (BuildContext context, OpenWorkspace _, Object _) =>
              SampleStrip(
                id: id,
                label: label,
                value: sample.distance,
                text: huiText('{blocks} blocks', <String, Object?>{
                  'blocks': formatNumber(sample.distance),
                }),
                scale: const StripScale(1, _most, roomBelow: true),
                marks: <StripMark>[
                  ..._tiers,
                  ..._ofDocument(EditorScope.of(context)),
                ],
                onValue: onValue,
              ),
        ),
  );

  static Iterable<StripMark> _ofDocument(EditorSession session) sync* {
    final KindSpec? spec = session.ui.inWorld ? null : session.spec;
    final PropertyContext? document = session.stageContext;
    if (spec == null || document == null) return;
    for (final JsonPath path in _limits[spec.kind] ?? const <JsonPath>[]) {
      final NumberRow? row = _rowOf(spec, path);
      if (row == null) continue;
      final Object? value = document.value(path) ?? row.fresh(document);
      if (value is! num || value < 1 || value > _most) continue;
      yield StripMark(
        value.toDouble(),
        words: '${row.label?.text ?? ''} ${formatNumber(value.toDouble())}',
        onDrag: document.locked ? null : _LimitDrag(document, path, row.rule),
      );
    }
  }

  static NumberRow? _rowOf(KindSpec spec, JsonPath path) {
    for (final GroupSpec group in spec.page.groups) {
      for (final RowSpec row in group.rows) {
        if (row is NumberRow && group.base.join(row.path) == path) return row;
      }
    }
    return null;
  }
}

/// Writes a number of the document while its mark is dragged.
final class _LimitDrag implements StripDrag {
  _LimitDrag(this.document, this.path, this.rule);

  final PropertyContext document;
  final JsonPath path;
  final NumberRule rule;
  StoreDrag? _drag;

  @override
  void move(double value) {
    _drag ??= StoreDrag(document.workspace.store);
    document.document.write(
      path,
      value.clamp(rule.min ?? value, rule.max ?? value).round(),
      step: 'change ${path.text}',
    );
  }

  @override
  void end({required bool keeps}) {
    _drag?.end(keeps: keeps);
    _drag = null;
  }
}

/// A number with a strip under its field.
class _StripRow extends StatelessWidget {
  const _StripRow({
    required this.id,
    required this.label,
    required this.value,
    required this.rule,
    required this.unit,
    required this.onValue,
    required this.strip,
  });

  final String id, label, unit;
  final double value;
  final NumberRule rule;
  final ValueChanged<double> onValue;
  final Widget Function(String id, String label, ValueChanged<double> onValue)
  strip;

  @override
  Widget build(BuildContext context) => WorkProperty(
    label: label,
    controlId: 'sample-$id',
    control: StyledBox(
      styles: const <BoxStyle>[
        BoxStyle(
          display: BoxDisplay.flex,
          direction: FlexDirection.column,
          minWidth: Length.zero,
          grow: 1,
        ),
      ],
      children: <Widget>[
        NumberField(
          id: 'sample-$id',
          label: label,
          value: value,
          rule: rule,
          unit: unit,
          onWrite: (double? next) {
            if (next != null) onValue(next);
            return null;
          },
        ),
        strip('sample-$id-strip', label, onValue),
      ],
    ),
  );
}
