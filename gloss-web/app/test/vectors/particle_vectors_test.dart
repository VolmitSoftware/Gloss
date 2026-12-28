import 'package:gloss_editor/logic/gloss_particle_preview.dart';
import 'package:gloss_editor/logic/gloss_particle_text.dart';
import 'package:gloss_editor/logic/text/font_widths.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:test/test.dart';

import 'cases.dart';

Vec3 _point(Object? value) => switch (numbers(value)) {
  <double>[final double x, final double y, final double z] => Vec3(x, y, z),
  _ => throw FormatException('Not a point: $value'),
};

GlossParticleAnchor? _anchor(Object? value) =>
    value == null ? null : GlossParticleAnchor.at(_point(value));

List<double> _flat(Iterable<Vec3> points) => <double>[
  for (final Vec3 point in points) ...<double>[point.x, point.y, point.z],
];

List<double> _flatJson(Object? points) => <double>[
  for (final Object? point in points! as List<Object?>) ...numbers(point),
];

GlossParticleRect _rect(Object? value) {
  final VectorCase json = objectOf(value);
  return GlossParticleRect(
    x: number(json['centerX']),
    y: number(json['centerY']),
    z: number(json['centerZ']),
    width: number(json['width']),
    height: number(json['height']),
    depth: number(json['depth']),
  );
}

List<double> _sides(Iterable<GlossParticleRect> boxes) => <double>[
  for (final GlossParticleRect box in boxes) ...<double>[
    box.x,
    box.y,
    box.z,
    box.width,
    box.height,
    box.depth,
  ],
];

void _expectBoxes(Iterable<GlossParticleRect> given, Object? wanted) => expect(
  _sides(given),
  nearAll(_sides((wanted! as List<Object?>).map(_rect))),
);

void main() {
  vectors('font-widths', (VectorCase row) {
    final VectorCase widths = objectOf(row['widths']);
    for (int unit = 0; unit < 0x3000; unit++) {
      expect(mapLetterInk(unit), widths['$unit'], reason: 'letter $unit');
    }
  });

  vectors('particle-geometry', (VectorCase row) {
    final GlossParticleGeometry geometry = GlossParticleGeometry.fromJson(
      <String, Object?>{
        for (final String key in const <String>[
          'type',
          'width',
          'height',
          'depth',
          'padding',
          'spacing',
        ])
          if (row[key] != null) key: row[key],
      },
      r'$',
    );
    geometry
      ..from = _anchor(row['from'])
      ..to = _anchor(row['to']);
    geometry.points.addAll(
      (row['points']! as List<Object?>).map(_point).map(GlossParticleAnchor.at),
    );
    expect(
      _flat(
        glossSampleParticleGeometry(
          geometry,
          (row['targets']! as List<Object?>).map(_rect).toList(),
          maximum: whole(row['maximum']),
        ),
      ),
      nearAll(_flatJson(row['sampled'])),
    );
  });

  vectors('particle-world', (VectorCase row) {
    final List<GlossParticleAnchor> anchors = <GlossParticleAnchor>[
      for (final Object? anchor in row['anchors']! as List<Object?>)
        GlossParticleAnchor.at(_point(anchor)),
    ];
    final bool isLine = row['type'] == 'line';
    expect(
      _flat(
        glossSampleWorldParticles(
          GlossParticleGeometry(
            type: row['type']! as String,
            from: isLine ? anchors.first : null,
            to: isLine ? anchors.last : null,
            points: anchors,
            spacing: number(row['spacing']),
          ),
          (GlossParticleAnchor anchor) =>
              anchor.position!.x == 99 ? null : anchor.position,
          maximum: whole(row['maximum']),
        ),
      ),
      nearAll(_flatJson(row['sampled'])),
    );
  });

  vectors('particle-frame', (VectorCase row) {
    final ParticleFrame frame = ParticleFrame(
      origin: _point(row['origin']),
      right: _point(row['right']),
      up: _point(row['up']),
      back: _point(row['back']),
    );
    final GlossParticlePlacement placement = GlossParticlePlacement(
      layer: row['layer']! as String,
      depth: number(row['depth']),
      offset: _point(row['offset']),
    );
    final Vec3 local = _point(row['local']);
    expect(_flat(<Vec3>[frame.world(local, placement)]), nearAll(row['at']));
    expect(_flat(<Vec3>[frame.direction(local)]), nearAll(row['direction']));
  });

  vectors('particle-pattern', (VectorCase row) {
    final List<Vec3> samples = <Vec3>[
      for (int index = 0; index < whole(row['samples']); index++)
        Vec3(index.toDouble(), 0, 0),
    ];
    expect(<double>[
      for (final Vec3 point in glossSelectParticlePattern(
        samples,
        GlossParticleEmission(
          pattern: row['pattern']! as String,
          periodTicks: whole(row['periodTicks']),
          seed: whole(row['seed']),
        ),
        whole(row['tick']),
      ))
        point.x,
    ], nearAll(row['shown']));
  });

  vectors('particle-due', (VectorCase row) {
    final ParticleCadence cadence = ParticleCadence();
    final GlossParticleLayer layer = GlossParticleLayer(
      id: 'probe',
      target: GlossParticleTarget(scope: 'local'),
      geometry: GlossParticleGeometry(type: 'point'),
      particle: GlossParticleSpec(key: 'minecraft:flame'),
      emission: GlossParticleEmission(
        intervalTicks: whole(row['intervalTicks']),
      ),
    );
    expect(<bool>[
      for (final double tick in numbers(row['ticks']))
        cadence.emits(layer, tick.toInt()),
    ], row['emitted']);
  });

  vectors('particle-budget', (VectorCase row) {
    final ParticleBudget server = ParticleBudget(whole(row['serverLimit']));
    final List<ParticleBudget> viewers = <ParticleBudget>[
      ParticleBudget(whole(row['viewerLimit'])),
      ParticleBudget(whole(row['viewerLimit'])),
    ];
    for (final Object? step in row['steps']! as List<Object?>) {
      final List<int> request = (step! as List<Object?>).cast<int>();
      expect(
        server.admit(viewers[request[1]], request[0], request[2]),
        request[3],
        reason: '$request',
      );
    }
  });

  vectors('particle-text', (VectorCase row) {
    final ParticleTextStyle style = ParticleTextStyle.of(
      lineWidth: whole(row['lineWidth']),
      alignment: row['alignment']! as String,
    );
    final String text = row['text']! as String;
    final double scale = number(row['scale']);
    _expectBoxes(
      <GlossParticleRect>[glossParticleTextBounds(text, scale, style: style)],
      <Object?>[row['bounds']],
    );
    _expectBoxes(
      glossParticleLineBounds(text, scale, style: style),
      row['lines'],
    );
  });

  vectors('particle-spans', (VectorCase row) {
    _expectBoxes(
      glossParticleSpanBounds(
        renderGlossParticleText(
          row['text']! as String,
          (String marked) => marked,
        ),
        'glow',
        number(row['scale']),
        perLetter: row['perLetter']! as bool,
        style: ParticleTextStyle.of(
          lineWidth: whole(row['lineWidth']),
          alignment: 'left',
        ),
      ),
      row['bounds'],
    );
  });
}
