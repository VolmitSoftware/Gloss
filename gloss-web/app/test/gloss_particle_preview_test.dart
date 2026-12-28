import 'package:gloss_editor/logic/gloss_particle_preview.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:test/test.dart';

void main() {
  group('particle geometry preview', () {
    test('samples outlines with runtime edge de-duplication', () {
      final GlossParticleGeometry geometry = GlossParticleGeometry(
        type: 'outline',
        spacing: 1,
      );
      final List<Vec3> points = glossSampleParticleGeometry(
        geometry,
        const <GlossParticleRect>[GlossParticleRect.plane(2, 2)],
      );

      expect(points, hasLength(9));
      expect(points.first, Vec3(-1, -1, 0));
      expect(points.last, Vec3(-1, -1, 0));
    });

    test('samples explicit lines independently of target bounds', () {
      final GlossParticleGeometry geometry = GlossParticleGeometry(
        type: 'line',
        from: GlossParticleAnchor.at(Vec3(0, 0, 0)),
        to: GlossParticleAnchor.at(Vec3(1, 0, 0)),
        spacing: 0.4,
      );

      final List<Vec3> points = glossSampleParticleGeometry(
        geometry,
        const <GlossParticleRect>[],
      );

      expect(points, hasLength(4));
      expect(points[1].x, closeTo(1 / 3, 1.0E-9));
      expect(points.last, Vec3(1, 0, 0));
    });

    test('selects chase, pulse, and corners by runtime phase', () {
      final List<Vec3> samples = <Vec3>[
        for (int index = 0; index < 10; index++) Vec3(index.toDouble(), 0, 0),
      ];

      expect(
        glossSelectParticlePattern(
          samples,
          GlossParticleEmission(pattern: 'chase', periodTicks: 10),
          5,
        ).single.x,
        5,
      );
      expect(
        glossSelectParticlePattern(
          samples,
          GlossParticleEmission(pattern: 'pulse', periodTicks: 10),
          5,
        ),
        isEmpty,
      );
      expect(
        glossSelectParticlePattern(
          samples,
          GlossParticleEmission(pattern: 'corners'),
          0,
        ).map((Vec3 point) => point.x),
        <double>[0, 3, 6, 9],
      );
    });

    test('moves trail particles along their travel until they expire', () {
      final GlossParticleLayer layer = GlossParticleLayer(
        id: 'sparks',
        target: GlossParticleTarget(scope: 'local'),
        geometry: GlossParticleGeometry(type: 'point'),
        particle: GlossParticleSpec(
          key: 'minecraft:trail',
          color: '#ff0000',
          size: null,
          travel: Vec3(0, -2, 0),
          durationTicks: 20,
        ),
        emission: GlossParticleEmission(intervalTicks: 8),
      );

      final List<Vec3> points = glossParticlePreviewPoints(
        layer,
        const <GlossParticleRect>[],
        42,
      );

      expect(points, hasLength(3));
      expect(points[0].y, closeTo(-0.2, 1.0E-9));
      expect(points[1].y, closeTo(-1, 1.0E-9));
      expect(points[2].y, closeTo(-1.8, 1.0E-9));
    });
  });
}
